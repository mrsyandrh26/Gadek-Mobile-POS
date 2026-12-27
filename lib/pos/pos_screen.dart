import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../main.dart';
import '../models/cart_item.dart';
import '../services/cart_cache_service.dart';
import '../theme/gadek_theme.dart';
import '../utils/text_formatters.dart';
import 'checkout_screen.dart';

class PosScreen extends StatefulWidget {
  const PosScreen({super.key});

  @override
  State<PosScreen> createState() => _PosScreenState();
}

class _PosScreenState extends State<PosScreen> {
  bool _isLoading = true;
  bool _isGridView = true;
  String _searchQuery = '';
  String _selectedCategory = 'All';
  List<Map<String, dynamic>> _products = [];
  List<CartItem> _cart = [];
  final _currency = NumberFormat('#,##0.00', 'en_MY');

  final List<String> _categories = const [
    'All',
    'Bundle',
    'Plant',
    'Soil',
    'Stone',
    'Pot',
    'Tools',
  ];

  @override
  void initState() {
    super.initState();
    _initPos();
  }

  Future<void> _initPos() async {
    final cached = await CartCacheService.loadCart();
    if (mounted) setState(() => _cart = cached);
    await _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() => _isLoading = true);
    try {
      final res = await supabase
          .from('products')
          .select('id, name, category, price, quantity, is_set, image_url')
          .or('quantity.gt.0,is_set.eq.true')
          .order('is_set', ascending: false)
          .order('name', ascending: true);

      if (!mounted) return;
      setState(() {
        _products = List<Map<String, dynamic>>.from(res);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Failed to load POS items: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  int _qtyInCart(int productId) {
    final idx = _cart.indexWhere((c) => c.id == productId);
    return idx == -1 ? 0 : _cart[idx].qty;
  }

  IconData _iconForCategory(String category) {
    switch (category.toLowerCase()) {
      case 'bundle':
        return Icons.layers_outlined;
      case 'plant':
        return Icons.local_florist_outlined;
      case 'soil':
        return Icons.grass_outlined;
      case 'stone':
        return Icons.landscape_outlined;
      case 'pot':
        return Icons.yard_outlined;
      case 'tools':
        return Icons.handyman_outlined;
      default:
        return Icons.eco_outlined;
    }
  }

  Future<void> _addToCart(Map<String, dynamic> p) async {
    final id = (p['id'] as num).toInt();
    final isBundle = p['is_set'] == true;
    final maxStock = isBundle ? 999 : ((p['quantity'] as num?)?.toInt() ?? 0);

    final idx = _cart.indexWhere((c) => c.id == id);
    if (idx != -1) {
      if (_cart[idx].qty >= maxStock) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Max stock limit reached ($maxStock).')),
        );
        return;
      }
      setState(() => _cart[idx].qty++);
    } else {
      setState(() {
        _cart.add(
          CartItem(
            id: id,
            name: capitalizeFirstWord((p['name'] ?? '').toString()),
            price: (p['price'] as num).toDouble(),
            maxStock: maxStock,
            isBundle: isBundle,
          ),
        );
      });
    }
    await CartCacheService.saveCart(_cart);
  }

  Future<void> _clearCart() async {
    setState(() => _cart.clear());
    await CartCacheService.clearCart();
  }

  Future<void> _openCheckout() async {
    await Navigator.of(context)
        .push(MaterialPageRoute(builder: (_) => CheckoutScreen(cart: _cart)));
    await _initPos();
  }

  Widget _buildProductImage(
    String imageUrl,
    String cat,
    bool isBundle, {
    double iconSize = 36,
  }) {
    return Container(
      color: isBundle ? Colors.orange.shade50 : Colors.grey.shade100,
      child: imageUrl.isNotEmpty
          ? Image.network(
              imageUrl,
              fit: BoxFit.cover,
              errorBuilder: (_, __, ___) => Center(
                child: Icon(
                  _iconForCategory(cat),
                  size: iconSize,
                  color: isBundle ? Colors.orange : GadekTheme.mossGreen,
                ),
              ),
            )
          : Center(
              child: Icon(
                _iconForCategory(cat),
                size: iconSize,
                color: isBundle ? Colors.orange : GadekTheme.mossGreen,
              ),
            ),
    );
  }

  Widget _buildGridCard(Map<String, dynamic> p) {
    final id = (p['id'] as num).toInt();
    final isBundle = p['is_set'] == true;
    final qty = (p['quantity'] as num?)?.toInt() ?? 0;
    final inCart = _qtyInCart(id);
    final cat = (p['category'] ?? '').toString();
    final imageUrl = (p['image_url'] ?? '').toString();

    return Material(
      color: isBundle ? const Color(0xFFFFF8EE) : Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: inCart > 0 ? 3 : 0.5,
      child: InkWell(
        onTap: () => _addToCart(p),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: inCart > 0
                  ? GadekTheme.mossGreen
                  : isBundle
                  ? Colors.orange.shade300
                  : Colors.grey.shade200,
              width: inCart > 0 ? 2 : 1.1,
            ),
          ),
          clipBehavior: Clip.antiAlias,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              // Image Area with Badges
              Expanded(
                flex: 3,
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    _buildProductImage(imageUrl, cat, isBundle),
                    Positioned(
                      top: 6,
                      left: 6,
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 7,
                          vertical: 2,
                        ),
                        decoration: BoxDecoration(
                          color: isBundle
                              ? Colors.orange
                              : Colors.black.withValues(alpha: 0.65),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          isBundle ? 'BUNDLE' : 'x$qty',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 9,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ),
                    if (inCart > 0)
                      Positioned(
                        top: 6,
                        right: 6,
                        child: Container(
                          padding: const EdgeInsets.all(6),
                          decoration: const BoxDecoration(
                            color: GadekTheme.forestDark,
                            shape: BoxShape.circle,
                          ),
                          child: Text(
                            '$inCart',
                            style: const TextStyle(
                              color: GadekTheme.limeAccent,
                              fontSize: 10,
                              fontWeight: FontWeight.w900,
                            ),
                          ),
                        ),
                      ),
                  ],
                ),
              ),

