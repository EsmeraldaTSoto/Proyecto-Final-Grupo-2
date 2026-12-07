import 'package:billify/features/dashboard/domain/dashboard_stats.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  group('DashboardStats.fromJson', () {
    test('parsea correctamente el payload completo de GET /estadisticas', () {
      final stats = DashboardStats.fromJson({
        'rango': {'desde': '2026-11-08', 'hasta': '2026-12-07'},
        'resumen': {
          'facturas': 14,
          'total': 185400.50,
          'itbis': '28281.36',
          'promedio': 13242.89,
          'factura_mayor': 52000,
          'clientes': 6,
          'productos': 15,
          'borradores': 1,
        },
        'por_estado': {
          'enviado': 2,
          'aceptado': 10,
          'aceptado_obs': 1,
          'rechazado': 1,
        },
        'por_tipo': [
          {
            'tipo_ecf': '31',
            'nombre': 'Crédito Fiscal',
            'cantidad': 6,
            'total': 125000.0,
            'itbis': 19067.8,
          },
          {
            'tipo_ecf': '32',
            'nombre': '',
            'cantidad': 8,
            'total': 60400.5,
            'itbis': 9213.56,
          },
        ],
        'por_dia': [
          {
            'periodo': '2026-12-07',
            'cantidad': 5,
            'total': 62000,
            'itbis': 9458,
          },
        ],
        'por_mes': [
          {
            'periodo': '2026-12',
            'cantidad': 14,
            'total': 185400,
            'itbis': 28281,
          },
        ],
        'top_clientes': [
          {
            'rnc': '101845921',
            'nombre': 'Supermercados Nacional SRL',
            'cantidad': 4,
            'total': 78000.0,
          },
          {'rnc': '', 'nombre': '', 'cantidad': 2, 'total': 12000.0},
        ],
        'top_productos': [
          {
            'descripcion': 'Servicio de Desarrollo Web',
            'cantidad': 4,
            'veces': 4,
            'total': 96000.0,
          },
        ],
      });

      expect(stats.fromDate, '2026-11-08');
      expect(stats.toDate, '2026-12-07');
      expect(stats.summary.invoicesCount, 14);
      expect(stats.summary.totalAmount, 185400.50);
      expect(stats.summary.totalItbis, 28281.36);
      expect(stats.summary.highestInvoice, 52000.0);
      expect(stats.byStatus.accepted, 10);
      expect(stats.byStatus.acceptedWithObs, 1);
      expect(stats.byStatus.sent, 2);
      expect(stats.byStatus.rejected, 1);
      expect(stats.byType, hasLength(2));
      expect(stats.byType[1].name, 'Tipo 32');
      expect(stats.byDay, hasLength(1));
      expect(stats.byMonth, hasLength(1));
      expect(stats.topClients[0].name, 'Supermercados Nacional SRL');
      expect(stats.topClients[1].name, 'Consumidor Final');
      expect(stats.topProducts[0].description, 'Servicio de Desarrollo Web');
    });

    test('maneja valores nulos o vacíos sin lanzar excepciones', () {
      final stats = DashboardStats.fromJson(const {});

      expect(stats.fromDate, isNull);
      expect(stats.toDate, isNull);
      expect(stats.summary.invoicesCount, 0);
      expect(stats.summary.totalAmount, 0.0);
      expect(stats.byType, isEmpty);
      expect(stats.byDay, isEmpty);
      expect(stats.byMonth, isEmpty);
      expect(stats.topClients, isEmpty);
      expect(stats.topProducts, isEmpty);
    });
  });
}
