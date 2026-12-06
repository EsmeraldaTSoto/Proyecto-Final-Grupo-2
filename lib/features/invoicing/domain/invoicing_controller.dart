import 'dart:async';

import 'package:billify/core/network/api_exception.dart';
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
        ? InvoiceEmissionStatus.polling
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
            ? InvoiceEmissionStatus.polling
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
    if (!draft.isReadyToEmit || state.isBusy || state.hasPendingInvoice) return;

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
        errorMessage: 'Activa la ubicación',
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

  // Reanuda únicamente la consulta de estado de una factura ya creada.
  Future<void> refreshStatus() async {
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

        state = state.copyWith(
          status: currentResult.status,
          result: currentResult,
          clearError: true,
        );

        if (currentResult.isFinal) return;
      }
    } catch (error) {
      // Si ya existe invoiceId, nunca pasar a error ni permitir re-emitir:
      // se mantiene pendiente en polling para reanudar solo la consulta.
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
        status: InvoiceEmissionStatus.polling,
        result: currentResult,
        errorMessage: apiError.message,
      );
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
    state = state.copyWith(rateLimitSecondsRemaining: 0, clearError: true);
  }
}

final invoicingControllerProvider =
NotifierProvider<InvoicingController, InvoicingEmissionState>(
  InvoicingController.new,
);