              // Compact Details Area
              Padding(
                padding: const EdgeInsets.fromLTRB(9, 7, 9, 8),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      capitalizeFirstWord((p['name'] ?? '').toString()),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 12.5,
                        color: GadekTheme.forestDark,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          'RM ${_currency.format(p['price'])}',
                          style: const TextStyle(
                            fontWeight: FontWeight.w900,
                            fontSize: 13.5,
                            color: GadekTheme.mossGreen,
                          ),
                        ),
                        Icon(
                          Icons.add_circle,
                          size: 20,
                          color: inCart > 0
                              ? GadekTheme.forestDark
                              : GadekTheme.mossGreen,
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildListCard(Map<String, dynamic> p) {
    final id = (p['id'] as num).toInt();
    final isBundle = p['is_set'] == true;
    final qty = (p['quantity'] as num?)?.toInt() ?? 0;
    final inCart = _qtyInCart(id);
    final cat = (p['category'] ?? '').toString();
    final imageUrl = (p['image_url'] ?? '').toString();

    return Material(
      color: isBundle ? const Color(0xFFFFF8EE) : Colors.white,
      borderRadius: BorderRadius.circular(14),
      elevation: inCart > 0 ? 2 : 0.5,
      child: InkWell(
        onTap: () => _addToCart(p),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(14),
            border: Border.all(
              color: inCart > 0
                  ? GadekTheme.mossGreen
                  : isBundle
                  ? Colors.orange.shade300
                  : Colors.grey.shade200,
              width: inCart > 0 ? 2 : 1.1,
            ),
          ),
          child: Row(
            children: [
              ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                  width: 58,
                  height: 58,
                  child: _buildProductImage(
                    imageUrl,
                    cat,
                    isBundle,
                    iconSize: 26,
                  ),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      capitalizeFirstWord((p['name'] ?? '').toString()),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 13.5,
                        color: GadekTheme.forestDark,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 7,
                            vertical: 2,
                          ),
                          decoration: BoxDecoration(
                            color: isBundle
                                ? Colors.orange
                                : Colors.grey.shade200,
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Text(
                            isBundle ? 'BUNDLE' : '$cat • x$qty',
                            style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: isBundle
                                  ? Colors.white
                                  : GadekTheme.forestDark,
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Column(
                crossAxisAlignment: CrossAxisAlignment.end,
                children: [
                  Text(
                    'RM ${_currency.format(p['price'])}',
                    style: const TextStyle(
                      fontWeight: FontWeight.w900,
                      fontSize: 14,
                      color: GadekTheme.mossGreen,
                    ),
                  ),
                  const SizedBox(height: 4),
                  if (inCart > 0)
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: GadekTheme.forestDark,
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        'In cart: $inCart',
                        style: const TextStyle(
                          color: GadekTheme.limeAccent,
                          fontSize: 10,
                          fontWeight: FontWeight.w900,
                        ),
                      ),
                    )
                  else
                    const Icon(
                      Icons.add_circle,
                      size: 22,
                      color: GadekTheme.mossGreen,
                    ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _products.where((p) {
      final q = _searchQuery.toLowerCase();
      final name = (p['name'] ?? '').toString().toLowerCase();
      final cat = (p['category'] ?? '').toString();
      final matchesSearch = name.contains(q) || cat.toLowerCase().contains(q);
      final matchesCategory =
          _selectedCategory == 'All' ||
          cat.toLowerCase() == _selectedCategory.toLowerCase() ||
          (_selectedCategory == 'Bundle' && p['is_set'] == true);
      return matchesSearch && matchesCategory;
    }).toList();

    final totalQty = _cart.fold<int>(0, (s, e) => s + e.qty);
    final totalBill = _cart.fold<double>(0, (s, e) => s + e.subtotal);

    return Scaffold(
      backgroundColor: Colors.transparent,
      body: Column(
        children: [
          // Search Bar + Grid/List Toggle
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
            child: Row(
              children: [
                Expanded(
                  child: TextField(
                    onChanged: (v) => setState(() => _searchQuery = v),
                    decoration: InputDecoration(
                      hintText: 'Quick filter product name...',
                      prefixIcon: const Icon(Icons.search),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              icon: const Icon(Icons.clear),
                              onPressed: () =>
                                  setState(() => _searchQuery = ''),
                            )
                          : null,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                IconButton.filledTonal(
                  tooltip: _isGridView ? 'Switch to List' : 'Switch to Grid',
                  style: IconButton.styleFrom(
                    backgroundColor: Colors.white,
                    foregroundColor: GadekTheme.forestDark,
                    side: BorderSide(color: Colors.grey.shade300),
                  ),
                  icon: Icon(
                    _isGridView
                        ? Icons.view_list_rounded
                        : Icons.grid_view_rounded,
                  ),
                  onPressed: () => setState(() => _isGridView = !_isGridView),
                ),
              ],
            ),
          ),

          // Category Filter Chips
          SizedBox(
            height: 44,
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              scrollDirection: Axis.horizontal,
              itemCount: _categories.length,
              separatorBuilder: (_, __) => const SizedBox(width: 8),
              itemBuilder: (ctx, i) {
                final cat = _categories[i];
                final isSelected = _selectedCategory == cat;
                return ChoiceChip(
                  label: Text(cat),
                  selected: isSelected,
                  selectedColor: GadekTheme.forestDark,
                  checkmarkColor: Colors.white,
                  labelStyle: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: isSelected ? Colors.white : GadekTheme.forestDark,
                  ),
                  backgroundColor: Colors.white,
                  side: BorderSide(
                    color: isSelected
                        ? GadekTheme.forestDark
                        : Colors.grey.shade300,
                  ),
                  onSelected: (_) => setState(() => _selectedCategory = cat),
                );
              },
            ),
          ),
          const SizedBox(height: 6),

          // Product Grid or List
          Expanded(
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : RefreshIndicator(
                    onRefresh: _loadProducts,
                    child: filtered.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 80),
                              Center(
                                child: Text(
                                  'No matching products found.',
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                            ],
                          )
                        : _isGridView
                        ? GridView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
                            gridDelegate:
                                const SliverGridDelegateWithFixedCrossAxisCount(
                                  crossAxisCount: 2,
                                  crossAxisSpacing: 10,
                                  mainAxisSpacing: 10,
                                  childAspectRatio: 0.88,
                                ),
                            itemCount: filtered.length,
                            itemBuilder: (ctx, i) =>
                                _buildGridCard(filtered[i]),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 6, 16, 100),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 8),
                            itemBuilder: (ctx, i) =>
                                _buildListCard(filtered[i]),
                          ),
                  ),
          ),
        ],
      ),
      bottomSheet: _cart.isEmpty
          ? null
          : Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: GadekTheme.forestDark,
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withValues(alpha: 0.15),
                    blurRadius: 8,
                    offset: const Offset(0, -2),
                  ),
                ],
              ),
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          '$totalQty item(s) in cart',
                          style: const TextStyle(
                            color: GadekTheme.limeAccent,
                            fontSize: 11,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        Text(
                          'RM ${_currency.format(totalBill)}',
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 18,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ],
                    ),
                  ),
                  TextButton(
                    onPressed: _clearCart,
                    child: const Text(
                      'Clear',
                      style: TextStyle(color: Colors.white70),
                    ),
                  ),
                  const SizedBox(width: 8),
                  ElevatedButton(
                    style: ElevatedButton.styleFrom(
                      backgroundColor: GadekTheme.limeAccent,
                      foregroundColor: GadekTheme.forestDark,
                    ),
                    onPressed: _openCheckout,
                    child: const Text('CHECKOUT'),
                  ),
                ],
              ),
            ),
    );
  }
}
