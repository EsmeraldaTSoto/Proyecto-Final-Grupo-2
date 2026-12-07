class DashboardSummary {
  const DashboardSummary({
    this.invoicesCount = 0,
    this.totalAmount = 0,
    this.totalItbis = 0,
    this.averageAmount = 0,
    this.highestInvoice = 0,
    this.clientsCount = 0,
    this.productsCount = 0,
    this.draftsCount = 0,
  });

  final int invoicesCount;
  final double totalAmount;
  final double totalItbis;
  final double averageAmount;
  final double highestInvoice;
  final int clientsCount;
  final int productsCount;
  final int draftsCount;

  factory DashboardSummary.fromJson(Map<String, dynamic> json) {
    return DashboardSummary(
      invoicesCount: _toInt(json['facturas']),
      totalAmount: _toDouble(json['total']),
      totalItbis: _toDouble(json['itbis']),
      averageAmount: _toDouble(json['promedio']),
      highestInvoice: _toDouble(json['factura_mayor']),
      clientsCount: _toInt(json['clientes']),
      productsCount: _toInt(json['productos']),
      draftsCount: _toInt(json['borradores']),
    );
  }
}

class DashboardStatusBreakdown {
  const DashboardStatusBreakdown({
    this.sent = 0,
    this.accepted = 0,
    this.acceptedWithObs = 0,
    this.rejected = 0,
  });

  final int sent;
  final int accepted;
  final int acceptedWithObs;
  final int rejected;

  factory DashboardStatusBreakdown.fromJson(Map<String, dynamic> json) {
    return DashboardStatusBreakdown(
      sent: _toInt(json['enviado']),
      accepted: _toInt(json['aceptado']),
      acceptedWithObs: _toInt(json['aceptado_obs']),
      rejected: _toInt(json['rechazado']),
    );
  }
}

class DashboardTypeStat {
  const DashboardTypeStat({
    required this.ecfType,
    required this.name,
    this.count = 0,
    this.total = 0,
    this.itbis = 0,
  });

  final String ecfType;
  final String name;
  final int count;
  final double total;
  final double itbis;

  factory DashboardTypeStat.fromJson(Map<String, dynamic> json) {
    final code = (json['tipo_ecf'] ?? '').toString();
    final rawName = (json['nombre'] ?? '').toString().trim();
    return DashboardTypeStat(
      ecfType: code,
      name: rawName.isEmpty ? 'Tipo $code' : rawName,
      count: _toInt(json['cantidad']),
      total: _toDouble(json['total']),
      itbis: _toDouble(json['itbis']),
    );
  }
}

class DashboardPeriodStat {
  const DashboardPeriodStat({
    required this.period,
    this.count = 0,
    this.total = 0,
    this.itbis = 0,
  });

  final String period;
  final int count;
  final double total;
  final double itbis;

  factory DashboardPeriodStat.fromJson(Map<String, dynamic> json) {
    return DashboardPeriodStat(
      period: (json['periodo'] ?? '').toString(),
      count: _toInt(json['cantidad']),
      total: _toDouble(json['total']),
      itbis: _toDouble(json['itbis']),
    );
  }
}

class DashboardTopClient {
  const DashboardTopClient({
    required this.rnc,
    required this.name,
    this.count = 0,
    this.total = 0,
  });

  final String rnc;
  final String name;
  final int count;
  final double total;

  factory DashboardTopClient.fromJson(Map<String, dynamic> json) {
    final rawName = (json['nombre'] ?? '').toString().trim();
    return DashboardTopClient(
      rnc: (json['rnc'] ?? '').toString(),
      name: rawName.isEmpty ? 'Consumidor Final' : rawName,
      count: _toInt(json['cantidad']),
      total: _toDouble(json['total']),
    );
  }
}

class DashboardTopProduct {
  const DashboardTopProduct({
    required this.description,
    this.quantity = 0,
    this.times = 0,
    this.total = 0,
  });

  final String description;
  final double quantity;
  final int times;
  final double total;

  factory DashboardTopProduct.fromJson(Map<String, dynamic> json) {
    return DashboardTopProduct(
      description: (json['descripcion'] ?? 'Producto').toString(),
      quantity: _toDouble(json['cantidad']),
      times: _toInt(json['veces']),
      total: _toDouble(json['total']),
    );
  }
}

class DashboardStats {
  const DashboardStats({
    this.fromDate,
    this.toDate,
    this.summary = const DashboardSummary(),
    this.byStatus = const DashboardStatusBreakdown(),
    this.byType = const [],
    this.byDay = const [],
    this.byMonth = const [],
    this.topClients = const [],
    this.topProducts = const [],
  });

  final String? fromDate;
  final String? toDate;
  final DashboardSummary summary;
  final DashboardStatusBreakdown byStatus;
  final List<DashboardTypeStat> byType;
  final List<DashboardPeriodStat> byDay;
  final List<DashboardPeriodStat> byMonth;
  final List<DashboardTopClient> topClients;
  final List<DashboardTopProduct> topProducts;

  factory DashboardStats.fromJson(Map<String, dynamic> json) {
    final range = json['rango'] is Map<String, dynamic>
        ? json['rango'] as Map<String, dynamic>
        : const <String, dynamic>{};

    final summaryJson = json['resumen'] is Map<String, dynamic>
        ? json['resumen'] as Map<String, dynamic>
        : const <String, dynamic>{};

    final statusJson = json['por_estado'] is Map<String, dynamic>
        ? json['por_estado'] as Map<String, dynamic>
        : const <String, dynamic>{};

    return DashboardStats(
      fromDate: range['desde']?.toString(),
      toDate: range['hasta']?.toString(),
      summary: DashboardSummary.fromJson(summaryJson),
      byStatus: DashboardStatusBreakdown.fromJson(statusJson),
      byType: _parseList(json['por_tipo'], DashboardTypeStat.fromJson),
      byDay: _parseList(json['por_dia'], DashboardPeriodStat.fromJson),
      byMonth: _parseList(json['por_mes'], DashboardPeriodStat.fromJson),
      topClients: _parseList(json['top_clientes'], DashboardTopClient.fromJson),
      topProducts: _parseList(
        json['top_productos'],
        DashboardTopProduct.fromJson,
      ),
    );
  }
}

List<T> _parseList<T>(
    dynamic rawList,
    T Function(Map<String, dynamic>) mapper,
    ) {
  if (rawList is! List) return const [];
  final result = <T>[];
  for (final item in rawList) {
    if (item is Map<String, dynamic> && item.isNotEmpty) {
      result.add(mapper(item));
    }
  }
  return result;
}

int _toInt(dynamic value) {
  if (value is int) return value;
  if (value is num) return value.toInt();
  if (value is String) return int.tryParse(value) ?? 0;
  return 0;
}

double _toDouble(dynamic value) {
  if (value is double) return value;
  if (value is num) return value.toDouble();
  if (value is String) return double.tryParse(value) ?? 0.0;
  return 0.0;
}