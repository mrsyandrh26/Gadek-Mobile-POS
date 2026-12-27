import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../main.dart';
import '../theme/gadek_theme.dart';
import '../utils/text_formatters.dart';

class CustomerOrdersScreen extends StatefulWidget {
  const CustomerOrdersScreen({super.key});

  @override
  State<CustomerOrdersScreen> createState() => _CustomerOrdersScreenState();
}

class _CustomerOrdersScreenState extends State<CustomerOrdersScreen> {
  bool _loading = true;
  List<Map<String, dynamic>> _orders = [];
  final _currency = NumberFormat('#,##0.00', 'en_MY');

  @override
  void initState() {
    super.initState();
    _loadOrders();
  }

  Future<void> _loadOrders() async {
    setState(() => _loading = true);
    try {
      final res = await supabase
          .from('sales')
          .select()
          .order('id', ascending: false);

      if (mounted) {
        setState(() {
          _orders = List<Map<String, dynamic>>.from(res);
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        ScaffoldMessenger.of(
          context,
        ).showSnackBar(SnackBar(content: Text('Failed to load receipts: $e')));
      }
    }
  }

  String _formatDate(Map<String, dynamic> order) {
    final raw = order['created_at'] ?? order['sale_date'] ?? order['date'];
    if (raw == null) return '-';
    final parsed = DateTime.tryParse(raw.toString());
    if (parsed == null) return raw.toString();
    return DateFormat('yyyy-MM-dd HH:mm:ss').format(parsed.toLocal());
  }

  String _formatListDate(Map<String, dynamic> order) {
    final raw = order['created_at'] ?? order['sale_date'] ?? order['date'];
    if (raw == null) return '';
    final parsed = DateTime.tryParse(raw.toString());
    if (parsed == null) return raw.toString();
    return DateFormat('dd MMM yyyy, hh:mm a').format(parsed.toLocal());
  }

  Future<void> _showReceiptModal(Map<String, dynamic> order) async {
    final saleId = (order['id'] as num?)?.toInt() ?? 0;
    final invoiceNo = 'GN-${saleId.toString().padLeft(6, '0')}';
    final customerName = capitalizeFirstWord(
      (order['customer_name'] ?? 'Walk-in Customer').toString(),
    );
    final total =
        (order['total_amount'] as num?)?.toDouble() ??
        (order['grand_total'] as num?)?.toDouble() ??
        0;
    final amountPaid = (order['amount_paid'] as num?)?.toDouble() ?? total;
    final discount =
        (order['discount_percent'] as num?)?.toDouble() ??
        (order['discount'] as num?)?.toDouble() ??
        0;
    final method = (order['payment_method'] ?? 'Cash').toString().toUpperCase();
    final refCode = (order['payment_ref'] ?? order['ref_code'] ?? '')
        .toString();
    final token = (order['payment_token'] ?? '').toString();
    final dateStr = _formatDate(order);

    // Fetch line items for this sale
    List<Map<String, dynamic>> items = [];
    try {
      final res = await supabase
          .from('sale_items')
          .select('*, products(name)')
          .eq('sale_id', saleId);
      items = List<Map<String, dynamic>>.from(res);
    } catch (_) {
      // Fallback if sale_items relationship isn't mapped
      try {
        final res = await supabase
            .from('sale_items')
            .select()
            .eq('sale_id', saleId);
        items = List<Map<String, dynamic>>.from(res);
      } catch (_) {}
    }

    if (!mounted) return;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) {
        return Container(
          margin: const EdgeInsets.all(12),
          padding: const EdgeInsets.all(20),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(24),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                // Logo & Branch Header
                Image.asset(
                  'assets/images/logo.png',
                  height: 54,
                  fit: BoxFit.contain,
                  errorBuilder: (_, __, ___) => const Text(
                    'Gadek Nursery',
                    style: TextStyle(
                      fontSize: 22,
                      fontWeight: FontWeight.w900,
                      color: GadekTheme.forestDark,
                    ),
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  'Cheras Branch Counter System Terminal',
                  style: TextStyle(fontSize: 11.5, color: Colors.grey.shade600),
                ),
                const Divider(height: 24),

                // Receipt Metadata
                _receiptRow('INVOICE', invoiceNo),
                _receiptRow('DATE', dateStr),
                _receiptRow('CUSTOMER', customerName.toUpperCase()),
                _receiptRow('METHOD', method),
                if (refCode.isNotEmpty) _receiptRow('REF / TRACE', refCode),

                // Verified Token Badge
                if (token.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 6,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.green.shade300),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.verified,
                          size: 16,
                          color: Colors.green.shade700,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            'Token Verified: $token',
                            style: TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.bold,
                              color: Colors.green.shade900,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
                const Divider(height: 24),

                // Purchased Items
                if (items.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 8),
                    child: Text(
                      'Order items recorded under $invoiceNo',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade600,
                        fontStyle: FontStyle.italic,
                      ),
                    ),
                  )
                else
                  ...items.map((item) {
                    final qty =
                        (item['quantity'] as num?)?.toInt() ??
                        (item['qty'] as num?)?.toInt() ??
                        1;
                    final unitPrice =
                        (item['price'] as num?)?.toDouble() ??
                        (item['unit_price'] as num?)?.toDouble() ??
                        0;
                    final subtotal =
                        (item['subtotal'] as num?)?.toDouble() ??
                        (qty * unitPrice);
                    final productName = capitalizeFirstWord(
                      (item['product_name'] ??
                              item['products']?['name'] ??
                              'Item')
                          .toString(),
                    );
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(
                              '${qty}x $productName',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                              ),
                            ),
                          ),
                          Text(
                            'RM ${_currency.format(subtotal)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              fontSize: 13,
                            ),
                          ),
                        ],
                      ),
                    );
                  }),

                const Divider(height: 24),

                // Totals
                if (discount > 0)
                  _receiptRow(
                    'DISCOUNT',
                    '-${discount.toStringAsFixed(0)}%',
                    valueColor: Colors.red.shade700,
                  ),
                _receiptRow(
                  'GRAND TOTAL',
                  'RM ${_currency.format(total)}',
                  isBold: true,
                  valueColor: GadekTheme.forestDark,
                ),
                _receiptRow(
                  'AMOUNT PAID',
                  'RM ${_currency.format(amountPaid)}',
                ),
                const SizedBox(height: 16),
                Text(
                  'Thank you for shopping with Gadek Nursery!\nPlease retain invoice receipt for returns.',
                  textAlign: TextAlign.center,
                  style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                ),
                const SizedBox(height: 18),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: () => Navigator.pop(ctx),
                    icon: const Icon(Icons.check),
                    label: const Text('CLOSE RECEIPT'),
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _receiptRow(
    String label,
    String value, {
    bool isBold = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 3),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isBold ? FontWeight.w900 : FontWeight.w600,
              color: isBold ? GadekTheme.forestDark : Colors.grey.shade600,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isBold ? 15 : 12.5,
              fontWeight: isBold ? FontWeight.w900 : FontWeight.w700,
              color: valueColor ?? GadekTheme.forestDark,
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: RefreshIndicator(
        onRefresh: _loadOrders,
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _orders.isEmpty
            ? ListView(
                children: const [
                  SizedBox(height: 80),
                  Center(
                    child: Text(
                      'No receipts recorded yet.\nComplete a sale on the POS tab to see it here!',
                      textAlign: TextAlign.center,
                      style: TextStyle(color: Colors.grey),
                    ),
                  ),
                ],
              )
            : ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: _orders.length,
                itemBuilder: (ctx, i) {
                  final order = _orders[i];
                  final id = (order['id'] as num?)?.toInt() ?? 0;
                  final invoiceNo = 'GN-${id.toString().padLeft(6, '0')}';
                  final customerName = capitalizeFirstWord(
                    (order['customer_name'] ?? 'Walk-in Customer').toString(),
                  );
                  final total =
                      (order['total_amount'] as num?)?.toDouble() ??
                      (order['grand_total'] as num?)?.toDouble() ??
                      0;
                  final method = (order['payment_method'] ?? 'Cash').toString();
                  final token = (order['payment_token'] ?? '').toString();
                  final dateStr = _formatListDate(order);

                  return Card(
                    margin: const EdgeInsets.only(bottom: 10),
                    child: ListTile(
                      onTap: () => _showReceiptModal(order),
                      leading: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.green.shade50,
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(
                          Icons.receipt_long,
                          color: GadekTheme.mossGreen,
                        ),
                      ),
                      title: Text(
                        '$invoiceNo • $customerName',
                        style: const TextStyle(
                          fontWeight: FontWeight.w900,
                          fontSize: 14,
                          color: GadekTheme.forestDark,
                        ),
                      ),
                      subtitle: Text(
                        '${dateStr.isNotEmpty ? '$dateStr\n' : ''}$method${token.isNotEmpty ? ' • Token Verified' : ''}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      isThreeLine: dateStr.isNotEmpty,
                      trailing: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(
                            'RM ${_currency.format(total)}',
                            style: const TextStyle(
                              fontWeight: FontWeight.w900,
                              fontSize: 14,
                              color: GadekTheme.mossGreen,
                            ),
                          ),
                          const SizedBox(height: 2),
                          Text(
                            'Tap to view',
                            style: TextStyle(
                              fontSize: 10,
                              color: Colors.grey.shade500,
                            ),
                          ),
                        ],
                      ),
                    ),
                  );
                },
              ),
      ),
    );
  }
}
