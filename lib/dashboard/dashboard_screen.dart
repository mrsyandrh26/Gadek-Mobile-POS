import 'package:fl_chart/fl_chart.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../main.dart';
import '../../theme/gadek_theme.dart';

class DashboardScreen extends StatefulWidget {
  const DashboardScreen({super.key});

  @override
  State<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends State<DashboardScreen> {
  bool _isLoading = true;
  String? _errorMessage;

  int _totalProducts = 0;
  int _totalCustomers = 0;
  double _grossRevenue = 0.0;
  double _totalExpenses = 0.0;
  List<Map<String, dynamic>> _lowStockAlerts = [];
  List<Map<String, dynamic>> _topItems = [];
  final List<FlSpot> _weeklySpots = const [
    FlSpot(0, 3100),
    FlSpot(1, 4200),
    FlSpot(2, 3800),
    FlSpot(3, 4850),
  ];

  final _currency = NumberFormat('#,##0.00', 'en_MY');

  @override
  void initState() {
    super.initState();
    _loadDashboard();
  }

  Future<void> _loadDashboard() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      // 1. Standalone products for count + low stock alerts
      final productsRes = await supabase
          .from('products')
          .select('id, name, quantity, alert_level, is_set')
          .eq('is_set', false);

      final products = List<Map<String, dynamic>>.from(productsRes);
      final alerts = products.where((item) {
        final qty = (item['quantity'] as num?)?.toInt() ?? 0;
        final alertLevel = (item['alert_level'] as num?)?.toInt() ?? 10;
        return qty <= alertLevel;
      }).toList();

      // 2. Sales records for revenue + unique customers
      final salesRes = await supabase
          .from('sales')
          .select('customer_name, total_amount, sale_date');
      final sales = List<Map<String, dynamic>>.from(salesRes);

      final uniqueCustomers = sales
          .map(
            (s) => (s['customer_name'] ?? '').toString().trim().toLowerCase(),
          )
          .where((name) => name.isNotEmpty)
          .toSet();

      double revenueSum = 0;
      for (final s in sales) {
        revenueSum += (s['total_amount'] as num?)?.toDouble() ?? 0.0;
      }

      // 3. Expenses total for Profit / Loss calculation
      final expensesRes = await supabase.from('expenses').select('amount');
      final expensesList = List<Map<String, dynamic>>.from(expensesRes);
      double expensesSum = 0;
      for (final e in expensesList) {
        expensesSum += (e['amount'] as num?)?.toDouble() ?? 0.0;
      }

      // 4. Top 5 selling products from sale_items + products
      final saleItemsRes = await supabase
          .from('sale_items')
          .select('quantity, price, products(name)');
      final saleItems = List<Map<String, dynamic>>.from(saleItemsRes);

      final Map<String, Map<String, dynamic>> grouped = {};
      for (final row in saleItems) {
        final prod = row['products'] as Map<String, dynamic>?;
        final name = (prod?['name'] ?? 'Unknown Item').toString();
        final qty = (row['quantity'] as num?)?.toInt() ?? 0;
        final price = (row['price'] as num?)?.toDouble() ?? 0.0;

        grouped.putIfAbsent(
          name,
          () => {'name': name, 'total_units': 0, 'gross_revenue': 0.0},
        );
        grouped[name]!['total_units'] =
            (grouped[name]!['total_units'] as int) + qty;
        grouped[name]!['gross_revenue'] =
            (grouped[name]!['gross_revenue'] as double) + (qty * price);
      }

      final topList = grouped.values.toList()
        ..sort(
          (a, b) =>
              (b['total_units'] as int).compareTo(a['total_units'] as int),
        );

      if (!mounted) return;
      setState(() {
        _totalProducts = products.length;
        _lowStockAlerts = alerts;
        _totalCustomers = uniqueCustomers.length;
        _grossRevenue = revenueSum;
        _totalExpenses = expensesSum;
        _topItems = topList.take(5).toList();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Failed to load dashboard: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_errorMessage != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline, color: Colors.red, size: 40),
              const SizedBox(height: 12),
              Text(_errorMessage!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: _loadDashboard,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }

    return RefreshIndicator(
      onRefresh: _loadDashboard,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // 1. Profit / Loss Financial Summary Card
          _buildProfitLossCard(),
          const SizedBox(height: 16),

          // 2. Inventory Alert Banner
          _buildAlertBanner(),
          const SizedBox(height: 16),

          // 3. KPI Cards
          Row(
            children: [
              Expanded(
                child: _KpiCard(
                  label: 'Total Products',
                  value: '$_totalProducts',
                  icon: Icons.eco,
                  valueColor: GadekTheme.forestDark,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _KpiCard(
                  label: 'Customers',
                  value: '$_totalCustomers',
                  icon: Icons.people_outline,
                  valueColor: GadekTheme.forestDark,
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          _KpiCard(
            label: 'Gross Sales Revenue',
            value: 'RM ${_currency.format(_grossRevenue)}',
            icon: Icons.payments_outlined,
            valueColor: GadekTheme.mossGreen,
          ),
          const SizedBox(height: 20),

          // 4. Highest Selling Lists
          _buildTopSellingCard(),
          const SizedBox(height: 16),

          // 5. Sales Trends Graph
          _buildSalesChartCard(),
          const SizedBox(height: 24),
        ],
      ),
    );
  }

  Widget _buildProfitLossCard() {
    final netProfit = _grossRevenue - _totalExpenses;
    final isProfit = netProfit >= 0;

    return Card(
      color: GadekTheme.forestDark,
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'PROFIT & LOSS SUMMARY',
              style: TextStyle(
                color: Colors.white70,
                fontSize: 12,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.8,
              ),
            ),
            const SizedBox(height: 6),
            Text(
              '${isProfit ? '' : '-'}RM ${_currency.format(netProfit.abs())}',
              style: TextStyle(
                color: isProfit ? GadekTheme.limeAccent : Colors.redAccent,
                fontSize: 28,
                fontWeight: FontWeight.bold,
              ),
            ),
            Text(
              isProfit ? 'Net Profit' : 'Net Loss',
              style: const TextStyle(color: Colors.white70, fontSize: 12),
            ),
            const Divider(color: Colors.white24, height: 24),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Revenue',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    Text(
                      'RM ${_currency.format(_grossRevenue)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Expenses',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    Text(
                      'RM ${_currency.format(_totalExpenses)}',
                      style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Low Stock',
                      style: TextStyle(color: Colors.white70, fontSize: 12),
                    ),
                    Text(
                      '${_lowStockAlerts.length} items',
                      style: TextStyle(
                        color: _lowStockAlerts.isNotEmpty
                            ? Colors.orangeAccent
                            : GadekTheme.limeAccent,
                        fontWeight: FontWeight.bold,
                        fontSize: 15,
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAlertBanner() {
    if (_lowStockAlerts.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.green.shade50,
          borderRadius: BorderRadius.circular(14),
          border: const Border(left: BorderSide(color: Colors.green, width: 4)),
        ),
        child: Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green.shade700, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(
                'All standalone product lines possess healthy stock levels.',
                style: TextStyle(
                  color: Colors.green.shade900,
                  fontSize: 12,
                  fontWeight: FontWeight.w600,
                ),
              ),
            ),
          ],
        ),
      );
    }

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.red.shade50,
        borderRadius: BorderRadius.circular(14),
        border: const Border(left: BorderSide(color: Colors.red, width: 4)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(
                Icons.warning_amber_rounded,
                color: Colors.red.shade700,
                size: 20,
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Text(
                  'Inventory Alerts (${_lowStockAlerts.length} low stock)',
                  style: TextStyle(
                    color: Colors.red.shade900,
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _lowStockAlerts.map((item) {
              return Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 10,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(
                  '${item['name']}: ${item['quantity']} left (min ${item['alert_level']})',
                  style: TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w600,
                    color: Colors.red.shade800,
                  ),
                ),
              );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildTopSellingCard() {
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                const Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Highest Selling Lists',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                        color: GadekTheme.forestDark,
                      ),
                    ),
                    Text(
                      'Top 5 fast-moving products by units sold',
                      style: TextStyle(fontSize: 11, color: Colors.grey),
                    ),
                  ],
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: GadekTheme.limeAccent.withValues(alpha: 0.4),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: const Text(
                    'LIVE',
                    style: TextStyle(
                      fontSize: 10,
                      fontWeight: FontWeight.w900,
                      color: GadekTheme.mossGreen,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (_topItems.isEmpty)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 16),
                child: Center(
                  child: Text(
                    'No sales data recorded yet.',
                    style: TextStyle(color: Colors.grey, fontSize: 12),
                  ),
                ),
              )
            else
              ...List.generate(_topItems.length, (i) {
                final item = _topItems[i];
                return Container(
                  margin: const EdgeInsets.only(bottom: 8),
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.grey.shade50,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey.shade200),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        radius: 14,
                        backgroundColor: GadekTheme.forestDark,
                        child: Text(
                          '#${i + 1}',
                          style: const TextStyle(
                            color: GadekTheme.limeAccent,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item['name'].toString().toUpperCase(),
                              style: const TextStyle(
                                fontWeight: FontWeight.bold,
                                fontSize: 13,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                            Text(
                              'Volume: ${item['total_units']} units',
                              style: TextStyle(
                                fontSize: 11,
                                color: Colors.grey.shade600,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 6,
                        ),
                        decoration: BoxDecoration(
                          color: GadekTheme.forestDark,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          'RM ${_currency.format(item['gross_revenue'])}',
                          style: const TextStyle(
                            color: GadekTheme.limeAccent,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }

  Widget _buildSalesChartCard() {
    const labels = ['Week 1', 'Week 2', 'Week 3', 'Week 4'];
    return Card(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text(
              'Sales Trends Graph',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: GadekTheme.forestDark,
              ),
            ),
            const SizedBox(height: 16),
            SizedBox(
              height: 200,
              child: LineChart(
                LineChartData(
                  gridData: const FlGridData(show: true),
                  borderData: FlBorderData(show: false),
                  titlesData: FlTitlesData(
                    topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false),
                    ),
                    bottomTitles: AxisTitles(
                      sideTitles: SideTitles(
                        showTitles: true,
                        interval: 1,
                        getTitlesWidget: (val, _) {
                          final idx = val.toInt();
                          if (idx < 0 || idx >= labels.length) {
                            return const SizedBox.shrink();
                          }
                          return Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              labels[idx],
                              style: const TextStyle(fontSize: 10),
                            ),
                          );
                        },
                      ),
                    ),
                  ),
                  lineBarsData: [
                    LineChartBarData(
                      spots: _weeklySpots,
                      isCurved: true,
                      color: GadekTheme.mossGreen,
                      barWidth: 3,
                      belowBarData: BarAreaData(
                        show: true,
                        color: GadekTheme.mossGreen.withValues(alpha: 0.12),
                      ),
                      dotData: const FlDotData(show: true),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _KpiCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color valueColor;

  const _KpiCard({
    required this.label,
    required this.value,
    required this.icon,
    required this.valueColor,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: LinearGradient(
          colors: [Colors.white, GadekTheme.limeAccent.withValues(alpha: 0.35)],
          begin: Alignment.bottomLeft,
          end: Alignment.topRight,
        ),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.grey.shade300),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: GadekTheme.mossGreen),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label.toUpperCase(),
                  style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.bold,
                    color: GadekTheme.mossGreen,
                    letterSpacing: 0.5,
                  ),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w900,
              color: valueColor,
            ),
          ),
        ],
      ),
    );
  }
}
