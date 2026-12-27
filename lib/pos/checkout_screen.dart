import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../main.dart';
import '../models/cart_item.dart';
import '../services/cart_cache_service.dart';
import '../theme/gadek_theme.dart';
import '../utils/text_formatters.dart';
import 'receipt_screen.dart';

class CheckoutScreen extends StatefulWidget {
  final List<CartItem> cart;

  const CheckoutScreen({super.key, required this.cart});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  final _customerCtrl = TextEditingController();
  final _cashCtrl = TextEditingController();
  final _refCtrl = TextEditingController();
  final _currency = NumberFormat('#,##0.00', 'en_MY');

  int _discountPercent = 0;
  String _paymentMethod = 'Cash';
  bool _isSubmitting = false;

  final List<int> _discounts = const [0, 5, 10, 15, 20, 30, 50];
  final List<String> _methods = const [
    'Cash',
    'QR DuitNow',
    'Card Visa/Master',
    'Bank Transfer',
  ];

  double get _subtotal =>
      widget.cart.fold(0, (sum, item) => sum + item.subtotal);

  double get _grandTotal => _subtotal - (_subtotal * (_discountPercent / 100));

  double get _changeDue {
    if (_paymentMethod != 'Cash') return 0;
    final paid = double.tryParse(_cashCtrl.text) ?? 0;
    return paid >= _grandTotal ? paid - _grandTotal : 0;
  }

  @override
  void dispose() {
    _customerCtrl.dispose();
    _cashCtrl.dispose();
    _refCtrl.dispose();
    super.dispose();
  }

  /// Simulates a sandbox payment processor (Stripe / DuitNow test mode)
  /// capturing and validating a mock payment token during checkout.
  Future<String?> _captureAndValidateMockToken(
    String method,
    double amount,
  ) async {
    if (method == 'Cash') return null;

    final timestamp = DateTime.now().millisecondsSinceEpoch;
    final tokenCtrl = TextEditingController(
      text: _refCtrl.text.trim().startsWith('tok_')
          ? _refCtrl.text.trim()
          : 'tok_gadek_$timestamp',
    );

    return showDialog<String?>(
      context: context,
      barrierDismissible: false,
      builder: (ctx) => AlertDialog(
        title: Text('$method Sandbox Payment'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Amount to authorize: RM ${_currency.format(amount)}',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 12),
            const Text(
              'Sandbox Payment Token (Stripe/PayPal Test Mode):',
              style: TextStyle(fontSize: 12, color: Colors.grey),
            ),
            const SizedBox(height: 6),
            TextField(
              controller: tokenCtrl,
              decoration: const InputDecoration(
                border: OutlineInputBorder(),
                prefixIcon: Icon(Icons.verified_user_outlined),
                hintText: 'tok_gadek_...',
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, null),
            child: const Text('Cancel'),
          ),
          ElevatedButton.icon(
            icon: const Icon(Icons.check_circle_outline),
            label: const Text('Validate & Pay'),
            onPressed: () {
              final token = tokenCtrl.text.trim();
              if (!token.startsWith('tok_') || token.length < 10) {
                ScaffoldMessenger.of(ctx).showSnackBar(
                  const SnackBar(
                    backgroundColor: Colors.red,
                    content: Text(
                      'Invalid token. Must start with "tok_" and be at least 10 characters.',
                    ),
                  ),
                );
                return;
              }
              Navigator.pop(ctx, token);
            },
          ),
        ],
      ),
    );
  }

