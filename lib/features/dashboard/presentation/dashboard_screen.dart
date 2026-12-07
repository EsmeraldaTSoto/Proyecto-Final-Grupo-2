import 'dart:math' as math;

import 'package:billify/core/network/api_exception.dart';
import 'package:billify/core/widgets/error_view.dart';
import 'package:billify/core/widgets/loading_view.dart';
import 'package:billify/features/dashboard/domain/dashboard_controller.dart';
import 'package:billify/features/dashboard/domain/dashboard_stats.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

enum _ChartMode { byDay, byMonth, byType }

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen> {
  _ChartMode _chartMode = _ChartMode.byDay;

  final NumberFormat _currencyFormat = NumberFormat.currency(
    locale: 'es_DO',
    symbol: 'RD\$',
    decimalDigits: 2,
  );

  final NumberFormat _compactCurrency = NumberFormat.compactCurrency(
    locale: 'es_DO',
    symbol: 'RD\$',
    decimalDigits: 1,
  );

  @override
  Widget build(BuildContext context) {
    final statsAsync = ref.watch(dashboardStatsProvider);
    final selectedFilter = ref.watch(dashboardFilterProvider);
    final theme = Theme.of(context);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Inicio · Resumen'),
        actions: [
          IconButton(
            tooltip: 'Actualizar estadísticas',
            onPressed: () => ref.invalidate(dashboardStatsProvider),
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(dashboardStatsProvider);
          try {
            await ref.read(dashboardStatsProvider.future);
          } catch (_) {
            // El estado de error lo renderiza statsAsync.when
          }
        },
        child: ListView(
          physics: const AlwaysScrollableScrollPhysics(),
          padding: const EdgeInsets.fromLTRB(16, 12, 16, 28),
          children: [
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: DashboardRangeFilter.values.map((filter) {
                  final isSelected = filter == selectedFilter;
                  return Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: ChoiceChip(
                      label: Text(filter.label),
                      selected: isSelected,
                      onSelected: (_) {
                        ref
                            .read(dashboardFilterProvider.notifier)
                            .selectFilter(filter);
                      },
                    ),
                  );
                }).toList(),
              ),
            ),
            const SizedBox(height: 16),
            statsAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.symmetric(vertical: 80),
                child: LoadingView(message: 'Cargando estadísticas…'),
              ),
              error: (error, _) => ErrorView(
                message: ApiException.from(error).message,
                onRetry: () => ref.invalidate(dashboardStatsProvider),
              ),
              data: (stats) => _buildDashboardContent(theme, stats),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDashboardContent(ThemeData theme, DashboardStats stats) {
    final summary = stats.summary;
    final scheme = theme.colorScheme;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _HeroTotalCard(
          totalFormatted: _currencyFormat.format(summary.totalAmount),
          itbisFormatted: _currencyFormat.format(summary.totalItbis),
          invoicesCount: summary.invoicesCount,
          fromDate: stats.fromDate,
          toDate: stats.toDate,
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _KpiTile(
                title: 'ITBIS Facturado',
                value: _currencyFormat.format(summary.totalItbis),
                icon: Icons.account_balance_outlined,
                color: scheme.secondary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _KpiTile(
                title: 'Facturas Emitidas',
                value: '${summary.invoicesCount}',
                subtitle:
                    'Prom: ${_compactCurrency.format(summary.averageAmount)}',
                icon: Icons.receipt_long_outlined,
                color: scheme.primary,
              ),
            ),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
              child: _KpiTile(
                title: 'Factura Mayor',
                value: _compactCurrency.format(summary.highestInvoice),
                icon: Icons.trending_up,
                color: scheme.tertiary,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _KpiTile(
                title: 'Clientes / Productos',
                value: '${summary.clientsCount} / ${summary.productsCount}',
                icon: Icons.people_outline,
                color: scheme.onSurfaceVariant,
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Card(
          elevation: 0,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: BorderSide(color: scheme.outlineVariant),
          ),
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  'Comportamiento de Facturación',
                  style: theme.textTheme.titleMedium?.copyWith(
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 12),
                SegmentedButton<_ChartMode>(
                  segments: const [
                    ButtonSegment(
                      value: _ChartMode.byDay,
                      label: Text('Por día'),
                      icon: Icon(Icons.bar_chart, size: 18),
                    ),
                    ButtonSegment(
                      value: _ChartMode.byMonth,
                      label: Text('Por mes'),
                      icon: Icon(Icons.calendar_month, size: 18),
                    ),
                    ButtonSegment(
                      value: _ChartMode.byType,
                      label: Text('Por tipo'),
                      icon: Icon(Icons.pie_chart_outline, size: 18),
                    ),
                  ],
                  selected: {_chartMode},
                  onSelectionChanged: (selection) {
                    setState(() => _chartMode = selection.first);
                  },
                ),
                const SizedBox(height: 20),
                SizedBox(height: 230, child: _buildSelectedChart(theme, stats)),
              ],
            ),
          ),
        ),
        const SizedBox(height: 16),
        _StatusSummaryCard(byStatus: stats.byStatus),
        if (stats.topClients.isNotEmpty) ...[
          const SizedBox(height: 16),
          _TopClientsCard(
            clients: stats.topClients,
            currencyFormat: _currencyFormat,
          ),
        ],
        if (stats.topProducts.isNotEmpty) ...[
          const SizedBox(height: 16),
          _TopProductsCard(
            products: stats.topProducts,
            currencyFormat: _currencyFormat,
          ),
        ],
      ],
    );
  }

  Widget _buildSelectedChart(ThemeData theme, DashboardStats stats) {
    final scheme = theme.colorScheme;
    switch (_chartMode) {
      case _ChartMode.byDay:
        final recentDays = stats.byDay.length > 31
            ? stats.byDay.sublist(stats.byDay.length - 31)
            : stats.byDay;
        return _PeriodBarChart(
          items: recentDays,
          barColor: scheme.primary,
          compactCurrency: _compactCurrency,
          emptyLabel: 'Sin movimientos diarios en este período',
          isMonthly: false,
        );
      case _ChartMode.byMonth:
        final recentMonths = stats.byMonth.length > 12
            ? stats.byMonth.sublist(stats.byMonth.length - 12)
            : stats.byMonth;
        return _PeriodBarChart(
          items: recentMonths,
          barColor: scheme.secondary,
          compactCurrency: _compactCurrency,
          emptyLabel: 'Sin movimientos mensuales registrados',
          isMonthly: true,
        );
      case _ChartMode.byType:
        return _TypePieChart(
          items: stats.byType,
          currencyFormat: _currencyFormat,
        );
    }
  }
}

