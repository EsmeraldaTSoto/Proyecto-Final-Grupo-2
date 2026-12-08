import 'dart:async';

import 'package:billify/core/network/api_exception.dart';
import 'package:billify/features/dashboard/domain/dashboard_controller.dart';
import 'package:billify/features/invoicing/data/invoicing_repository.dart';
import 'package:billify/features/invoicing/data/location_service.dart';
import 'package:billify/features/invoicing/domain/invoice_draft.dart';
import 'package:billify/features/invoicing/domain/invoice_emission_result.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

class InvoicingEmissionState {
  const InvoicingEmissionState({
    this.status = InvoiceEmissionStatus.draft,
    this.draft = const InvoiceDraft(),
    this.result,
    this.errorMessage,
    this.rateLimitSecondsRemaining = 0,
  });

  final InvoiceEmissionStatus status;
  final InvoiceDraft draft;
  final InvoiceEmissionResult? result;
  final String? errorMessage;
  final int rateLimitSecondsRemaining;

  bool get hasCreatedInvoice =>
      result != null && result!.invoiceId.trim().isNotEmpty;

  bool get hasPendingInvoice => hasCreatedInvoice && !result!.isFinal;

  // pending NO cuenta como ocupado: permite cerrar el diálogo y pulsar "Consultar de nuevo".
  bool get isBusy =>
      status == InvoiceEmissionStatus.capturingLocation ||
      status == InvoiceEmissionStatus.sending ||
      status == InvoiceEmissionStatus.polling;

  bool get isRateLimited => rateLimitSecondsRemaining > 0;

  bool canEmitDraft(InvoiceDraft currentDraft) =>
      currentDraft.isReadyToEmit &&
      !isBusy &&
      !isRateLimited &&
      !hasPendingInvoice;

  InvoicingEmissionState copyWith({
    InvoiceEmissionStatus? status,
    InvoiceDraft? draft,
    InvoiceEmissionResult? result,
    String? errorMessage,
    int? rateLimitSecondsRemaining,
    bool clearError = false,
    bool clearResult = false,
  }) {
    return InvoicingEmissionState(
      status: status ?? this.status,
      draft: draft ?? this.draft,
      result: clearResult ? null : (result ?? this.result),
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
      rateLimitSecondsRemaining:
          rateLimitSecondsRemaining ?? this.rateLimitSecondsRemaining,
    );
  }
}

class InvoicingController extends Notifier<InvoicingEmissionState> {
  static const int maxEmissionsPerMinute = 10;
  static const Duration rateLimitWindow = Duration(seconds: 60);
  static const int _maxPollingAttempts = 10;
  static const Duration _pollingInterval = Duration(seconds: 3);

  final List<DateTime> _emissionTimestamps = [];
  Timer? _rateLimitTimer;
  bool _isPolling = false;

  @visibleForTesting
  DateTime Function() clock = DateTime.now;

  @visibleForTesting
  Duration pollingInterval = _pollingInterval;

  @override
  InvoicingEmissionState build() {
    ref.onDispose(() {
      _rateLimitTimer?.cancel();
    });
    return const InvoicingEmissionState();
  }

  void _pruneExpiredTimestamps(DateTime currentTime) {
    _emissionTimestamps.removeWhere(
      (timestamp) => currentTime.difference(timestamp) >= rateLimitWindow,
    );
  }

  int _secondsUntilNextSlot(DateTime currentTime) {
    _pruneExpiredTimestamps(currentTime);
    if (_emissionTimestamps.length < maxEmissionsPerMinute) return 0;

    final oldestTimestamp = _emissionTimestamps.first;
    final elapsed = currentTime.difference(oldestTimestamp);
    final remaining = rateLimitWindow - elapsed;
    return remaining.inSeconds > 0 ? remaining.inSeconds : 1;
  }

  void _startRateLimitCountdown(
    int seconds, {
    String? customMessage,
    bool preservePendingInvoice = false,
  }) {
    final safeSeconds = seconds > 0 ? seconds : 60;
    _rateLimitTimer?.cancel();

    final activeStatus = preservePendingInvoice
        ? InvoiceEmissionStatus.pending
        : InvoiceEmissionStatus.error;

    state = state.copyWith(
      status: activeStatus,
      rateLimitSecondsRemaining: safeSeconds,
      errorMessage:
          customMessage ??
          'Límite de $maxEmissionsPerMinute emisiones por minuto alcanzado. '
              'Intenta nuevamente en $safeSeconds segundos.',
    );

    _rateLimitTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!ref.mounted) {
        timer.cancel();
        return;
      }

