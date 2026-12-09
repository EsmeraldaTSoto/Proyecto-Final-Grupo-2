/// Tasa referencial de una moneda contra el peso dominicano.
class ExchangeRate {
  const ExchangeRate({
    required this.currency,
    required this.name,
    required this.dopPerUnit,
  });

  factory ExchangeRate.fromJson(Map<String, dynamic> json) => ExchangeRate(
    currency: '${json['moneda'] ?? ''}',
    name: '${json['nombre'] ?? ''}',
    dopPerUnit: double.tryParse('${json['dop_por_unidad']}') ?? 0,
  );

  final String currency;
  final String name;
  final double dopPerUnit;
}

/// Resultado de convertir un monto entre dos monedas.
class Conversion {
  const Conversion({
    required this.amount,
    required this.from,
    required this.to,
    required this.result,
    required this.rate,
  });

  factory Conversion.fromJson(Map<String, dynamic> json) => Conversion(
    amount: double.tryParse('${json['monto']}') ?? 0,
    from: '${json['de'] ?? ''}',
    to: '${json['a'] ?? ''}',
    result: double.tryParse('${json['resultado']}') ?? 0,
    rate: double.tryParse('${json['tasa']}') ?? 0,
  );

  final double amount;
  final String from;
  final String to;
  final double result;
  final double rate;
}

/// Respuesta de GET /tasas.
class ExchangeRates {
  const ExchangeRates({
    required this.rates,
    this.source = '',
    this.updatedAt,
    this.conversion,
  });

  factory ExchangeRates.fromJson(Map<String, dynamic> json) {
    final rates = json['tasas'];
    final conversion = json['conversion'];
    return ExchangeRates(
      rates: rates is List
          ? [
              for (final item in rates)
                if (item is Map<String, dynamic>) ExchangeRate.fromJson(item),
            ]
          : const [],
      source: '${json['fuente'] ?? ''}',
      updatedAt: DateTime.tryParse('${json['actualizado'] ?? ''}'),
      conversion: conversion is Map<String, dynamic>
          ? Conversion.fromJson(conversion)
          : null,
    );
  }

  final List<ExchangeRate> rates;
  final String source;
  final DateTime? updatedAt;
  final Conversion? conversion;
}
