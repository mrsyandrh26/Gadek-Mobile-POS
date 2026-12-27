import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main.dart';
import '../theme/gadek_theme.dart';
import '../utils/text_formatters.dart';

class InventoryScreen extends StatefulWidget {
  const InventoryScreen({super.key});

  @override
  State<InventoryScreen> createState() => _InventoryScreenState();
}

class _InventoryScreenState extends State<InventoryScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  String _searchQuery = '';

  List<Map<String, dynamic>> _products = [];
  final _currency = NumberFormat('#,##0.00', 'en_MY');

  final List<String> _categories = const [
    'Plant',
    'Soil',
    'Stone',
    'Pot',
    'Tools',
  ];

  final List<int> _alertOptions = const [10, 30];

  @override
  void initState() {
    super.initState();
    _loadProducts();
  }

  Future<void> _loadProducts() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await supabase
          .from('products')
          .select()
          .eq('is_set', false)
          .order('id', ascending: false);

      if (!mounted) return;
      setState(() {
        _products = List<Map<String, dynamic>>.from(res);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Failed to load inventory: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<String?> _uploadProductImage(
    Uint8List bytes,
    String originalName,
  ) async {
    final ext = originalName.contains('.')
        ? originalName.split('.').last.toLowerCase()
        : 'jpg';
    final fileName = 'prod_${DateTime.now().millisecondsSinceEpoch}.$ext';

    await supabase.storage
        .from('product-images')
        .uploadBinary(
          fileName,
          bytes,
          fileOptions: FileOptions(
            contentType: ext == 'png' ? 'image/png' : 'image/jpeg',
            upsert: true,
          ),
        );

    return supabase.storage.from('product-images').getPublicUrl(fileName);
  }

  Future<void> _deleteProduct(int id, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Product'),
        content: Text('Drop "$name" permanently from inventory?'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: Colors.red),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );

    if (confirm != true) return;

    try {
      await supabase.from('products').delete().eq('id', id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Deleted "$name"')));
      _loadProducts();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          backgroundColor: Colors.red,
          content: Text('Delete failed: $e'),
        ),
      );
    }
  }

  void _showProductForm({Map<String, dynamic>? existing}) {
    final isEdit = existing != null;
    final formKey = GlobalKey<FormState>();

    final nameCtrl = TextEditingController(
      text: existing != null
          ? capitalizeFirstWord(existing['name']?.toString() ?? '')
          : '',
    );
    final subCatCtrl = TextEditingController(
      text: existing != null
          ? capitalizeFirstWord(existing['sub_category']?.toString() ?? '')
          : '',
    );
    final qtyCtrl = TextEditingController(
      text: existing?['quantity']?.toString() ?? '',
    );
    final priceCtrl = TextEditingController(
      text: existing != null
          ? (existing['price'] as num).toStringAsFixed(2)
          : '',
    );

    String selectedCategory =
        existing?['category']?.toString() ?? _categories.first;
    if (!_categories.contains(selectedCategory)) {
      selectedCategory = _categories.first;
    }

    int selectedAlert = (existing?['alert_level'] as num?)?.toInt() ?? 10;
    if (!_alertOptions.contains(selectedAlert)) {
      selectedAlert = 10;
    }

    String? existingImageUrl = existing?['image_url']?.toString();
    Uint8List? pickedImageBytes;
    String? pickedImageName;
    bool isSaving = false;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setModalState) {
            return Padding(
              padding: EdgeInsets.only(
                left: 20,
                right: 20,
                top: 20,
                bottom: MediaQuery.of(ctx).viewInsets.bottom + 20,
              ),
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            isEdit ? 'Edit Item Context' : 'Add / Restock Item',
                            style: const TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w900,
                              color: GadekTheme.forestDark,
                            ),
                          ),
                          IconButton(
                            onPressed: () => Navigator.pop(ctx),
                            icon: const Icon(Icons.close),
                          ),
                        ],
                      ),
                      const Divider(),
                      const SizedBox(height: 12),

                      // Product Picture Picker
                      Row(
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              color: Colors.grey.shade100,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.grey.shade300),
                            ),
                            clipBehavior: Clip.antiAlias,
                            child: pickedImageBytes != null
                                ? Image.memory(
                                    pickedImageBytes!,
                                    fit: BoxFit.cover,
                                  )
                                : (existingImageUrl != null &&
                                      existingImageUrl.isNotEmpty)
                                ? Image.network(
                                    existingImageUrl,
                                    fit: BoxFit.cover,
                                    errorBuilder: (_, __, ___) => const Icon(
                                      Icons.eco,
                                      color: GadekTheme.mossGreen,
                                      size: 32,
                                    ),
                                  )
                                : const Icon(
                                    Icons.add_photo_alternate_outlined,
                                    color: Colors.grey,
                                    size: 30,
                                  ),
                          ),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: () async {
                                    final result = await FilePicker.platform
                                        .pickFiles(
                                          type: FileType.image,
                                          withData: true,
                                        );
                                    if (result != null &&
                                        result.files.single.bytes != null) {
                                      setModalState(() {
                                        pickedImageBytes =
                                            result.files.single.bytes;
                                        pickedImageName =
                                            result.files.single.name;
                                      });
                                    }
                                  },
                                  icon: const Icon(
                                    Icons.photo_library_outlined,
                                  ),
                                  label: Text(
                                    pickedImageBytes != null ||
                                            (existingImageUrl != null &&
                                                existingImageUrl.isNotEmpty)
                                        ? 'Change Photo'
                                        : 'Add Product Photo',
                                  ),
                                ),
                                if (pickedImageName != null)
                                  Text(
                                    pickedImageName!,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: Colors.grey,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 14),

                      // Product Name
                      TextFormField(
                        controller: nameCtrl,
                        textCapitalization: TextCapitalization.words,
                        inputFormatters: [FirstLetterCapitalizer()],
                        decoration: const InputDecoration(
                          labelText: 'Product Name',
                          hintText: 'e.g. Bunga Raya',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Enter a product name'
                            : null,
                      ),
                      const SizedBox(height: 12),

                      // Category + Sub-Category
                      Row(
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedCategory,
                              decoration: const InputDecoration(
                                labelText: 'Main Category',
                              ),
                              items: _categories
                                  .map(
                                    (c) => DropdownMenuItem(
                                      value: c,
                                      child: Text(c),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => selectedCategory = v);
                                }
                              },
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: TextFormField(
                              controller: subCatCtrl,
                              textCapitalization: TextCapitalization.words,
                              inputFormatters: [FirstLetterCapitalizer()],
                              decoration: const InputDecoration(
                                labelText: 'Sub-Category',
                                hintText: 'Indoor, Plastic',
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),

                      // Quantity, Price, Alert At
                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: qtyCtrl,
                              keyboardType: TextInputType.number,
                              decoration: const InputDecoration(
                                labelText: 'Quantity',
                              ),
                              validator: (v) {
                                final parsed = int.tryParse(v ?? '');
                                if (parsed == null || parsed < 0) {
                                  return 'Min 0';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: TextFormField(
                              controller: priceCtrl,
                              keyboardType:
                                  const TextInputType.numberWithOptions(
                                    decimal: true,
                                  ),
                              decoration: const InputDecoration(
                                labelText: 'Price (RM)',
                              ),
                              validator: (v) {
                                final parsed = double.tryParse(v ?? '');
                                if (parsed == null || parsed <= 0) {
                                  return '> 0';
                                }
                                return null;
                              },
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              value: selectedAlert,
                              decoration: const InputDecoration(
                                labelText: 'Alert At',
                              ),
                              items: _alertOptions
                                  .map(
                                    (lvl) => DropdownMenuItem(
                                      value: lvl,
                                      child: Text('$lvl units'),
                                    ),
                                  )
                                  .toList(),
                              onChanged: (v) {
                                if (v != null) {
                                  setModalState(() => selectedAlert = v);
                                }
                              },
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 20),

                      // Save button
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton(
                          style: ElevatedButton.styleFrom(
                            backgroundColor: isEdit
                                ? Colors.blue.shade700
                                : GadekTheme.forestDark,
                          ),
                          onPressed: isSaving
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) return;
                                  setModalState(() => isSaving = true);

                                  try {
                                    String? finalImageUrl = existingImageUrl;
                                    if (pickedImageBytes != null &&
                                        pickedImageName != null) {
                                      finalImageUrl = await _uploadProductImage(
                                        pickedImageBytes!,
                                        pickedImageName!,
                                      );
                                    }

                                    final payload = {
                                      'name': capitalizeFirstWord(
                                        nameCtrl.text,
                                      ),
                                      'category': selectedCategory,
                                      'sub_category':
                                          subCatCtrl.text.trim().isEmpty
                                          ? null
                                          : capitalizeFirstWord(
                                              subCatCtrl.text,
                                            ),
                                      'quantity': int.parse(
                                        qtyCtrl.text.trim(),
                                      ),
                                      'price': double.parse(
                                        priceCtrl.text.trim(),
                                      ),
                                      'alert_level': selectedAlert,
                                      'image_url': finalImageUrl,
                                    };

                                    if (isEdit) {
                                      await supabase
                                          .from('products')
                                          .update(payload)
                                          .eq('id', existing['id']);
                                    } else {
                                      await supabase
                                          .from('products')
                                          .insert(payload);
                                    }
                                    if (!ctx.mounted) return;
                                    Navigator.pop(ctx);
                                    _loadProducts();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          isEdit
                                              ? 'Product updated!'
                                              : 'Product saved & synced!',
                                        ),
                                      ),
                                    );
                                  } catch (e) {
                                    setModalState(() => isSaving = false);
                                    if (!ctx.mounted) return;
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        backgroundColor: Colors.red,
                                        content: Text('Save failed: $e'),
                                      ),
                                    );
                                  }
                                },
                          child: isSaving
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : Text(
                                  isEdit ? 'APPLY UPDATES' : 'SAVE & SYNC ITEM',
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _products.where((p) {
      final q = _searchQuery.toLowerCase();
      final name = (p['name'] ?? '').toString().toLowerCase();
      final cat = (p['category'] ?? '').toString().toLowerCase();
      return name.contains(q) || cat.contains(q);
    }).toList();

    return Scaffold(
      backgroundColor: Colors.transparent,
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: GadekTheme.forestDark,
        foregroundColor: Colors.white,
        onPressed: () => _showProductForm(),
        icon: const Icon(Icons.add),
        label: const Text('Add Item'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              onChanged: (val) => setState(() => _searchQuery = val),
              decoration: InputDecoration(
                hintText: 'Search product or category...',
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
            child: _isLoading
                ? const Center(child: CircularProgressIndicator())
                : _errorMessage != null
                ? Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(_errorMessage!, textAlign: TextAlign.center),
                        const SizedBox(height: 12),
                        ElevatedButton(
                          onPressed: _loadProducts,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadProducts,
                    child: filtered.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 80),
                              Center(
                                child: Text(
                                  'No products found.',
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                            itemCount: filtered.length,
                            itemBuilder: (ctx, i) {
                              final item = filtered[i];
                              final qty =
                                  (item['quantity'] as num?)?.toInt() ?? 0;
                              final alert =
                                  (item['alert_level'] as num?)?.toInt() ?? 10;
                              final isLow = qty <= alert;
                              final price =
                                  (item['price'] as num?)?.toDouble() ?? 0;
                              final subCat = (item['sub_category'] ?? '')
                                  .toString()
                                  .trim();
                              final displayName = capitalizeFirstWord(
                                item['name'].toString(),
                              );
                              final imageUrl =
                                  item['image_url']?.toString() ?? '';

                              return Card(
                                margin: const EdgeInsets.only(bottom: 10),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  leading: ClipRRect(
                                    borderRadius: BorderRadius.circular(10),
                                    child: Container(
                                      width: 48,
                                      height: 48,
                                      color: Colors.grey.shade100,
                                      child: imageUrl.isNotEmpty
                                          ? Image.network(
                                              imageUrl,
                                              fit: BoxFit.cover,
                                              errorBuilder: (_, __, ___) =>
                                                  const Icon(
                                                    Icons.eco,
                                                    color: GadekTheme.mossGreen,
                                                  ),
                                            )
                                          : const Icon(
                                              Icons.eco,
                                              color: GadekTheme.mossGreen,
                                            ),
                                    ),
                                  ),
                                  title: Row(
                                    children: [
                                      Expanded(
                                        child: Text(
                                          displayName,
                                          style: const TextStyle(
                                            fontWeight: FontWeight.w900,
                                            fontSize: 14,
                                            color: GadekTheme.forestDark,
                                          ),
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                          horizontal: 8,
                                          vertical: 3,
                                        ),
                                        decoration: BoxDecoration(
                                          color: isLow
                                              ? Colors.red.shade50
                                              : Colors.green.shade50,
                                          borderRadius: BorderRadius.circular(
                                            12,
                                          ),
                                          border: Border.all(
                                            color: isLow
                                                ? Colors.red.shade300
                                                : Colors.green.shade300,
                                          ),
                                        ),
                                        child: Text(
                                          isLow ? 'LOW ALERT' : 'STABLE',
                                          style: TextStyle(
                                            fontSize: 9,
                                            fontWeight: FontWeight.w900,
                                            color: isLow
                                                ? Colors.red.shade800
                                                : Colors.green.shade900,
                                          ),
                                        ),
                                      ),
                                    ],
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 6),
                                    child: Wrap(
                                      spacing: 12,
                                      runSpacing: 4,
                                      children: [
                                        Text(
                                          '${item['category']} (${subCat.isEmpty ? 'Base' : capitalizeFirstWord(subCat)})',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.w600,
                                            color: GadekTheme.mossGreen,
                                          ),
                                        ),
                                        Text(
                                          'Stock: $qty',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                        Text(
                                          'RM ${_currency.format(price)}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      IconButton(
                                        tooltip: 'Edit',
                                        icon: Icon(
                                          Icons.edit_outlined,
                                          color: Colors.blue.shade700,
                                          size: 20,
                                        ),
                                        onPressed: () =>
                                            _showProductForm(existing: item),
                                      ),
                                      IconButton(
                                        tooltip: 'Delete',
                                        icon: Icon(
                                          Icons.delete_outline,
                                          color: Colors.red.shade700,
                                          size: 20,
                                        ),
                                        onPressed: () => _deleteProduct(
                                          item['id'] as int,
                                          displayName,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
          ),
        ],
      ),
    );
  }
}
