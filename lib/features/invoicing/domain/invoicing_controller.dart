import 'dart:async';

import 'package:billify/core/network/api_exception.dart';
import 'package:billify/features/invoicing/data/invoicing_repository.dart';
import 'package:billify/features/invoicing/data/location_service.dart';
import 'package:billify/features/invoicing/domain/invoice_draft.dart';
import 'package:billify/features/invoicing/domain/invoice_emission_result.dart';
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

  bool get isBusy =>
      status == InvoiceEmissionStatus.capturingLocation ||
      status == InvoiceEmissionStatus.sending ||
      status == InvoiceEmissionStatus.polling;

  bool get isRateLimited => rateLimitSecondsRemaining > 0;

  bool canEmitDraft(InvoiceDraft currentDraft) =>
      currentDraft.isReadyToEmit && !isBusy && !isRateLimited;

  InvoicingEmissionState copyWith({
    InvoiceEmissionStatus? status,
    InvoiceDraft? draft,
    InvoiceEmissionResult? result,
    String? errorMessage,
    int? rateLimitSecondsRemaining,
    bool clearError = false,
  }) {
    return InvoicingEmissionState(
      status: status ?? this.status,
      draft: draft ?? this.draft,
      result: result ?? this.result,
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

  @override
  InvoicingEmissionState build() {
    ref.onDispose(() {
      _rateLimitTimer?.cancel();
    });
    return const InvoicingEmissionState();
  }

  DateTime _now() => DateTime.now();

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

  void _startRateLimitCountdown(int seconds, {String? customMessage}) {
    final safeSeconds = seconds > 0 ? seconds : 60;
    _rateLimitTimer?.cancel();

    state = state.copyWith(
      status: InvoiceEmissionStatus.error,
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
        state = state.copyWith(rateLimitSecondsRemaining: 0, clearError: true);
      } else {
        state = state.copyWith(rateLimitSecondsRemaining: nextRemaining);
      }
    });
  }

  // Flujo completo: valida límite 10/min -> captura GPS -> emite -> polling DGII.
  Future<void> emitDraft(InvoiceDraft draft) async {
    if (!draft.isReadyToEmit || state.isBusy) return;

    final currentTime = _now();
    final waitSeconds = _secondsUntilNextSlot(currentTime);
    if (waitSeconds > 0 || state.isRateLimited) {
      final secondsToWait = waitSeconds > 0
          ? waitSeconds
          : state.rateLimitSecondsRemaining;
      _startRateLimitCountdown(secondsToWait);
      return;
    }

    _emissionTimestamps.add(currentTime);

    state = state.copyWith(
      status: InvoiceEmissionStatus.capturingLocation,
      draft: draft,
      clearError: true,
    );

    final coords = await ref
        .read(locationServiceProvider)
        .getCurrentCoordinates();

    final draftWithLocation = coords != null
        ? draft.copyWith(latitude: coords.latitude, longitude: coords.longitude)
        : draft;

    state = state.copyWith(
      status: InvoiceEmissionStatus.sending,
      draft: draftWithLocation,
    );

    final repository = ref.read(invoicingRepositoryProvider);

    try {
      var currentResult = await repository.emitInvoice(draftWithLocation);

      if (currentResult.isFinal || currentResult.invoiceId.isEmpty) {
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

      for (var attempt = 0; attempt < _maxPollingAttempts; attempt++) {
        await Future<void>.delayed(_pollingInterval);
        if (!ref.mounted) return;

        currentResult = await repository.checkInvoiceStatus(
          currentResult.invoiceId,
        );

        state = state.copyWith(
          status: currentResult.status,
          result: currentResult,
        );

        if (currentResult.isFinal) return;
      }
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
    }
  }

  void reset() {
    state = InvoicingEmissionState(
      rateLimitSecondsRemaining: state.rateLimitSecondsRemaining,
    );
  }
}

final invoicingControllerProvider =
    NotifierProvider<InvoicingController, InvoicingEmissionState>(
      InvoicingController.new,
    );
