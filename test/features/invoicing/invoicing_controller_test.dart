import 'dart:async';

import 'package:billify/core/network/api_exception.dart';
import 'package:billify/features/invoicing/data/invoicing_repository.dart';
import 'package:billify/features/invoicing/data/location_service.dart';
import 'package:billify/features/invoicing/domain/invoice_draft.dart';
import 'package:billify/features/invoicing/domain/invoice_emission_result.dart';
import 'package:billify/features/invoicing/domain/invoicing_controller.dart';
import 'package:billify/features/products/domain/product.dart';
import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

class _FakeLocationService extends LocationService {
  GeoCoordinates? coordinates = const GeoCoordinates(
    latitude: 18.4861,
    longitude: -69.9312,
  );

  @override
  Future<GeoCoordinates?> getCurrentCoordinates() async => coordinates;
}

class _FakeInvoicingRepository extends InvoicingRepository {
  _FakeInvoicingRepository() : super(Dio());

  int emitCalls = 0;
  int pollCalls = 0;
  Object? nextError;
  Object? nextPollError;
  Completer<InvoiceEmissionResult>? pendingPollCompleter;
  InvoiceEmissionStatus initialEmitStatus = InvoiceEmissionStatus.accepted;
  InvoiceEmissionStatus pollResultStatus = InvoiceEmissionStatus.accepted;

  @override
  Future<InvoiceEmissionResult> emitInvoice(InvoiceDraft draft) async {
    emitCalls++;
    if (nextError != null) {
      throw nextError!;
    }
    return InvoiceEmissionResult(
      invoiceId: 'inv-$emitCalls',
      encf: 'E32000000000$emitCalls',
      status: initialEmitStatus,
      message: initialEmitStatus == InvoiceEmissionStatus.accepted
          ? 'Aceptado'
          : 'En proceso DGII',
    );
  }

  @override
  Future<InvoiceEmissionResult> checkInvoiceStatus(String invoiceId) async {
    pollCalls++;
    if (pendingPollCompleter != null) {
      return pendingPollCompleter!.future;
    }
    if (nextPollError != null) {
      throw nextPollError!;
    }
    return InvoiceEmissionResult(
      invoiceId: invoiceId,
      encf: 'E320000000001',
      status: pollResultStatus,
      message: pollResultStatus == InvoiceEmissionStatus.accepted
          ? 'Aceptado'
          : 'En proceso DGII',
    );
  }
}

