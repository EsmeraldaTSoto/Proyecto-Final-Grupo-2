// Elian M. Ramirez Luciano 2019-7587

/// Datos extraídos directamente del texto o URL contenida en el código QR.
class QrPayloadInfo {
  const QrPayloadInfo({
    required this.raw,
    this.invoiceId,
    this.encf,
    this.issuerRnc,
    this.buyerRnc,
    this.totalAmount,
    this.securityCode,
    this.issueDate,
    this.verificationUrl,
  });

  factory QrPayloadInfo.parse(String rawInput) {
    final raw = rawInput.trim();
    final uri = Uri.tryParse(raw);

    if (uri != null && uri.hasScheme && uri.host.isNotEmpty) {
      final params = <String, String>{};
      uri.queryParameters.forEach((key, value) {
        params[key.toLowerCase()] = value.trim();
      });

      String? pickParam(List<String> keys) {
        for (final k in keys) {
          final v = params[k];
          if (v != null && v.isNotEmpty) return v;
        }
        return null;
      }

      String? idFromPath;
      if (uri.pathSegments.length >= 2 &&
          uri.pathSegments[uri.pathSegments.length - 2] == 'facturas') {
        idFromPath = uri.pathSegments.last;
      }

      return QrPayloadInfo(
        raw: raw,
        invoiceId: pickParam(['id', 'factura_id']) ?? idFromPath,
        encf: pickParam(['encf', 'ncf']),
        issuerRnc: pickParam(['rncemisor', 'rnc_emisor', 'rnc']),
        buyerRnc: pickParam(['rnccomprador', 'rnc_receptor']),
        totalAmount: double.tryParse(
          pickParam(['montototal', 'monto_total', 'total']) ?? '',
        ),
        securityCode: pickParam(['codigoseguridad', 'codigo_seguridad']),
        issueDate: pickParam(['fechaemision', 'fecha_emision', 'fecha']),
        verificationUrl: raw,
      );
    }

    final upper = raw.toUpperCase();
    final isEncf = RegExp(r'^E\d{12}$').hasMatch(upper);
    final isNumericId = RegExp(r'^\d+$').hasMatch(raw);

    return QrPayloadInfo(
      raw: raw,
      invoiceId: isNumericId ? raw : null,
      encf: isEncf ? upper : null,
    );
  }

  final String raw;
  final String? invoiceId;
  final String? encf;
  final String? issuerRnc;
  final String? buyerRnc;
  final double? totalAmount;
  final String? securityCode;
  final String? issueDate;
  final String? verificationUrl;

  /// Verifica estrictamente que la URL use HTTPS y pertenezca a DGII o al API.
  static bool isOfficialHttpsUrl(String? rawUrl) {
    final uri = Uri.tryParse((rawUrl ?? '').trim());
    if (uri == null || uri.scheme.toLowerCase() != 'https') return false;
    final host = uri.host.toLowerCase();
    return host == 'dgii.gov.do' ||
        host.endsWith('.dgii.gov.do') ||
        host == 'factura.ia3x.com';
  }

  bool get isDgiiUrl => isOfficialHttpsUrl(verificationUrl);

  String get lookupTerm => encf ?? invoiceId ?? raw;
}

/// Datos de la factura verificada desde el API del sistema.
class VerifiedInvoice {
  const VerifiedInvoice({
    required this.id,
    this.encf = '',
    this.type = '',
    this.status = '',
    this.clientName = '',
    this.clientRnc = '',
    this.total = 0,
    this.securityCode = '',
    this.dgiiUrl,
    this.issuedAt,
  });

  factory VerifiedInvoice.fromJson(Map<String, dynamic> json) {
    final client = json['cliente'];
    final clientName = client is Map<String, dynamic>
        ? (client['nombre']?.toString() ?? '')
        : (json['cliente_nombre']?.toString() ??
              json['receptor_nombre']?.toString() ??
              '');
    final clientRnc = client is Map<String, dynamic>
        ? (client['rnc']?.toString() ?? '')
        : (json['rnc_receptor']?.toString() ??
              json['cliente_rnc']?.toString() ??
              '');

    final rawUrl =
        (json['url_dgii'] ?? json['qr_url'] ?? json['url_verificacion'])
            ?.toString()
            .trim() ??
        '';

    return VerifiedInvoice(
      id: json['id']?.toString() ?? '',
      encf: (json['encf'] ?? json['ncf'] ?? '').toString(),
      type: (json['tipo_ecf'] ?? json['tipo'] ?? '').toString(),
      status: (json['estado_dgii'] ?? json['estado'] ?? 'Emitida').toString(),
      clientName: clientName,
      clientRnc: clientRnc,
      total:
          double.tryParse('${json['total'] ?? json['monto_total'] ?? 0}') ?? 0,
      securityCode: (json['codigo_seguridad'] ?? '').toString(),
      dgiiUrl: rawUrl.isEmpty ? null : rawUrl,
      issuedAt: DateTime.tryParse(
        '${json['fecha_emision'] ?? json['creado'] ?? ''}',
      ),
    );
  }

  final String id;
  final String encf;
  final String type;
  final String status;
  final String clientName;
  final String clientRnc;
  final double total;
  final String securityCode;
  final String? dgiiUrl;
  final DateTime? issuedAt;
}

/// Resultado consolidado de la validación de un código QR.
class QrVerificationResult {
  const QrVerificationResult({
    required this.payload,
    this.invoice,
    this.valid,
    this.message,
  });

  final QrPayloadInfo payload;
  final VerifiedInvoice? invoice;

  /// Veredicto `valida` de GET /facturas/verificar; manda sobre la
  /// comparación local cuando viene.
  final bool? valid;

  /// Mensaje del API que explica el resultado.
  final String? message;

  bool get foundInSystem => invoice != null;

  /// Detecta discrepancias entre los datos del QR y la factura registrada.
  bool get hasDataMismatch {
    if (valid != null) return foundInSystem && !valid!;
    final inv = invoice;
    if (inv == null) return false;

    final qrAmount = payload.totalAmount;
    if (qrAmount != null && (qrAmount - inv.total).abs() > 0.01) {
      return true;
    }

    final qrCode = payload.securityCode?.trim() ?? '';
    final invCode = inv.securityCode.trim();
    if (qrCode.isNotEmpty &&
        invCode.isNotEmpty &&
        qrCode.toUpperCase() != invCode.toUpperCase()) {
      return true;
    }

    return false;
  }

  /// Solo se considera verificada si existe en el sistema y los datos coinciden.
  bool get isValid => valid ?? (foundInSystem && !hasDataMismatch);

  /// Devuelve el enlace externo únicamente si usa HTTPS y un host oficial.
  String? get officialExternalUrl {
    final candidate = invoice?.dgiiUrl ?? payload.verificationUrl;
    if (candidate == null || !QrPayloadInfo.isOfficialHttpsUrl(candidate)) {
      return null;
    }
    return candidate;
  }
}