class _HeroTotalCard extends StatelessWidget {
  const _HeroTotalCard({
    required this.totalFormatted,
    required this.itbisFormatted,
    required this.invoicesCount,
    this.fromDate,
    this.toDate,
  });

  final String totalFormatted;
  final String itbisFormatted;
  final int invoicesCount;
  final String? fromDate;
  final String? toDate;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final hasRange =
        fromDate != null &&
        fromDate!.isNotEmpty &&
        toDate != null &&
        toDate!.isNotEmpty;

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [scheme.primary, scheme.primary.withValues(alpha: 0.82)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Text(
                'Total Facturado',
                style: theme.textTheme.labelLarge?.copyWith(
                  color: scheme.onPrimary.withValues(alpha: 0.9),
                ),
              ),
              Icon(Icons.verified_outlined, color: scheme.onPrimary, size: 20),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            totalFormatted,
            style: theme.textTheme.headlineMedium?.copyWith(
              color: scheme.onPrimary,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            hasRange
                ? 'Período: $fromDate al $toDate · $invoicesCount comprobantes'
                : '$invoicesCount comprobantes · ITBIS: $itbisFormatted',
            style: theme.textTheme.bodySmall?.copyWith(
              color: scheme.onPrimary.withValues(alpha: 0.88),
            ),
          ),
        ],
      ),
    );
  }
}

class _KpiTile extends StatelessWidget {
  const _KpiTile({
    required this.title,
    required this.value,
    required this.icon,
    required this.color,
    this.subtitle,
  });

