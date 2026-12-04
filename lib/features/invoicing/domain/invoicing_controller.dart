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
  });

  final InvoiceEmissionStatus status;
  final InvoiceDraft draft;
  final InvoiceEmissionResult? result;
  final String? errorMessage;

  bool get isBusy =>
      status == InvoiceEmissionStatus.capturingLocation ||
          status == InvoiceEmissionStatus.sending ||
          status == InvoiceEmissionStatus.polling;

  InvoicingEmissionState copyWith({
    InvoiceEmissionStatus? status,
    InvoiceDraft? draft,
    InvoiceEmissionResult? result,
    String? errorMessage,
    bool clearError = false,
  }) {
    return InvoicingEmissionState(
      status: status ?? this.status,
      draft: draft ?? this.draft,
      result: result ?? this.result,
      errorMessage: clearError ? null : (errorMessage ?? this.errorMessage),
    );
  }
}

class InvoicingController extends Notifier<InvoicingEmissionState> {
  static const int _maxPollingAttempts = 10;
  static const Duration _pollingInterval = Duration(seconds: 3);

  @override
  InvoicingEmissionState build() => const InvoicingEmissionState();

  // Flujo completo: captura GPS -> emite factura -> hace polling de estado DGII.
  Future<void> emitDraft(InvoiceDraft draft) async {
    if (!draft.isReadyToEmit || state.isBusy) return;

    state = state.copyWith(
      status: InvoiceEmissionStatus.capturingLocation,
      draft: draft,
      clearError: true,
    );

    final coords =
    await ref.read(locationServiceProvider).getCurrentCoordinates();

    final draftWithLocation = coords != null
        ? draft.copyWith(
      latitude: coords.latitude,
      longitude: coords.longitude,
    )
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
      state = state.copyWith(
        status: InvoiceEmissionStatus.error,
        errorMessage: ApiException.from(error).message,
      );
    }
  }

  void reset() {
    state = const InvoicingEmissionState();
  }
}

final invoicingControllerProvider =
NotifierProvider<InvoicingController, InvoicingEmissionState>(
  InvoicingController.new,
);