import 'package:billify/features/invoicing/domain/invoice_draft.dart';

class InvoiceEmissionResult {
  const InvoiceEmissionResult({
    required this.invoiceId,
    required this.status,
    this.encf,
    this.trackId,
    this.dgiiStatus,
    this.message,
  });

  factory InvoiceEmissionResult.fromJson(Map<String, dynamic> json) {
    final rawStatus = (json['estado_dgii'] ?? json['estado'] ?? '')
        .toString()
        .toLowerCase();

    return InvoiceEmissionResult(
      invoiceId: (json['id'] ?? json['factura_id'] ?? '').toString(),
      encf: json['encf']?.toString() ?? json['ncf']?.toString(),
      trackId: json['track_id']?.toString() ?? json['trackId']?.toString(),
      dgiiStatus: rawStatus,
      status: _mapStatus(rawStatus),
      message: json['mensaje']?.toString() ?? json['message']?.toString(),
    );
  }

  final String invoiceId;
  final InvoiceEmissionStatus status;
  final String? encf;
  final String? trackId;
  final String? dgiiStatus;
  final String? message;

  bool get isFinal =>
      status == InvoiceEmissionStatus.accepted ||
      status == InvoiceEmissionStatus.rejected ||
      status == InvoiceEmissionStatus.error;

  static InvoiceEmissionStatus _mapStatus(String raw) {
    if (raw.contains('aceptad') || raw == 'accepted' || raw == 'aprobada') {
      return InvoiceEmissionStatus.accepted;
    }
    if (raw.contains('rechazad') || raw == 'rejected' || raw == 'anulada') {
      return InvoiceEmissionStatus.rejected;
    }
    if (raw.contains('error') || raw == 'failed') {
      return InvoiceEmissionStatus.error;
    }
    return InvoiceEmissionStatus.polling;
  }
}
