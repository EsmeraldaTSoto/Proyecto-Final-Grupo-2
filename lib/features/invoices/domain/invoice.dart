// Yassil Del Orbe 2024-2536 (rol 6 - Mis facturas)

/// Estado de la factura en la DGII (`estado_dgii` del API).
enum InvoiceStatus {
  sent('enviado', 'En proceso'),
  accepted('aceptado', 'Aceptada'),
  acceptedWithNotes('aceptado_obs', 'Aceptada con observaciones'),
  rejected('rechazado', 'Rechazada'),
  unknown('', 'Desconocido');

  const InvoiceStatus(this.code, this.label);

  final String code;
  final String label;

  static InvoiceStatus fromCode(String? value) {
    final code = (value ?? '').trim().toLowerCase();
    for (final status in values) {
      if (status != unknown && status.code == code) return status;
    }
    return unknown;
  }

  /// La DGII ya respondió y el estado no va a cambiar.
  bool get isFinal => this != sent && this != unknown;
}

/// Receptor (cliente) de la factura. En las de consumo (32) puede venir vacío.
class InvoiceReceiver {
  const InvoiceReceiver({this.rnc, this.name = '', this.address = ''});

  factory InvoiceReceiver.fromJson(Map<String, dynamic> json) {
    final rnc = json['rnc']?.toString().trim();
    return InvoiceReceiver(
      rnc: rnc == null || rnc.isEmpty ? null : rnc,
      name: json['razon_social']?.toString().trim() ?? '',
      address: json['direccion']?.toString().trim() ?? '',
    );
  }

  final String? rnc;
  final String name;
  final String address;

  bool get isEmpty => rnc == null && name.isEmpty;
}

/// Una línea de detalle de la factura (`items[]`).
class InvoiceLine {
  const InvoiceLine({
    required this.number,
    required this.description,
    required this.quantity,
    required this.unitPrice,
    this.discount = 0,
    this.itbisRate = 0,
    this.itbis = 0,
    this.subtotal = 0,
  });

  factory InvoiceLine.fromJson(Map<String, dynamic> json) => InvoiceLine(
    number: _int(json['linea']) ?? 0,
    description: json['descripcion']?.toString() ?? '',
    quantity: _double(json['cantidad']) ?? 0,
    unitPrice: _double(json['precio_unitario']) ?? 0,
    discount: _double(json['descuento']) ?? 0,
    itbisRate: _int(json['tasa_itbis']) ?? 0,
    itbis: _double(json['itbis']) ?? 0,
    subtotal: _double(json['subtotal']) ?? 0,
  );

  final int number;
  final String description;
  final double quantity;
  final double unitPrice;
  final double discount;
  final int itbisRate;
  final double itbis;

  /// Monto de la línea sin ITBIS (después del descuento).
  final double subtotal;
}

/// Factura tal como la devuelven GET /facturas y GET /facturas/{id}.
class Invoice {
  const Invoice({
    required this.id,
    required this.type,
    required this.status,
    this.typeName = '',
    this.ncf = '',
    this.issueDate,
    this.receiver = const InvoiceReceiver(),
    this.subtotal = 0,
    this.totalItbis = 0,
    this.total = 0,
    this.balance,
    this.dgiiMessage,
    this.trackId,
    this.latitude,
    this.longitude,
    this.qrUrl,
    this.cancelled = false,
    this.lines = const [],
    this.signatureUrls = const [],
    this.createdAt,
  });