  final String title;
  final String value;
  final IconData icon;
  final Color color;
  final String? subtitle;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      elevation: 0,
      margin: EdgeInsets.zero,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 15,
                  backgroundColor: color.withValues(alpha: 0.14),
                  child: Icon(icon, size: 17, color: color),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    title,
                    style: theme.textTheme.labelMedium?.copyWith(
                      color: scheme.onSurfaceVariant,
                    ),
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              value,
              style: theme.textTheme.titleMedium?.copyWith(
                fontWeight: FontWeight.bold,
              ),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(
                subtitle!,
                style: theme.textTheme.bodySmall?.copyWith(
                  color: scheme.onSurfaceVariant,
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}

class _PeriodBarChart extends StatelessWidget {
  const _PeriodBarChart({
    required this.items,
    required this.barColor,
    required this.compactCurrency,
    required this.emptyLabel,
    required this.isMonthly,
  });

  final List<DashboardPeriodStat> items;
  final Color barColor;
  final NumberFormat compactCurrency;
  final String emptyLabel;
  final bool isMonthly;

  String _shortAxisLabel(double value) {
    if (value >= 1000000) {
      return 'RD\$ ${(value / 1000000).toStringAsFixed(1)}M';
    }
    if (value >= 1000) {
      return 'RD\$ ${(value / 1000).toStringAsFixed(0)}K';
    }
    return 'RD\$ ${value.toStringAsFixed(0)}';
  }

  @override
  Widget build(BuildContext context) {
    if (items.isEmpty) {
      return Center(child: Text(emptyLabel));
    }

    final scheme = Theme.of(context).colorScheme;
    final maxTotal = items.fold<double>(
      0,
      (prev, item) => math.max(prev, item.total),
    );
    final rawStep = maxTotal <= 0 ? 25.0 : (maxTotal / 4);
    final topY = rawStep * 4.4;
    final labelStep = math.max(1, (items.length / 7).ceil());

    return BarChart(
      BarChartData(
        maxY: topY,
        gridData: FlGridData(
          show: true,
          drawVerticalLine: false,
          horizontalInterval: rawStep,
        ),
        borderData: FlBorderData(show: false),
        barTouchData: BarTouchData(
          touchTooltipData: BarTouchTooltipData(
            getTooltipColor: (_) => scheme.inverseSurface,
            getTooltipItem: (group, groupIndex, rod, rodIndex) {
              final item = items[group.x.toInt()];
              return BarTooltipItem(
                '${item.period}\n${compactCurrency.format(item.total)} (${item.count})',
                TextStyle(
                  color: scheme.onInverseSurface,
                  fontWeight: FontWeight.w600,
                  fontSize: 12,
                ),
              );
            },
          ),
        ),
        titlesData: FlTitlesData(
          topTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          rightTitles: const AxisTitles(
            sideTitles: SideTitles(showTitles: false),
          ),
          leftTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 64,
              interval: rawStep,
              getTitlesWidget: (value, meta) {
                if (value == 0 || value > rawStep * 4.05) {
                  return const SizedBox.shrink();
                }
                return Padding(
                  padding: const EdgeInsets.only(right: 6),
                  child: Text(
                    _shortAxisLabel(value),
                    maxLines: 1,
                    softWrap: false,
                    textAlign: TextAlign.right,
                    style: const TextStyle(fontSize: 10),
                  ),
                );
              },
            ),
          ),
          bottomTitles: AxisTitles(
            sideTitles: SideTitles(
              showTitles: true,
              reservedSize: 28,
              getTitlesWidget: (value, meta) {
                final index = value.toInt();
                if (index < 0 ||
                    index >= items.length ||
                    index % labelStep != 0) {
                  return const SizedBox.shrink();
                }
                final raw = items[index].period;
                final label = isMonthly
                    ? (raw.length >= 7 ? raw.substring(5, 7) : raw)
                    : (raw.length >= 10 ? raw.substring(8, 10) : raw);
                return Padding(
                  padding: const EdgeInsets.only(top: 6),
                  child: Text(label, style: const TextStyle(fontSize: 11)),
                );
              },
            ),
          ),
        ),
        barGroups: List.generate(items.length, (index) {
          final width = items.length > 18
              ? 8.0
              : (items.length > 8 ? 14.0 : 20.0);
          return BarChartGroupData(
            x: index,
            barRods: [
              BarChartRodData(
                toY: items[index].total,
                color: barColor,
                width: width,
                borderRadius: const BorderRadius.vertical(
                  top: Radius.circular(6),
                ),
              ),
            ],
          );
        }),
      ),
    );
  }
}

class _TypePieChart extends StatelessWidget {
  const _TypePieChart({required this.items, required this.currencyFormat});

  final List<DashboardTypeStat> items;
  final NumberFormat currencyFormat;

  List<Color> _buildPalette(ColorScheme scheme) => [
    scheme.primary,
    scheme.secondary,
    scheme.tertiary,
    scheme.primaryContainer,
    scheme.secondaryContainer,
    scheme.tertiaryContainer,
    scheme.inversePrimary,
    scheme.outline,
  ];