  Future<void> _completeSale() async {
    if (widget.cart.isEmpty) return;

    final cashPaid = double.tryParse(_cashCtrl.text) ?? 0;
    if (_paymentMethod == 'Cash' && cashPaid < _grandTotal) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,
          content: Text('Insufficient cash received.'),
        ),
      );
      return;
    }

    // Capture and validate mock payment token for non-cash methods
    final String? paymentToken = await _captureAndValidateMockToken(
      _paymentMethod,
      _grandTotal,
    );
    if (_paymentMethod != 'Cash' && paymentToken == null) {
      return;
    }

    setState(() => _isSubmitting = true);

    try {
      final customerName = _customerCtrl.text.trim().isEmpty
          ? 'Walk-in customer'
          : capitalizeFirstWord(_customerCtrl.text);
      final amountPaid = _paymentMethod == 'Cash' ? cashPaid : _grandTotal;
      final changeAmount = _paymentMethod == 'Cash'
          ? (amountPaid - _grandTotal)
          : 0.0;
      final ref = _refCtrl.text.trim().isNotEmpty
          ? _refCtrl.text.trim()
          : (paymentToken ?? '');
      final userId = supabase.auth.currentUser?.id;

      // 1. Insert sale header
      final saleRes = await supabase
          .from('sales')
          .insert({
            'user_id': userId,
            'customer_name': customerName,
            'total_amount': _grandTotal,
            'discount_percentage': _discountPercent,
            'amount_paid': amountPaid,
            'change_amount': changeAmount,
            'payment_method': _paymentMethod,
            'transaction_reference': ref.isEmpty ? null : ref,
            'payment_token': paymentToken,
          })
          .select()
          .single();

      final saleId = (saleRes['id'] as num).toInt();

      // 2. Insert sale items & run RPC bundle/stock deduction
      final receiptItems = <Map<String, dynamic>>[];
      for (final item in widget.cart) {
        await supabase.from('sale_items').insert({
          'sale_id': saleId,
          'product_id': item.id,
          'quantity': item.qty,
          'price': item.price,
        });

        await supabase.rpc(
          'deduct_stock_after_sale',
          params: {'p_product_id': item.id, 'p_qty': item.qty},
        );

        receiptItems.add({
          'name': capitalizeFirstWord(item.name),
          'qty': item.qty,
          'price': item.price,
          'subtotal': item.subtotal,
        });
      }

      // 3. Clear local cached cart
      await CartCacheService.clearCart();

      if (!mounted) return;
      final receiptData = {
        'invoice_no': 'GN-${saleId.toString().padLeft(6, '0')}',
        'date': DateFormat('yyyy-MM-dd HH:mm:ss').format(DateTime.now()),
        'customer': customerName,
        'items': receiptItems,
        'discount': _discountPercent,
        'total': _grandTotal,
        'paid': amountPaid,
        'change': changeAmount,
        'method': _paymentMethod,
        'ref': ref,
        'payment_token': paymentToken ?? '',
      };

      await Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => ReceiptScreen(receipt: receiptData)),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text('Checkout failed: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isSubmitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('Cart Summary & Checkout')),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Cart Items
          ...widget.cart.map(
            (item) => Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: ListTile(
                title: Text(
                  capitalizeFirstWord(item.name),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 13,
                  ),
                ),
                subtitle: Text(
                  'RM ${_currency.format(item.price)} x ${item.qty}${item.isBundle ? ' (BUNDLE)' : ''}',
                  style: const TextStyle(fontSize: 12),
                ),
                trailing: Text(
                  'RM ${_currency.format(item.subtotal)}',
                  style: const TextStyle(
                    fontWeight: FontWeight.w900,
                    color: GadekTheme.forestDark,
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),

          // Payment & Customer Details
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TextField(
                    controller: _customerCtrl,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: [FirstLetterCapitalizer()],
                    decoration: const InputDecoration(
                      labelText: 'Customer Name (Optional)',
                      hintText: 'Walk-in customer',
                      prefixIcon: Icon(Icons.person_outline),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<int>(
                    value: _discountPercent,
                    decoration: const InputDecoration(
                      labelText: 'Apply Discount Offer',
                      prefixIcon: Icon(Icons.discount_outlined),
                    ),
                    items: _discounts
                        .map(
                          (d) => DropdownMenuItem(
                            value: d,
                            child: Text(
                              d == 0 ? 'No Discount (0%)' : '$d% Off',
                            ),
                          ),
                        )
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _discountPercent = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _paymentMethod,
                    decoration: const InputDecoration(
                      labelText: 'Payment Method',
                      prefixIcon: Icon(Icons.payments_outlined),
                    ),
                    items: _methods
                        .map((m) => DropdownMenuItem(value: m, child: Text(m)))
                        .toList(),
                    onChanged: (v) {
                      if (v != null) setState(() => _paymentMethod = v);
                    },
                  ),
                  const SizedBox(height: 12),
                  if (_paymentMethod == 'Cash') ...[
                    TextField(
                      controller: _cashCtrl,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      onChanged: (_) => setState(() {}),
                      decoration: const InputDecoration(
                        labelText: 'Received Cash (RM)',
                        hintText: '0.00',
                        prefixIcon: Icon(Icons.attach_money),
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'Change Due Back:',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        Text(
                          'RM ${_currency.format(_changeDue)}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            color: GadekTheme.mossGreen,
                            fontSize: 16,
                          ),
                        ),
                      ],
                    ),
                  ] else
                    TextField(
                      controller: _refCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Ref No. / Payment Token (Optional)',
                        hintText: 'Leave blank to auto-generate tok_gadek_...',
                        prefixIcon: Icon(Icons.qr_code_2),
                      ),
                    ),
                  const Divider(height: 24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Subtotal'),
                      Text('RM ${_currency.format(_subtotal)}'),
                    ],
                  ),
                  const SizedBox(height: 4),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text(
                        'Grand Net Bill',
                        style: TextStyle(
                          fontSize: 17,
                          fontWeight: FontWeight.w900,
                          color: GadekTheme.forestDark,
                        ),
                      ),
                      Text(
                        'RM ${_currency.format(_grandTotal)}',
                        style: const TextStyle(
                          fontSize: 18,
                          fontWeight: FontWeight.w900,
                          color: GadekTheme.mossGreen,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 18),
                  SizedBox(
                    width: double.infinity,
                    child: ElevatedButton.icon(
                      onPressed: _isSubmitting ? null : _completeSale,
                      icon: _isSubmitting
                          ? const SizedBox(
                              height: 18,
                              width: 18,
                              child: CircularProgressIndicator(
                                strokeWidth: 2,
                                color: Colors.white,
                              ),
                            )
                          : const Icon(Icons.check_circle_outline),
                      label: const Text('COMPLETE & ISSUE RECEIPT'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