      final nextRemaining = state.rateLimitSecondsRemaining - 1;
      if (nextRemaining <= 0) {
        timer.cancel();
        final restoredStatus = state.hasPendingInvoice
            ? InvoiceEmissionStatus.pending
            : InvoiceEmissionStatus.draft;
        state = state.copyWith(
          status: restoredStatus,
          rateLimitSecondsRemaining: 0,
          clearError: true,
        );
      } else {
        state = state.copyWith(rateLimitSecondsRemaining: nextRemaining);
      }
    });
  }

  // Flujo completo: valida límite 10/min -> captura GPS -> emite -> polling DGII.
  Future<void> emitDraft(InvoiceDraft draft) async {
    if (!draft.isReadyToEmit ||
        state.isBusy ||
        _isPolling ||
        state.hasPendingInvoice) {
      return;
    }

    final checkTime = clock();
    final waitSeconds = _secondsUntilNextSlot(checkTime);
    if (waitSeconds > 0 || state.isRateLimited) {
      final secondsToWait = waitSeconds > 0
          ? waitSeconds
          : state.rateLimitSecondsRemaining;
      _startRateLimitCountdown(secondsToWait);
      return;
    }

    state = state.copyWith(
      status: InvoiceEmissionStatus.capturingLocation,
      draft: draft,
      clearError: true,
      clearResult: true,
    );

    final coords = await ref
        .read(locationServiceProvider)
        .getCurrentCoordinates();

    if (coords == null) {
      state = state.copyWith(
        status: InvoiceEmissionStatus.error,
        errorMessage: 'No se pudo obtener la ubicación. Verifica que el GPS y los permisos estén activos.',
      );
      return;
    }

    // Registra el timestamp del límite solo después de obtener coordenadas válidas.
    final emissionTime = clock();
    _pruneExpiredTimestamps(emissionTime);
    _emissionTimestamps.add(emissionTime);

    final draftWithLocation = draft.copyWith(
      latitude: coords.latitude,
      longitude: coords.longitude,
    );

    state = state.copyWith(
      status: InvoiceEmissionStatus.sending,
      draft: draftWithLocation,
    );

    final repository = ref.read(invoicingRepositoryProvider);
    InvoiceEmissionResult currentResult;

    try {
      currentResult = await repository.emitInvoice(draftWithLocation);
    } catch (error) {
      final apiError = ApiException.from(error);
      if (apiError is RateLimitException) {
        final retrySeconds = apiError.retryAfter?.inSeconds ?? 60;
        _startRateLimitCountdown(retrySeconds, customMessage: apiError.message);
        return;
      }

      state = state.copyWith(
        status: InvoiceEmissionStatus.error,
        errorMessage: apiError.message,
      );
      return;
    }

    if (currentResult.invoiceId.trim().isNotEmpty) {
      ref.invalidate(dashboardStatsProvider);
    }

    if (currentResult.isFinal || currentResult.invoiceId.trim().isEmpty) {
      state = state.copyWith(
        status: currentResult.status,
        result: currentResult,
      );
      return;
    }

    state = state.copyWith(
      status: InvoiceEmissionStatus.polling,
      result: currentResult,
    );

    await _pollUntilFinal(currentResult);
  }

  // Reanuda únicamente la consulta de estado de una factura ya creada,
  // protegido contra dos bucles simultáneos.
  Future<void> refreshStatus() async {
    if (_isPolling || state.isBusy) return;

    final existingResult = state.result;
    if (existingResult == null || existingResult.invoiceId.trim().isEmpty) {
      return;
    }
    if (existingResult.isFinal || state.isRateLimited) return;

    state = state.copyWith(
      status: InvoiceEmissionStatus.polling,
      clearError: true,
    );

    await _pollUntilFinal(existingResult, immediateFirstCheck: true);
  }

  Future<void> _pollUntilFinal(
    InvoiceEmissionResult initialResult, {
    bool immediateFirstCheck = false,
  }) async {
    if (_isPolling) return;
    _isPolling = true;

    final repository = ref.read(invoicingRepositoryProvider);
    var currentResult = initialResult;

    try {
      for (var attempt = 0; attempt < _maxPollingAttempts; attempt++) {
        if (!immediateFirstCheck || attempt > 0) {
          await Future<void>.delayed(pollingInterval);
          if (!ref.mounted) return;
        }

        currentResult = await repository.checkInvoiceStatus(
          currentResult.invoiceId,
        );

        if (currentResult.isFinal) {
          if (currentResult.status == InvoiceEmissionStatus.accepted) {
            ref.invalidate(dashboardStatsProvider);
          }
          state = state.copyWith(
            status: currentResult.status,
            result: currentResult,
            clearError: true,
          );
          return;
        }

        state = state.copyWith(
          status: InvoiceEmissionStatus.polling,
          result: currentResult,
          clearError: true,
        );
      }

      // Tras 10 intentos sin estado final, pasa a pending (no ocupado).
      if (ref.mounted) {
        state = state.copyWith(
          status: InvoiceEmissionStatus.pending,
          result: currentResult,
          errorMessage: 'La DGII aún está procesando el comprobante. Puedes volver a consultar el estado.',
        );
      }
    } catch (error) {
      // Si ya existe invoiceId, nunca pasar a error ni permitir re-emitir:
      // queda en pending (no ocupado) para cerrar el diálogo o reanudar solo la consulta.
      final apiError = ApiException.from(error);
      if (apiError is RateLimitException) {
        final retrySeconds = apiError.retryAfter?.inSeconds ?? 60;
        _startRateLimitCountdown(
          retrySeconds,
          customMessage: apiError.message,
          preservePendingInvoice: true,
        );
        return;
      }

      state = state.copyWith(
        status: InvoiceEmissionStatus.pending,
        result: currentResult,
        errorMessage: apiError.message,
      );
    } finally {
      _isPolling = false;
    }
  }

  void reset() {
    state = InvoicingEmissionState(
      rateLimitSecondsRemaining: state.rateLimitSecondsRemaining,
    );
  }

  @visibleForTesting
  void clearRateLimitForTest() {
    _rateLimitTimer?.cancel();
    _emissionTimestamps.clear();
    final restoredStatus = state.hasPendingInvoice
        ? InvoiceEmissionStatus.pending
        : InvoiceEmissionStatus.draft;
    state = state.copyWith(
      status: restoredStatus,
      rateLimitSecondsRemaining: 0,
      clearError: true,
    );
  }
}

final invoicingControllerProvider =
    NotifierProvider<InvoicingController, InvoicingEmissionState>(
      InvoicingController.new,
    );
