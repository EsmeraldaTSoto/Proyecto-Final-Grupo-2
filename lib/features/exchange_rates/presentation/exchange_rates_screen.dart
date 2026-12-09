import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/utils/formatters.dart';
import 'package:billify/core/widgets/error_view.dart';
import 'package:billify/core/widgets/loading_view.dart';
import 'package:billify/features/exchange_rates/data/exchange_rates_repository.dart';
import 'package:billify/features/exchange_rates/domain/exchange_rates.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Tasas de cambio referenciales contra el peso y convertidor (GET /tasas).
class ExchangeRatesScreen extends ConsumerStatefulWidget {
  const ExchangeRatesScreen({super.key});

  @override
  ConsumerState<ExchangeRatesScreen> createState() =>
      _ExchangeRatesScreenState();
}

class _ExchangeRatesScreenState extends ConsumerState<ExchangeRatesScreen> {
  final _amountController = TextEditingController(text: '100');
  ExchangeRates? _rates;
  Conversion? _conversion;
  String? _error;
  String? _convertError;
  bool _converting = false;
  String _from = 'USD';
  String _to = 'DOP';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _amountController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _error = null);
    try {
      final rates = await ref.read(exchangeRatesRepositoryProvider).fetch();
      if (!mounted) return;
      setState(() => _rates = rates);
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = ApiException.from(error).message);
    }
  }

  Future<void> _convert() async {
    final amount = double.tryParse(
      _amountController.text.trim().replaceAll(',', '.'),
    );
    if (amount == null || amount <= 0) {
      setState(() => _convertError = 'Escribe un monto mayor que 0.');
      return;
    }
    setState(() {
      _converting = true;
      _convertError = null;
    });
    try {
      final result = await ref
          .read(exchangeRatesRepositoryProvider)
          .fetch(amount: amount, from: _from, to: _to);
      if (!mounted) return;
      setState(() {
        _conversion = result.conversion;
        _converting = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _convertError = ApiException.from(error).message;
        _converting = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final rates = _rates;
    return Scaffold(
      appBar: AppBar(title: const Text('Tasas de cambio')),
      body: _error != null
          ? ErrorView(message: _error!, onRetry: _load)
          : rates == null
          ? const LoadingView(message: 'Cargando tasas…')
          : RefreshIndicator(
              onRefresh: _load,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  _buildConverter(context, rates),
                  const SizedBox(height: 16),
                  Text(
                    'Pesos dominicanos por unidad',
                    style: Theme.of(context).textTheme.titleSmall,
                  ),
                  for (final rate in rates.rates)
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      title: Text(rate.currency),
                      subtitle: rate.name.isEmpty ? null : Text(rate.name),
                      trailing: Text(formatMoney(rate.dopPerUnit)),
                    ),
                  const SizedBox(height: 8),
                  Text(
                    'Tasas referenciales${rates.source.isEmpty ? '' : ' (${rates.source})'}; '
                    'no es la tasa oficial del Banco Central.',
                    style: Theme.of(context).textTheme.bodySmall,
                  ),
                ],
              ),
            ),
    );
  }

  Widget _buildConverter(BuildContext context, ExchangeRates rates) {
    final currencies = {
      'DOP',
      for (final rate in rates.rates) rate.currency,
    }.toList();
    final conversion = _conversion;

    DropdownButtonFormField<String> picker(
      String label,
      String value,
      ValueChanged<String> onChanged,
    ) => DropdownButtonFormField<String>(
      // La clave cambia al intercambiar monedas para que tome el nuevo valor.
      key: ValueKey('$label-$value'),
      initialValue: currencies.contains(value) ? value : currencies.first,
      decoration: InputDecoration(
        labelText: label,
        border: const OutlineInputBorder(),
      ),
      items: [
        for (final code in currencies)
          DropdownMenuItem(value: code, child: Text(code)),
      ],
      onChanged: (code) {
        if (code != null) setState(() => onChanged(code));
      },
    );

    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            TextField(
              controller: _amountController,
              keyboardType: const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: InputDecoration(
                labelText: 'Monto',
                border: const OutlineInputBorder(),
                errorText: _convertError,
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(child: picker('De', _from, (code) => _from = code)),
                IconButton(
                  tooltip: 'Intercambiar',
                  icon: const Icon(Icons.swap_horiz),
                  onPressed: () => setState(() {
                    final from = _from;
                    _from = _to;
                    _to = from;
                  }),
                ),
                Expanded(child: picker('A', _to, (code) => _to = code)),
              ],
            ),
            const SizedBox(height: 12),
            FilledButton.icon(
              onPressed: _converting ? null : _convert,
              icon: const Icon(Icons.currency_exchange),
              label: Text(_converting ? 'Convirtiendo…' : 'Convertir'),
            ),
            if (conversion != null) ...[
              const SizedBox(height: 12),
              Text(
                '${conversion.amount.toStringAsFixed(2)} ${conversion.from} = '
                '${conversion.result.toStringAsFixed(2)} ${conversion.to}',
                textAlign: TextAlign.center,
                style: Theme.of(context).textTheme.titleMedium,
              ),
            ],
          ],
        ),
      ),
    );
  }
}
