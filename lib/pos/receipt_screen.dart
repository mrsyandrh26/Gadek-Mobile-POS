import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../theme/gadek_theme.dart';

class ReceiptScreen extends StatelessWidget {
  final Map<String, dynamic> receipt;

  const ReceiptScreen({super.key, required this.receipt});

  @override
  Widget build(BuildContext context) {
    final currency = NumberFormat('#,##0.00', 'en_MY');
    final items = List<Map<String, dynamic>>.from(receipt['items'] ?? []);
    final discount = (receipt['discount'] as num?)?.toDouble() ?? 0;
    final method = receipt['method']?.toString() ?? 'Cash';
    final ref = receipt['ref']?.toString() ?? '';
    final paymentToken = receipt['payment_token']?.toString() ?? '';

    return Scaffold(
      appBar: AppBar(title: const Text('Digital Receipt')),
      body: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(20),
          child: Card(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 12,
                      vertical: 8,
                    ),
                    decoration: BoxDecoration(
                      color: Colors.green.shade50,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: Colors.green.shade200),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.check_circle,
                          color: Colors.green.shade700,
                          size: 18,
                        ),
                        const SizedBox(width: 8),
                        Text(
                          'Receipt saved to Supabase',
                          style: TextStyle(
                            color: Colors.green.shade900,
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 16),
                  Image.asset(
                    'assets/images/logo.png',
                    height: 48,
                    fit: BoxFit.contain,
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    'Cheras Branch Counter System Terminal',
                    style: TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                  const Divider(height: 24),
                  _row('INVOICE', receipt['invoice_no'].toString()),
                  _row('DATE', receipt['date'].toString()),
                  _row(
                    'CUSTOMER',
                    receipt['customer'].toString().toUpperCase(),
                  ),
                  _row('METHOD', method.toUpperCase()),
                  if (ref.isNotEmpty) _row('REF / TRACE', ref),
                  if (paymentToken.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 6,
                      ),
                      decoration: BoxDecoration(
                        color: Colors.green.shade50,
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(color: Colors.green.shade200),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            Icons.verified,
                            size: 14,
                            color: Colors.green.shade700,
                          ),
                          const SizedBox(width: 6),
                          Flexible(
                            child: Text(
                              'Token Verified: $paymentToken',
                              style: TextStyle(
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                                color: Colors.green.shade900,
                              ),
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                  const Divider(height: 24),
                  ...items.map(
                    (it) => Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              '${it['qty']}x ${it['name']}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ),
                          Text(
                            'RM ${currency.format(it['subtotal'])}',
                            style: const TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  const Divider(height: 24),
                  if (discount > 0)
                    _row(
                      'DISCOUNT',
                      '-${discount.toStringAsFixed(0)}%',
                      valueColor: Colors.red,
                    ),
                  _row(
                    'GRAND TOTAL',
                    'RM ${currency.format(receipt['total'])}',
                    isBold: true,
                  ),
                  _row('AMOUNT PAID', 'RM ${currency.format(receipt['paid'])}'),
                  if (method == 'Cash')
                    _row(
                      'NET CHANGE',
                      'RM ${currency.format(receipt['change'])}',
                      isBold: true,
                      valueColor: GadekTheme.mossGreen,
                    ),
                  const SizedBox(height: 20),
                  const Text(
                    'Thank you for shopping with Gadek Nursery!\nPlease retain invoice receipt for returns.',
                    textAlign: TextAlign.center,
                    style: TextStyle(fontSize: 11, color: Colors.grey),
                  ),
                  const SizedBox(height: 20),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.done),
                      label: const Text('BACK TO POS'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _row(
    String label,
    String value, {
    bool isBold = false,
    Color? valueColor,
  }) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 2),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(
            label,
            style: TextStyle(
              fontSize: 12,
              fontWeight: isBold ? FontWeight.w900 : FontWeight.w600,
              color: Colors.grey.shade700,
            ),
          ),
          Text(
            value,
            style: TextStyle(
              fontSize: isBold ? 14 : 12,
              fontWeight: isBold ? FontWeight.w900 : FontWeight.bold,
              color: valueColor ?? GadekTheme.forestDark,
            ),
          ),
        ],
      ),
    );
  }
}
