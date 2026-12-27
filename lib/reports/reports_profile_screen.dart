import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../main.dart';
import '../pos/receipt_screen.dart';
import '../screens/auth/login_screen.dart';
import '../theme/gadek_theme.dart';

class ReportsProfileScreen extends StatefulWidget {
  const ReportsProfileScreen({super.key});

  @override
  State<ReportsProfileScreen> createState() => _ReportsProfileScreenState();
}

class _ReportsProfileScreenState extends State<ReportsProfileScreen>
    with SingleTickerProviderStateMixin {
  late final TabController _tabController;
  final _currency = NumberFormat('#,##0.00', 'en_MY');

  bool _isLoadingSales = true;
  bool _isLoadingStaff = true;
  String _searchQuery = '';

  List<Map<String, dynamic>> _sales = [];
  List<Map<String, dynamic>> _staff = [];
  Map<String, dynamic>? _currentProfile;

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 2, vsync: this);
    _loadSales();
    _loadStaffAndProfile();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadSales() async {
    setState(() => _isLoadingSales = true);
    try {
      final res = await supabase
          .from('sales')
          .select()
          .order('id', ascending: false)
          .limit(50);

      if (!mounted) return;
      setState(() {
        _sales = List<Map<String, dynamic>>.from(res);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text('Failed to load sales: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoadingSales = false);
    }
  }

  Future<void> _loadStaffAndProfile() async {
    setState(() => _isLoadingStaff = true);
    try {
      final uid = supabase.auth.currentUser?.id;
      final res = await supabase
          .from('profiles')
          .select()
          .order('created_at', ascending: false);

      final list = List<Map<String, dynamic>>.from(res);
      Map<String, dynamic>? me;
      if (uid != null) {
        final match = list.where((p) => p['id'] == uid);
        if (match.isNotEmpty) me = match.first;
      }

      if (!mounted) return;
      setState(() {
        _staff = list;
        _currentProfile = me;
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text('Failed to load staff profiles: $e'),
        ),
      );
    } finally {
      if (mounted) setState(() => _isLoadingStaff = false);
    }
  }

  Future<void> _openReceipt(Map<String, dynamic> sale) async {
    final saleId = (sale['id'] as num).toInt();
    try {
      final itemsRes = await supabase
          .from('sale_items')
          .select('quantity, price, products(name)')
          .eq('sale_id', saleId);

      final items = List<Map<String, dynamic>>.from(itemsRes).map((row) {
        final prod = row['products'] as Map<String, dynamic>?;
        final qty = (row['quantity'] as num?)?.toInt() ?? 0;
        final price = (row['price'] as num?)?.toDouble() ?? 0;
        return {
          'name': (prod?['name'] ?? 'Item').toString(),
          'qty': qty,
          'price': price,
          'subtotal': qty * price,
        };
      }).toList();

      final rawDate = sale['sale_date']?.toString();
      final parsedDate = rawDate != null
          ? DateTime.tryParse(rawDate)?.toLocal()
          : null;
      final dateStr = parsedDate != null
          ? DateFormat('yyyy-MM-dd HH:mm:ss').format(parsedDate)
          : '-';

      if (!mounted) return;
      await Navigator.of(context).push(
        MaterialPageRoute(
          builder: (_) => ReceiptScreen(
            receipt: {
              'invoice_no': 'GN-${saleId.toString().padLeft(6, '0')}',
              'date': dateStr,
              'customer': (sale['customer_name'] ?? 'Walk-in Customer')
                  .toString(),
              'items': items,
              'discount': sale['discount_percentage'] ?? 0,
              'total': (sale['total_amount'] as num?)?.toDouble() ?? 0,
              'paid': (sale['amount_paid'] as num?)?.toDouble() ?? 0,
              'change': (sale['change_amount'] as num?)?.toDouble() ?? 0,
              'method': (sale['payment_method'] ?? 'Cash').toString(),
              'ref': (sale['transaction_reference'] ?? '').toString(),
            },
          ),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text('Could not open receipt: $e'),
        ),
      );
    }
  }

  Future<void> _toggleStaffVerification(
    String userId,
    bool currentStatus,
  ) async {
    try {
      await supabase
          .from('profiles')
          .update({'is_verified': !currentStatus})
          .eq('id', userId);
      _loadStaffAndProfile();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text('Update failed: $e'),
        ),
      );
    }
  }

  Future<void> _logout() async {
    await supabase.auth.signOut();
    if (!mounted) return;
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const LoginScreen()),
      (_) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Reports & Staff'),
        bottom: TabBar(
          controller: _tabController,
          labelColor: GadekTheme.limeAccent,
          unselectedLabelColor: Colors.white70,
          indicatorColor: GadekTheme.limeAccent,
          tabs: const [
            Tab(icon: Icon(Icons.receipt_long), text: 'Sales Ledger'),
            Tab(icon: Icon(Icons.manage_accounts), text: 'Staff & Profile'),
          ],
        ),
      ),
      body: TabBarView(
        controller: _tabController,
        children: [_buildSalesTab(), _buildStaffTab()],
      ),
    );
  }

  Widget _buildSalesTab() {
    final filtered = _sales.where((s) {
      final q = _searchQuery.toLowerCase();
      final name = (s['customer_name'] ?? '').toString().toLowerCase();
      final idStr = 'gn-${s['id'].toString().padLeft(6, '0')}';
      return name.contains(q) || idStr.contains(q);
    }).toList();

    return Column(
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
          child: TextField(
            onChanged: (v) => setState(() => _searchQuery = v),
            decoration: InputDecoration(
              hintText: 'Search customer name or GN-000001...',
              prefixIcon: const Icon(Icons.search),
              suffixIcon: _searchQuery.isNotEmpty
                  ? IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () => setState(() => _searchQuery = ''),
                    )
                  : null,
            ),
          ),
        ),
        Expanded(
          child: _isLoadingSales
              ? const Center(child: CircularProgressIndicator())
              : RefreshIndicator(
                  onRefresh: _loadSales,
                  child: filtered.isEmpty
                      ? ListView(
                          children: const [
                            SizedBox(height: 80),
                            Center(
                              child: Text(
                                'No sales records found.',
                                style: TextStyle(color: Colors.grey),
                              ),
                            ),
                          ],
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: filtered.length,
                          itemBuilder: (ctx, i) {
                            final sale = filtered[i];
                            final id = (sale['id'] as num).toInt();
                            final receiptNo =
                                'GN-${id.toString().padLeft(6, '0')}';
                            final amount =
                                (sale['total_amount'] as num?)?.toDouble() ?? 0;
                            final rawDate = sale['sale_date']?.toString();
                            final parsedDate = rawDate != null
                                ? DateTime.tryParse(rawDate)?.toLocal()
                                : null;
                            final dateLabel = parsedDate != null
                                ? DateFormat('dd/MM/yyyy HH:mm')
                                      .format(parsedDate)
                                : '-';

                            return Card(
                              margin: const EdgeInsets.only(bottom: 10),
                              child: ListTile(
                                onTap: () => _openReceipt(sale),
                                leading: Container(
                                  padding: const EdgeInsets.all(10),
                                  decoration: BoxDecoration(
                                    color: GadekTheme.limeAccent.withValues(
                                      alpha: 0.4,
                                    ),
                                    borderRadius: BorderRadius.circular(12),
                                  ),
                                  child: const Icon(
                                    Icons.receipt,
                                    color: GadekTheme.forestDark,
                                  ),
                                ),
                                title: Text(
                                  (sale['customer_name'] ?? 'Walk-in Customer')
                                      .toString(),
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 14,
                                    color: GadekTheme.forestDark,
                                  ),
                                ),
                                subtitle: Text(
                                  '$receiptNo • ${sale['payment_method'] ?? 'Cash'} • $dateLabel',
                                  style: const TextStyle(fontSize: 11),
                                ),
                                trailing: Text(
                                  'RM ${_currency.format(amount)}',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w900,
                                    fontSize: 13,
                                    color: GadekTheme.mossGreen,
                                  ),
                                ),
                              ),
                            );
                          },
                        ),
                ),
        ),
      ],
    );
  }

  Widget _buildStaffTab() {
    if (_isLoadingStaff) {
      return const Center(child: CircularProgressIndicator());
    }

    final email = supabase.auth.currentUser?.email ?? '-';
    final username = (_currentProfile?['username'] ?? email.split('@').first)
        .toString();
    final role = (_currentProfile?['role'] ?? 'Staff').toString();

    return RefreshIndicator(
      onRefresh: _loadStaffAndProfile,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          // Logged-in User Card
          Card(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  CircleAvatar(
                    radius: 26,
                    backgroundColor: GadekTheme.forestDark,
                    child: Text(
                      username.isNotEmpty ? username[0].toUpperCase() : 'U',
                      style: const TextStyle(
                        color: GadekTheme.limeAccent,
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          username,
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w900,
                            color: GadekTheme.forestDark,
                          ),
                        ),
                        Text(
                          email,
                          style: const TextStyle(
                            fontSize: 12,
                            color: Colors.grey,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 8,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: GadekTheme.limeAccent.withValues(alpha: 0.4),
                            borderRadius: BorderRadius.circular(10),
                          ),
                          child: Text(
                            role.toUpperCase(),
                            style: const TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                              color: GadekTheme.mossGreen,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ),
                  IconButton(
                    tooltip: 'Logout',
                    icon: const Icon(Icons.logout, color: Colors.red),
                    onPressed: _logout,
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 20),

          const Text(
            'Registered Staff Accounts',
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w900,
              color: GadekTheme.forestDark,
            ),
          ),
          const SizedBox(height: 8),

          ..._staff.map((user) {
            final uid = user['id'].toString();
            final isVerified = user['is_verified'] == true;
            final isMe = uid == supabase.auth.currentUser?.id;

            return Card(
              margin: const EdgeInsets.only(bottom: 8),
              child: SwitchListTile(
                value: isVerified,
                activeThumbColor: GadekTheme.mossGreen,
                title: Text(
                  (user['username'] ?? 'Staff').toString(),
                  style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    fontSize: 14,
                  ),
                ),
                subtitle: Text(
                  '${user['role'] ?? 'Staff'} • ${isVerified ? 'Verified' : 'Pending Approval'}',
                  style: TextStyle(
                    fontSize: 12,
                    color: isVerified
                        ? GadekTheme.mossGreen
                        : Colors.amber.shade800,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                onChanged: isMe
                    ? null
                    : (_) => _toggleStaffVerification(uid, isVerified),
              ),
            );
          }),
        ],
      ),
    );
  }
}
