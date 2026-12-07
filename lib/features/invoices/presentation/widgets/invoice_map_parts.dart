// Yassil Del Orbe 2024-2536 (rol 6 - Mis facturas)
import 'package:billify/features/invoices/domain/invoice.dart';
import 'package:billify/features/invoices/presentation/widgets/invoice_status_chip.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';
import 'package:url_launcher/url_launcher.dart';

/// Centro por defecto si no hay facturas con ubicación (Santo Domingo).
const LatLng defaultMapCenter = LatLng(18.4861, -69.9312);

/// Capa del mapa con los cuadros de OpenStreetMap (no necesita API key).
TileLayer invoiceTileLayer() => TileLayer(
  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
  userAgentPackageName: 'com.gtech.billify',
);

/// Crédito que exige OpenStreetMap al usar sus mapas.
Widget invoiceMapAttribution() => RichAttributionWidget(
  attributions: [
    TextSourceAttribution(
      'OpenStreetMap',
      onTap: () => launchUrl(
        Uri.parse('https://www.openstreetmap.org/copyright'),
        mode: LaunchMode.externalApplication,
      ),
    ),
  ],
);

/// Marcador de una factura, del color de su estado.
Marker invoiceMarker(
    BuildContext context,
    Invoice invoice, {
      VoidCallback? onTap,
    }) {
  final color = invoiceStatusColor(context, invoice);
  return Marker(
    point: LatLng(invoice.latitude!, invoice.longitude!),
    width: 44,
    height: 44,
    alignment: Alignment.topCenter,
    child: GestureDetector(
      onTap: onTap,
      child: Semantics(
        label: 'Factura ${invoice.ncf}',
        button: onTap != null,
        child: Icon(Icons.location_on, size: 44, color: color),
      ),
    ),
  );
}