import 'package:intl/intl.dart';

final NumberFormat _money = NumberFormat('#,##0.00', 'en_US');

/// Monto en pesos dominicanos, por ejemplo `RD$ 1,500.50`.
/// Coma para miles y punto para decimales, como en las facturas de la DGII.
String formatMoney(num value) => 'RD\$ ${_money.format(value)}';
