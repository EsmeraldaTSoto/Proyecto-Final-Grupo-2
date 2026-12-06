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
    'no emite si GPS devuelve null ("Activa la ubicación") y no consume cuota del límite',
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
      expect(errorState.errorMessage, 'Activa la ubicación');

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
    'si llega HTTP 429 durante polling con invoiceId existente, mantiene pending/polling sin re-emitir y permite refreshStatus()',
        () async {
      final fakeRepo = _FakeInvoicingRepository()
        ..initialEmitStatus = InvoiceEmissionStatus.polling
        ..nextPollError = const RateLimitException(
          retryAfter: Duration(seconds: 30),
          message: 'Demasiadas consultas de estado.',
        );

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

      final pollingBlockedState = container.read(invoicingControllerProvider);
      expect(fakeRepo.emitCalls, 1);
      expect(fakeRepo.pollCalls, 1);
      expect(pollingBlockedState.hasCreatedInvoice, isTrue);
      expect(pollingBlockedState.result?.invoiceId, 'inv-1');
      // Nunca pasa a error ni permite emitir de nuevo.
      expect(pollingBlockedState.status, InvoiceEmissionStatus.polling);
      expect(pollingBlockedState.canEmitDraft(validDraft), isFalse);
      expect(pollingBlockedState.isRateLimited, isTrue);
      expect(pollingBlockedState.rateLimitSecondsRemaining, 30);

      // Probamos refreshStatus() directamente cuando una factura queda en polling tras error:
      controller.reset();
      controller.clearRateLimitForTest();
      fakeRepo
        ..initialEmitStatus = InvoiceEmissionStatus.polling
        ..nextPollError = Exception('Servicio DGII ocupado.');
      await controller.emitDraft(validDraft);
      final stateAfterError = container.read(invoicingControllerProvider);
      expect(stateAfterError.status, InvoiceEmissionStatus.polling);
      expect(stateAfterError.canEmitDraft(validDraft), isFalse);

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
}