void main() {
  final validDraft = InvoiceDraft(
    items: [
      InvoiceDraftItem(
        product: const Product(
          id: 'p1',
          name: 'Teclado Mecánico',
          price: 1000,
          itbisRate: 18,
        ),
        quantity: 1,
      ),
    ],
  );

  test(
    'permite emitir una segunda factura sin llamar reset() cuando la anterior ya quedó en estado final (accepted/rejected)',
        () async {
      final fakeRepo = _FakeInvoicingRepository();
      final container = ProviderContainer(
        overrides: [
          locationServiceProvider.overrideWithValue(_FakeLocationService()),
          invoicingRepositoryProvider.overrideWithValue(fakeRepo),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(invoicingControllerProvider.notifier);

      await controller.emitDraft(validDraft);
      final firstState = container.read(invoicingControllerProvider);
      expect(firstState.status, InvoiceEmissionStatus.accepted);
      expect(firstState.result?.invoiceId, 'inv-1');
      expect(firstState.canEmitDraft(validDraft), isTrue);

      // Emite de nuevo sin llamar reset() (como cuando el usuario cierra el diálogo con atrás).
      await controller.emitDraft(validDraft);
      final secondState = container.read(invoicingControllerProvider);
      expect(fakeRepo.emitCalls, 2);
      expect(secondState.status, InvoiceEmissionStatus.accepted);
      expect(secondState.result?.invoiceId, 'inv-2');
    },
  );

  test(
    'no emite si GPS devuelve null y no consume cuota del límite',
        () async {
      final fakeLocation = _FakeLocationService()..coordinates = null;
      final fakeRepo = _FakeInvoicingRepository();

      final container = ProviderContainer(
        overrides: [
          locationServiceProvider.overrideWithValue(fakeLocation),
          invoicingRepositoryProvider.overrideWithValue(fakeRepo),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(invoicingControllerProvider.notifier);

      await controller.emitDraft(validDraft);
      final errorState = container.read(invoicingControllerProvider);

      expect(fakeRepo.emitCalls, 0);
      expect(errorState.status, InvoiceEmissionStatus.error);
      expect(
        errorState.errorMessage,
        'No se pudo obtener la ubicación. Verifica que el GPS y los permisos estén activos.',
      );

      // Al activar ubicación, aún conserva las 10 emisiones completas de la ventana.
      fakeLocation.coordinates = const GeoCoordinates(
        latitude: 18.4861,
        longitude: -69.9312,
      );
      for (var i = 0; i < 10; i++) {
        await controller.emitDraft(validDraft);
        expect(
          container.read(invoicingControllerProvider).status,
          InvoiceEmissionStatus.accepted,
        );
      }
      expect(fakeRepo.emitCalls, 10);
    },
  );

  test(
    'bloquea la emisión 11 dentro de 1 minuto y libera al expirar la ventana de 60s',
        () async {
      var simulatedNow = DateTime(2026, 12, 5, 18, 0, 0);
      final fakeRepo = _FakeInvoicingRepository();
      final container = ProviderContainer(
        overrides: [
          locationServiceProvider.overrideWithValue(_FakeLocationService()),
          invoicingRepositoryProvider.overrideWithValue(fakeRepo),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(invoicingControllerProvider.notifier)
        ..clock = () => simulatedNow;

      for (var i = 0; i < 10; i++) {
        await controller.emitDraft(validDraft);
        final current = container.read(invoicingControllerProvider);
        expect(current.status, InvoiceEmissionStatus.accepted);
        expect(current.isRateLimited, isFalse);
      }

      expect(fakeRepo.emitCalls, 10);

      // Intento 11 dentro del mismo minuto: queda bloqueado.
      await controller.emitDraft(validDraft);
      final blockedState = container.read(invoicingControllerProvider);

      expect(fakeRepo.emitCalls, 10);
      expect(blockedState.isRateLimited, isTrue);
      expect(blockedState.rateLimitSecondsRemaining, 60);
      expect(blockedState.canEmitDraft(validDraft), isFalse);
      expect(blockedState.status, InvoiceEmissionStatus.error);

      // Simula expiración de la ventana de 60 segundos.
      controller.clearRateLimitForTest();
      simulatedNow = simulatedNow.add(const Duration(seconds: 61));

      await controller.emitDraft(validDraft);
      final afterWindowState = container.read(invoicingControllerProvider);
      expect(fakeRepo.emitCalls, 11);
      expect(afterWindowState.status, InvoiceEmissionStatus.accepted);
    },
  );

  test(
    'maneja respuesta HTTP 429 en el POST inicial y activa bloqueo temporal',
        () async {
      final fakeRepo = _FakeInvoicingRepository()
        ..nextError = const RateLimitException(
          retryAfter: Duration(seconds: 45),
          message: 'Límite de peticiones excedido en el servidor.',
        );

      final container = ProviderContainer(
        overrides: [
          locationServiceProvider.overrideWithValue(_FakeLocationService()),
          invoicingRepositoryProvider.overrideWithValue(fakeRepo),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(invoicingControllerProvider.notifier);
      await controller.emitDraft(validDraft);

      final state = container.read(invoicingControllerProvider);
      expect(state.status, InvoiceEmissionStatus.error);
      expect(state.isRateLimited, isTrue);
      expect(state.rateLimitSecondsRemaining, 45);
      expect(state.canEmitDraft(validDraft), isFalse);
      expect(
        state.errorMessage,
        'Límite de peticiones excedido en el servidor.',
      );
    },
  );

  test(
    'pasa a pending (no ocupado) tras 10 intentos sin estado final o ante HTTP 429/error en polling y permite refreshStatus()',
        () async {
      final fakeRepo = _FakeInvoicingRepository()
        ..initialEmitStatus = InvoiceEmissionStatus.polling
        ..pollResultStatus = InvoiceEmissionStatus.polling;

      final container = ProviderContainer(
        overrides: [
          locationServiceProvider.overrideWithValue(_FakeLocationService()),
          invoicingRepositoryProvider.overrideWithValue(fakeRepo),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(invoicingControllerProvider.notifier)
        ..pollingInterval = Duration.zero;

      await controller.emitDraft(validDraft);

      final afterMaxAttempts = container.read(invoicingControllerProvider);
      expect(fakeRepo.emitCalls, 1);
      expect(fakeRepo.pollCalls, 10);
      expect(afterMaxAttempts.hasCreatedInvoice, isTrue);
      expect(afterMaxAttempts.result?.invoiceId, 'inv-1');
      expect(afterMaxAttempts.status, InvoiceEmissionStatus.pending);
      expect(afterMaxAttempts.isBusy, isFalse);
      expect(afterMaxAttempts.canEmitDraft(validDraft), isFalse);

      // Si ocurre HTTP 429 en refreshStatus(), conserva pending y activa bloqueo temporal.
      fakeRepo.nextPollError = const RateLimitException(
        retryAfter: Duration(seconds: 30),
        message: 'Demasiadas consultas de estado.',
      );
      await controller.refreshStatus();

      final pollingBlockedState = container.read(invoicingControllerProvider);
      expect(pollingBlockedState.status, InvoiceEmissionStatus.pending);
      expect(pollingBlockedState.isBusy, isFalse);
      expect(pollingBlockedState.canEmitDraft(validDraft), isFalse);
      expect(pollingBlockedState.isRateLimited, isTrue);
      expect(pollingBlockedState.rateLimitSecondsRemaining, 30);

      // Al expirar la cuenta regresiva del 429, vuelve a pending limpio (sin error).
      controller.clearRateLimitForTest();
      final afterCountdown = container.read(invoicingControllerProvider);
      expect(afterCountdown.status, InvoiceEmissionStatus.pending);
      expect(afterCountdown.errorMessage, isNull);

      // Reanudar consulta exitosa con refreshStatus() lleva a accepted sin re-emitir.
      final emitCallsBeforeRefresh = fakeRepo.emitCalls;
      fakeRepo
        ..nextPollError = null
        ..pollResultStatus = InvoiceEmissionStatus.accepted;

      await controller.refreshStatus();
      final finalState = container.read(invoicingControllerProvider);
      expect(fakeRepo.emitCalls, emitCallsBeforeRefresh);
      expect(finalState.status, InvoiceEmissionStatus.accepted);
    },
  );

  test(
    'protege refreshStatus() contra dos bucles de consulta simultáneos',
        () async {
      final fakeRepo = _FakeInvoicingRepository()
        ..initialEmitStatus = InvoiceEmissionStatus.polling
        ..nextPollError = Exception('Tiempo de espera agotado');

      final container = ProviderContainer(
        overrides: [
          locationServiceProvider.overrideWithValue(_FakeLocationService()),
          invoicingRepositoryProvider.overrideWithValue(fakeRepo),
        ],
      );
      addTearDown(container.dispose);

      final controller = container.read(invoicingControllerProvider.notifier)
        ..pollingInterval = Duration.zero;

      await controller.emitDraft(validDraft);
      expect(
        container.read(invoicingControllerProvider).status,
        InvoiceEmissionStatus.pending,
      );

      final completer = Completer<InvoiceEmissionResult>();
      fakeRepo
        ..nextPollError = null
        ..pendingPollCompleter = completer;

      final callsBefore = fakeRepo.pollCalls;

      final firstRefresh = controller.refreshStatus();
      final secondRefresh = controller.refreshStatus();

      // Solo entra un bucle de consulta aunque se dispare dos veces seguidas.
      expect(fakeRepo.pollCalls, callsBefore + 1);

      completer.complete(
        const InvoiceEmissionResult(
          invoiceId: 'inv-1',
          encf: 'E320000000001',
          status: InvoiceEmissionStatus.accepted,
          message: 'Aceptado',
        ),
      );

      await Future.wait([firstRefresh, secondRefresh]);
      expect(fakeRepo.pollCalls, callsBefore + 1);
      expect(
        container.read(invoicingControllerProvider).status,
        InvoiceEmissionStatus.accepted,
      );
    },
  );
}