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
  @override
  Future<GeoCoordinates?> getCurrentCoordinates() async {
    return const GeoCoordinates(latitude: 18.4861, longitude: -69.9312);
  }
}

class _FakeInvoicingRepository extends InvoicingRepository {
  _FakeInvoicingRepository() : super(Dio());

  int emitCalls = 0;
  ApiException? nextError;

  @override
  Future<InvoiceEmissionResult> emitInvoice(InvoiceDraft draft) async {
    emitCalls++;
    if (nextError != null) {
      throw nextError!;
    }
    return InvoiceEmissionResult(
      invoiceId: 'inv-$emitCalls',
      encf: 'E32000000000$emitCalls',
      status: InvoiceEmissionStatus.accepted,
      message: 'Aceptado',
    );
  }

  @override
  Future<InvoiceEmissionResult> checkInvoiceStatus(String invoiceId) async {
    return InvoiceEmissionResult(
      invoiceId: invoiceId,
      encf: 'E320000000001',
      status: InvoiceEmissionStatus.accepted,
      message: 'Aceptado',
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
    'calcula ITBIS reducido (16%), exento (0%) y limita descuento mayor al bruto',
        () {
      final draft16 = InvoiceDraft(
        items: [
          InvoiceDraftItem(
            product: const Product(
              id: 'p1',
              name: 'Producto 16',
              price: 100,
              itbisRate: 16,
            ),
            quantity: 2,
          ),
        ],
      );
      expect(draft16.totalItbis, closeTo(32, 0.001));
      expect(draft16.total, closeTo(232, 0.001));
      expect(draft16.isReadyToEmit, isTrue);

      final draft0 = InvoiceDraft(
        items: [
          InvoiceDraftItem(
            product: const Product(
              id: 'p2',
              name: 'Producto Exento',
              price: 100,
              itbisRate: 0,
            ),
            quantity: 2,
          ),
        ],
      );
      expect(draft0.totalItbis, closeTo(0, 0.001));
      expect(draft0.total, closeTo(200, 0.001));
      expect(draft0.isReadyToEmit, isTrue);

      final clampedDiscountDraft = InvoiceDraft(
        items: [
          InvoiceDraftItem(
            product: const Product(
              id: 'p3',
              name: 'Producto Descuento Alto',
              price: 100,
              itbisRate: 18,
            ),
            quantity: 2,
            discount: 250,
          ),
        ],
      );
      expect(clampedDiscountDraft.totalItbis, closeTo(0, 0.001));
      expect(clampedDiscountDraft.total, closeTo(0, 0.001));
    },
  );

  test(
    'bloquea la emisión número 11 dentro de un minuto y deshabilita emitir',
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

      for (var i = 0; i < 10; i++) {
        await controller.emitDraft(validDraft);
        final current = container.read(invoicingControllerProvider);
        expect(current.status, InvoiceEmissionStatus.accepted);
        expect(current.isRateLimited, isFalse);
      }

      expect(fakeRepo.emitCalls, 10);

      await controller.emitDraft(validDraft);
      final blockedState = container.read(invoicingControllerProvider);

      expect(fakeRepo.emitCalls, 10);
      expect(blockedState.isRateLimited, isTrue);
      expect(blockedState.rateLimitSecondsRemaining, greaterThan(0));
      expect(blockedState.canEmitDraft(validDraft), isFalse);
      expect(blockedState.status, InvoiceEmissionStatus.error);
    },
  );

  test(
    'maneja respuesta HTTP 429 del servidor y activa bloqueo temporal',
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
}