  factory Invoice.fromJson(Map<String, dynamic> json) {
    final location = json['ubicacion'];
    final receiver = json['receptor'];
    final items = json['items'];
    final attachments = json['adjuntos'];

    return Invoice(
      id: json['id'].toString(),
      type: json['tipo_ecf']?.toString() ?? '',
      typeName: json['tipo_nombre']?.toString() ?? '',
      ncf: json['ncf']?.toString() ?? '',
      issueDate: DateTime.tryParse('${json['fecha_emision']}'),
      receiver: receiver is Map<String, dynamic>
          ? InvoiceReceiver.fromJson(receiver)
          : const InvoiceReceiver(),
      subtotal: _double(json['subtotal']) ?? 0,
      totalItbis: _double(json['total_itbis']) ?? 0,
      total: _double(json['total']) ?? 0,
      balance: _double(json['saldo']),
      status: InvoiceStatus.fromCode(json['estado_dgii']?.toString()),
      dgiiMessage: _text(json['mensaje_dgii']),
      trackId: _text(json['track_id']),
      latitude: location is Map ? _double(location['latitud']) : null,
      longitude: location is Map ? _double(location['longitud']) : null,
      qrUrl: _text(json['qr_url']),
      cancelled: json['anulada'] == true,
      lines: items is List
          ? [
        for (final item in items)
          if (item is Map<String, dynamic>) InvoiceLine.fromJson(item),
      ]
          : const [],
      signatureUrls: attachments is List
          ? [
              for (final item in attachments)
                if (item is Map && item['categoria'] == 'firma' && item['url'] != null)
                  '${item['url']}',
            ]
          : const [],
      createdAt: DateTime.tryParse('${json['creado']}'),
    );
  }

  final String id;

  /// Código e-CF: '31', '32', '33', '34', '44' o '45'.
  final String type;

  /// Nombre del tipo, por ejemplo "Crédito Fiscal".
  final String typeName;
  final String ncf;
  final DateTime? issueDate;
  final InvoiceReceiver receiver;
  final double subtotal;
  final double totalItbis;
  final double total;

  /// Total menos notas de crédito. Null si el API no lo envía.
  final double? balance;
  final InvoiceStatus status;
  final String? dgiiMessage;
  final String? trackId;
  final double? latitude;
  final double? longitude;

  /// Contenido del QR (URL de consulta del timbre en la DGII).
  /// URLs públicas de las firmas adjuntas (categoría `firma`).
  final List<String> signatureUrls;

  final String? qrUrl;
  final bool cancelled;
  final List<InvoiceLine> lines;
  final DateTime? createdAt;

  /// Tiene coordenadas para dibujarla en el mapa.
  bool get hasLocation =>
      latitude != null &&
          longitude != null &&
          !(latitude == 0 && longitude == 0);

  /// Nombre para mostrar del receptor ("Consumidor final" si no tiene).
  String get receiverLabel {
    if (receiver.name.isNotEmpty) return receiver.name;
    if (receiver.rnc != null) return 'RNC ${receiver.rnc}';
    return 'Consumidor final';
  }

  /// Etiqueta corta del tipo, por ejemplo "E31".
  String get typeLabel => type.isEmpty ? 'e-CF' : 'E$type';

  /// Fecha de emisión, o la de creación si no viene.
  DateTime? get date => issueDate ?? createdAt;
}

/// Link público temporal del PDF (POST /facturas/{id}/compartir).
class InvoiceShareLink {
  const InvoiceShareLink({
    required this.url,
    this.whatsappUrl,
    this.mailtoUrl,
    this.expiresAt,
  });

  factory InvoiceShareLink.fromJson(Map<String, dynamic> json) =>
      InvoiceShareLink(
        url: json['url'].toString(),
        whatsappUrl: _text(json['whatsapp_url']),
        mailtoUrl: _text(json['mailto_url']),
        expiresAt: DateTime.tryParse('${json['expira']}'),
      );

  final String url;
  final String? whatsappUrl;
  final String? mailtoUrl;
  final DateTime? expiresAt;

  /// Sigue sirviendo por al menos un minuto más.
  bool get isValid =>
      expiresAt == null ||
          expiresAt!.isAfter(DateTime.now().add(const Duration(minutes: 1)));
}

double? _double(Object? value) =>
    value is num ? value.toDouble() : double.tryParse('${value ?? ''}');

int? _int(Object? value) =>
    value is num ? value.toInt() : int.tryParse('${value ?? ''}');

String? _text(Object? value) {
  final text = value?.toString().trim();
  return text == null || text.isEmpty ? null : text;
}