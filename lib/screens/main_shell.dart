import 'package:flutter/material.dart';

import '../main.dart';
import '../theme/gadek_theme.dart';
import 'auth/login_screen.dart';
import '../dashboard/dashboard_screen.dart';
import '../inventory/inventory_screen.dart';
import '../pos/pos_screen.dart';
import '../bundles/bundles_screen.dart';
import '../invoices/invoices_screen.dart';
import '../reports/reports_profile_screen.dart';
import '../location/location_map_screen.dart';
import '../expenses/expenses_screen.dart';
import 'customer_orders_screen.dart';
import 'user_profile_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;
  bool _isCustomerMode = false;
  bool _isLoadingRole = true;
  String _userRole = 'Staff'; // Default to restricted Staff until loaded

  @override
  void initState() {
    super.initState();
    _loadUserRole();
  }

  Future<void> _loadUserRole() async {
    try {
      final user = supabase.auth.currentUser;
      if (user != null) {
        final profile = await supabase
            .from('profiles')
            .select('role')
            .eq('id', user.id)
            .maybeSingle();
        if (mounted && profile != null) {
          setState(() {
            _userRole = (profile['role'] ?? 'Staff').toString();
          });
        }
      }
    } catch (_) {
      // Keep default 'Staff' if lookup fails
    } finally {
      if (mounted) setState(() => _isLoadingRole = false);
    }
  }

  bool get _isAdmin => _userRole.toLowerCase() == 'admin';

  void _toggleMode() {
    setState(() {
      _isCustomerMode = !_isCustomerMode;
      _currentIndex = 0;
    });
  }

  Future<void> _logout() async {
    await supabase.auth.signOut();
    if (!mounted) return;
    Navigator.of(
      context,
    ).pushReplacement(MaterialPageRoute(builder: (_) => const LoginScreen()));
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoadingRole) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    // 1. Admin Mode (Full Access)
    final adminTitles = const [
      'Management Overview',
      'Counter Sales POS',
      'Stock Inventory',
      'More Modules',
    ];

    final adminPages = [
      const DashboardScreen(),
      const PosScreen(),
      const InventoryScreen(),
      ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: Center(
              child: Image.asset(
                'assets/images/logo.png',
                height: 50,
                fit: BoxFit.contain,
              ),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.storefront, color: GadekTheme.mossGreen),
            title: const Text('Customer Shop Mode'),
            subtitle: const Text('Preview online browsing, orders & profile'),
            onTap: _toggleMode,
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.layers, color: GadekTheme.mossGreen),
            title: const Text('Bundles / Set Creator'),
            subtitle: const Text('Manage combo plant sets'),
            onTap: () => Navigator.of(context)
                .push(MaterialPageRoute(builder: (_) => const BundlesScreen())),
          ),
          ListTile(
            leading: const Icon(Icons.folder_copy, color: GadekTheme.mossGreen),
            title: const Text('Supplier Invoice Vault'),
            subtitle: const Text('Upload & view supplier PDFs/images'),
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const InvoicesScreen())),
          ),
          ListTile(
            leading: const Icon(
              Icons.account_balance_wallet,
              color: GadekTheme.mossGreen,
            ),
            title: const Text('Expense Tracking'),
            subtitle: const Text('Record nursery operating expenses'),
            onTap: () => Navigator.of(
              context,
            ).push(MaterialPageRoute(builder: (_) => const ExpensesScreen())),
          ),
          ListTile(
            leading: const Icon(Icons.map, color: GadekTheme.mossGreen),
            title: const Text('Branch & Delivery Map'),
            subtitle: const Text('OpenStreetMap + Geocoding API'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const LocationMapScreen()),
            ),
          ),
          ListTile(
            leading: const Icon(Icons.bar_chart, color: GadekTheme.mossGreen),
            title: const Text('Reports & Staff Management'),
            subtitle: const Text('Analytics & user approval'),
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const ReportsProfileScreen()),
            ),
          ),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text('Logout', style: TextStyle(color: Colors.red)),
            onTap: _logout,
          ),
        ],
      ),
    ];

    // 2. Staff Mode (Restricted: Home, POS, Delivery Map, Receipts History)
    final staffTitles = const [
      'Home',
      'Counter Sales POS',
      'Delivery Map',
      'Receipts History',
    ];

    final staffPages = const [
      DashboardScreen(),
      PosScreen(),
      LocationMapScreen(),
      CustomerOrdersScreen(),
    ];

    // 3. Customer Shop Mode (Admin preview)
    final customerTitles = const [
      'Gadek Nursery Shop',
      'My Orders',
      'My Profile',
    ];

    final customerPages = [
      const PosScreen(),
      const CustomerOrdersScreen(),
      UserProfileScreen(
        isCustomerMode: true,
        onToggleMode: _toggleMode,
        onLogout: _logout,
      ),
    ];

    // Select active view based on role
    final List<String> activeTitles;
    final List<Widget> activePages;
    final List<NavigationDestination> activeDestinations;

    if (!_isAdmin) {
      // Staff always sees only these 4 tabs
      activeTitles = staffTitles;
      activePages = staffPages;
      activeDestinations = const [
        NavigationDestination(
          icon: Icon(Icons.dashboard_outlined),
          selectedIcon: Icon(Icons.dashboard, color: GadekTheme.forestDark),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.point_of_sale_outlined),
          selectedIcon: Icon(Icons.point_of_sale, color: GadekTheme.forestDark),
          label: 'POS',
        ),
        NavigationDestination(
          icon: Icon(Icons.map_outlined),
          selectedIcon: Icon(Icons.map, color: GadekTheme.forestDark),
          label: 'Map',
        ),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long, color: GadekTheme.forestDark),
          label: 'Receipts',
        ),
      ];
    } else if (_isCustomerMode) {
      activeTitles = customerTitles;
      activePages = customerPages;
      activeDestinations = const [
        NavigationDestination(
          icon: Icon(Icons.storefront_outlined),
          selectedIcon: Icon(Icons.storefront, color: GadekTheme.forestDark),
          label: 'Shop',
        ),
        NavigationDestination(
          icon: Icon(Icons.receipt_long_outlined),
          selectedIcon: Icon(Icons.receipt_long, color: GadekTheme.forestDark),
          label: 'Orders',
        ),
        NavigationDestination(
          icon: Icon(Icons.person_outline),
          selectedIcon: Icon(Icons.person, color: GadekTheme.forestDark),
          label: 'Profile',
        ),
      ];
    } else {
      activeTitles = adminTitles;
      activePages = adminPages;
      activeDestinations = const [
        NavigationDestination(
          icon: Icon(Icons.dashboard_outlined),
          selectedIcon: Icon(Icons.dashboard, color: GadekTheme.forestDark),
          label: 'Home',
        ),
        NavigationDestination(
          icon: Icon(Icons.point_of_sale_outlined),
          selectedIcon: Icon(Icons.point_of_sale, color: GadekTheme.forestDark),
          label: 'POS',
        ),
        NavigationDestination(
          icon: Icon(Icons.inventory_2_outlined),
          selectedIcon: Icon(Icons.inventory_2, color: GadekTheme.forestDark),
          label: 'Stock',
        ),
        NavigationDestination(
          icon: Icon(Icons.menu),
          selectedIcon: Icon(Icons.menu_open, color: GadekTheme.forestDark),
          label: 'More',
        ),
      ];
    }

    // Safety guard in case index goes out of range when switching roles
    final safeIndex = _currentIndex < activePages.length ? _currentIndex : 0;

    return Scaffold(
      appBar: AppBar(
        title: Text(
          activeTitles[safeIndex],
          style: const TextStyle(fontWeight: FontWeight.bold),
        ),
        actions: [
          if (_isAdmin)
            IconButton(
              tooltip: _isCustomerMode
                  ? 'Switch to Admin Mode'
                  : 'Switch to Customer Shop Mode',
              icon: Icon(
                _isCustomerMode ? Icons.admin_panel_settings : Icons.storefront,
              ),
              onPressed: _toggleMode,
            ),
          IconButton(
            tooltip: 'Logout',
            icon: const Icon(Icons.logout),
            onPressed: _logout,
          ),
        ],
      ),
      body: activePages[safeIndex],
      bottomNavigationBar: NavigationBar(
        selectedIndex: safeIndex,
        onDestinationSelected: (i) => setState(() => _currentIndex = i),
        indicatorColor: GadekTheme.limeAccent,
        destinations: activeDestinations,
      ),
    );
  }
}
