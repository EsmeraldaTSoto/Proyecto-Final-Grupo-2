// Yassil Del Orbe 2024-2536 (rol 6 - Mis facturas)
import 'package:billify/features/invoices/domain/invoice.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('lee una factura tal como la devuelve el API', () {
    final invoice = Invoice.fromJson({
      'id': '6b15761e8424bfee8d0084cd',
      'tipo_ecf': '32',
      'tipo_nombre': 'Factura de Consumo',
      'ncf': 'E320000002004',
      'fecha_emision': '2026-12-06',
      'receptor': {'rnc': null, 'razon_social': null, 'direccion': null},
      'subtotal': 125,
      'total_itbis': 18,
      'total': 143,
      'estado_dgii': 'rechazado',
      'track_id': null,
      'mensaje_dgii': 'Respuesta vacía (HTTP: 500)',
      'ubicacion': {'latitud': 18.4861, 'longitud': -69.9312},
      'anulada': false,
      'saldo': 143,
      'items': [
        {
          'linea': 1,
          'descripcion': 'Refresco',
          'cantidad': 2,
          'precio_unitario': 50,
          'descuento': 0,
          'tasa_itbis': 18,
          'itbis': 18,
          'subtotal': 100,
        },
        {
          'linea': 2,
          'descripcion': 'Pan',
          'cantidad': 1,
          'precio_unitario': 25,
          'tasa_itbis': 0,
          'itbis': 0,
          'subtotal': 25,
        },
      ],
    });

    expect(invoice.ncf, 'E320000002004');
    expect(invoice.typeLabel, 'E32');
    expect(invoice.status, InvoiceStatus.rejected);
    expect(invoice.receiver.isEmpty, isTrue);
    expect(invoice.receiverLabel, 'Consumidor final');
    expect(invoice.total, 143);
    expect(invoice.issueDate, DateTime(2026, 12, 6));
    expect(invoice.trackId, isNull);
    expect(invoice.hasLocation, isTrue);
    expect(invoice.longitude, -69.9312);
    expect(invoice.lines, hasLength(2));
    expect(invoice.lines.first.description, 'Refresco');
    expect(invoice.lines.first.itbis, 18);
    expect(invoice.lines.last.discount, 0);
  });

  test('traduce los estados de la DGII', () {
    expect(InvoiceStatus.fromCode('enviado'), InvoiceStatus.sent);
    expect(InvoiceStatus.fromCode('ACEPTADO'), InvoiceStatus.accepted);
    expect(
      InvoiceStatus.fromCode('aceptado_obs'),
      InvoiceStatus.acceptedWithNotes,
    );
    expect(InvoiceStatus.fromCode(null), InvoiceStatus.unknown);
    expect(InvoiceStatus.sent.isFinal, isFalse);
    expect(InvoiceStatus.rejected.isFinal, isTrue);
  });

  test('muestra el RNC si no hay razón social y descarta la ubicación 0,0', () {
    final invoice = Invoice.fromJson({
      'id': 7,
      'tipo_ecf': '31',
      'receptor': {'rnc': '131880681', 'razon_social': ''},
      'total': '2360.00',
      'ubicacion': {'latitud': 0, 'longitud': 0},
    });

    expect(invoice.id, '7');
    expect(invoice.receiverLabel, 'RNC 131880681');
    expect(invoice.total, 2360);
    expect(invoice.hasLocation, isFalse);
    expect(invoice.lines, isEmpty);
  });

  test('lee el link público para compartir', () {
    final link = InvoiceShareLink.fromJson({
      'url': 'https://example.test/archivos/abc',
      'whatsapp_url': 'https://wa.me/?text=hola',
      'mailto_url': '',
      'expira': '2999-01-01T00:00:00Z',
    });

    expect(link.whatsappUrl, 'https://wa.me/?text=hola');
    expect(link.mailtoUrl, isNull);
    expect(link.isValid, isTrue);
  });
}