import 'package:billify/core/utils/formatters.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  test('formatMoney usa RD\$, coma de miles y dos decimales', () {
    expect(formatMoney(1500.5), 'RD\$ 1,500.50');
    expect(formatMoney(0), 'RD\$ 0.00');
    expect(formatMoney(1234567.891), 'RD\$ 1,234,567.89');
    expect(formatMoney(18), 'RD\$ 18.00');
  });
}
