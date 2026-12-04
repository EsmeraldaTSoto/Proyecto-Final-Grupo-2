import 'package:billify/features/products/domain/product.dart';
import 'package:intl/intl.dart';

final NumberFormat _money = NumberFormat('#,##0.00', 'en_US');

/// Monto en pesos dominicanos, por ejemplo RD$ 1,500.50.
String formatPrice(double value) => 'RD\$ ${_money.format(value)}';

String productTypeLabel(ProductType type) =>
    type == ProductType.service ? 'Servicio' : 'Producto';