  @override
  Widget build(BuildContext context) {
    final validItems = items
        .where((item) => item.total > 0 || item.count > 0)
        .toList();
    if (validItems.isEmpty) {
      return const Center(
        child: Text('Aún no hay comprobantes agrupados por tipo e-CF'),
      );
    }

    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    final palette = _buildPalette(scheme);
    final totalSum = validItems.fold<double>(0, (sum, e) => sum + e.total);

    return Row(
      children: [
        Expanded(
          flex: 5,
          child: PieChart(
            PieChartData(
              sectionsSpace: 3,
              centerSpaceRadius: 34,
              sections: List.generate(validItems.length, (index) {
                final item = validItems[index];
                final color = palette[index % palette.length];
                final metric = totalSum > 0
                    ? item.total
                    : item.count.toDouble();
                final base = totalSum > 0
                    ? totalSum
                    : validItems.fold<double>(0, (s, e) => s + e.count);
                final pct = base > 0 ? ((metric / base) * 100).round() : 0;
                final textColor =
                    ThemeData.estimateBrightnessForColor(color) ==
                        Brightness.dark
                    ? scheme.onPrimary
                    : scheme.onSurface;

                return PieChartSectionData(
                  value: metric,
                  color: color,
                  radius: 48,
                  title: '$pct%',
                  titleStyle: TextStyle(
                    color: textColor,
                    fontWeight: FontWeight.bold,
                    fontSize: 12,
                  ),
                );
              }),
            ),
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          flex: 6,
          child: SingleChildScrollView(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: List.generate(validItems.length, (index) {
                final item = validItems[index];
                final color = palette[index % palette.length];
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 5),
                  child: Row(
                    children: [
                      Container(
                        width: 12,
                        height: 12,
                        decoration: BoxDecoration(
                          color: color,
                          shape: BoxShape.circle,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${item.ecfType} · ${item.name}',
                              style: const TextStyle(
                                fontWeight: FontWeight.w600,
                                fontSize: 12,
                              ),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              '${item.count} fact. · ${currencyFormat.format(item.total)}',
                              style: theme.textTheme.bodySmall?.copyWith(
                                color: scheme.onSurfaceVariant,
                                fontSize: 11,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                );
              }),
            ),
          ),
        ),
      ],
    );
  }
}

class _StatusSummaryCard extends StatelessWidget {
  const _StatusSummaryCard({required this.byStatus});

  final DashboardStatusBreakdown byStatus;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: scheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Estado de Comprobantes DGII',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _StatusChip(
                  label: 'Aceptados',
                  count: byStatus.accepted,
                  backgroundColor: scheme.primaryContainer,
                  foregroundColor: scheme.onPrimaryContainer,
                ),
                _StatusChip(
                  label: 'Con obs.',
                  count: byStatus.acceptedWithObs,
                  backgroundColor: scheme.secondaryContainer,
                  foregroundColor: scheme.onSecondaryContainer,
                ),
                _StatusChip(
                  label: 'Enviados',
                  count: byStatus.sent,
                  backgroundColor: scheme.tertiaryContainer,
                  foregroundColor: scheme.onTertiaryContainer,
                ),
                _StatusChip(
                  label: 'Rechazados',
                  count: byStatus.rejected,
                  backgroundColor: scheme.errorContainer,
                  foregroundColor: scheme.onErrorContainer,
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _StatusChip extends StatelessWidget {
  const _StatusChip({
    required this.label,
    required this.count,
    required this.backgroundColor,
    required this.foregroundColor,
  });

  final String label;
  final int count;
  final Color backgroundColor;
  final Color foregroundColor;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
      decoration: BoxDecoration(
        color: backgroundColor,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: foregroundColor.withValues(alpha: 0.28)),
      ),
      child: Text(
        '$label: $count',
        style: TextStyle(
          color: foregroundColor,
          fontWeight: FontWeight.w600,
          fontSize: 12,
        ),
      ),
    );
  }
}

class _TopClientsCard extends StatelessWidget {
  const _TopClientsCard({required this.clients, required this.currencyFormat});

  final List<DashboardTopClient> clients;
  final NumberFormat currencyFormat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Top Clientes',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            ...clients.take(5).map((client) {
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  client.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  client.rnc.isEmpty
                      ? '${client.count} facturas'
                      : 'RNC: ${client.rnc} · ${client.count} fact.',
                ),
                trailing: Text(
                  currencyFormat.format(client.total),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

class _TopProductsCard extends StatelessWidget {
  const _TopProductsCard({
    required this.products,
    required this.currencyFormat,
  });

  final List<DashboardTopProduct> products;
  final NumberFormat currencyFormat;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Card(
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: BorderSide(color: theme.colorScheme.outlineVariant),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Top Productos',
              style: theme.textTheme.titleSmall?.copyWith(
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            ...products.take(5).map((product) {
              return ListTile(
                dense: true,
                contentPadding: EdgeInsets.zero,
                title: Text(
                  product.description,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
                subtitle: Text(
                  '${product.vecesLabel} · Cant: ${product.quantity.toStringAsFixed(0)}',
                ),
                trailing: Text(
                  currencyFormat.format(product.total),
                  style: const TextStyle(fontWeight: FontWeight.bold),
                ),
              );
            }),
          ],
        ),
      ),
    );
  }
}

extension on DashboardTopProduct {
  String get vecesLabel => times == 1 ? '1 factura' : '$times facturas';
}
