import 'dart:typed_data';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main.dart';
import '../theme/gadek_theme.dart';
import '../utils/text_formatters.dart';

class BundlesScreen extends StatefulWidget {
  const BundlesScreen({super.key});

  @override
  State<BundlesScreen> createState() => _BundlesScreenState();
}

class _BundlesScreenState extends State<BundlesScreen> {
  bool _isLoading = true;
  List<Map<String, dynamic>> _bundles = [];
  List<Map<String, dynamic>> _singleProducts = [];
  final _currency = NumberFormat('#,##0.00', 'en_MY');

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      final bundlesRes = await supabase
          .from('products')
          .select()
          .eq('is_set', true)
          .order('id', ascending: false);

      final singlesRes = await supabase
          .from('products')
          .select('id, name, category, price, quantity')
          .eq('is_set', false)
          .order('name', ascending: true);

      if (!mounted) return;
      setState(() {
        _bundles = List<Map<String, dynamic>>.from(bundlesRes);
        _singleProducts = List<Map<String, dynamic>>.from(singlesRes);
      });
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Failed to load bundles: $e')));
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<String?> _uploadBundleImage(
    Uint8List bytes,
    String originalName,
  ) async {
    final ext = originalName.contains('.')
        ? originalName.split('.').last.toLowerCase()
        : 'jpg';
    final fileName = 'bundle_${DateTime.now().millisecondsSinceEpoch}.$ext';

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

  Future<void> _deleteBundle(int id, String name) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Bundle'),
        content: Text('Delete "$name" permanently?'),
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
      await supabase.from('product_sets').delete().eq('set_product_id', id);
      await supabase.from('products').delete().eq('id', id);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Deleted "$name"')));
      _loadData();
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

  Future<void> _showBundleForm({Map<String, dynamic>? existing}) async {
    final isEdit = existing != null;
    final formKey = GlobalKey<FormState>();

    final nameCtrl = TextEditingController(
      text: existing != null
          ? capitalizeFirstWord(existing['name']?.toString() ?? '')
          : '',
    );
    final priceCtrl = TextEditingController(
      text: existing != null
          ? ((existing['price'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)
          : '',
    );

    // Selected component product IDs -> quantity_needed in bundle
    final Map<int, int> selectedItems = {};
    if (isEdit) {
      try {
        final links = await supabase
            .from('product_sets')
            .select('component_product_id, quantity_needed')
            .eq('set_product_id', existing['id']);
        for (final row in links) {
          final compId = (row['component_product_id'] as num?)?.toInt();
          final qty = (row['quantity_needed'] as num?)?.toInt() ?? 1;
          if (compId != null) selectedItems[compId] = qty;
        }
      } catch (e) {
        debugPrint('Failed to load bundle links: $e');
      }
    }

    String? existingImageUrl = existing?['image_url']?.toString();
    Uint8List? pickedImageBytes;
    String? pickedImageName;
    bool isSaving = false;
    String? modalError;

    if (!mounted) return;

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
                            isEdit
                                ? 'Edit Combo Bundle'
                                : 'Create Combo Bundle',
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

                      // Bundle Photo Picker
                      Row(
                        children: [
                          Container(
                            width: 72,
                            height: 72,
                            decoration: BoxDecoration(
                              color: Colors.orange.shade50,
                              borderRadius: BorderRadius.circular(14),
                              border: Border.all(color: Colors.orange.shade200),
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
                                      Icons.layers,
                                      color: Colors.orange,
                                      size: 32,
                                    ),
                                  )
                                : const Icon(
                                    Icons.add_photo_alternate_outlined,
                                    color: Colors.orange,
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
                                        modalError = null;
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
                                        : 'Add Bundle Photo',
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

                      // Bundle Name
                      TextFormField(
                        controller: nameCtrl,
                        textCapitalization: TextCapitalization.words,
                        inputFormatters: [FirstLetterCapitalizer()],
                        decoration: const InputDecoration(
                          labelText: 'Bundle Name',
                          hintText: 'e.g. Peace Lily Potted Plant',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Enter a bundle name'
                            : null,
                      ),
                      const SizedBox(height: 12),

                      // Combo Price
                      TextFormField(
                        controller: priceCtrl,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'Combo Price (RM)',
                        ),
                        validator: (v) {
                          final parsed = double.tryParse(v ?? '');
                          if (parsed == null || parsed <= 0) {
                            return 'Enter a valid price > 0';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),

                      // Component Items Picker
                      const Text(
                        'Included Items',
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 14,
                          color: GadekTheme.forestDark,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Container(
                        constraints: const BoxConstraints(maxHeight: 200),
                        decoration: BoxDecoration(
                          border: Border.all(color: Colors.grey.shade300),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: _singleProducts.isEmpty
                            ? const Padding(
                                padding: EdgeInsets.all(16),
                                child: Text(
                                  'No standalone products found in Stock.',
                                  style: TextStyle(color: Colors.grey),
                                ),
                              )
                            : ListView.builder(
                                shrinkWrap: true,
                                itemCount: _singleProducts.length,
                                itemBuilder: (_, idx) {
                                  final p = _singleProducts[idx];
                                  final pid = (p['id'] as num).toInt();
                                  final isChecked = selectedItems.containsKey(
                                    pid,
                                  );
                                  final qty = selectedItems[pid] ?? 1;

                                  return CheckboxListTile(
                                    dense: true,
                                    value: isChecked,
                                    activeColor: GadekTheme.forestDark,
                                    title: Text(
                                      capitalizeFirstWord(
                                        (p['name'] ?? '').toString(),
                                      ),
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w700,
                                        fontSize: 13,
                                      ),
                                    ),
                                    subtitle: Text(
                                      '${p['category']} • Stock: ${p['quantity']}',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                    secondary: isChecked
                                        ? Row(
                                            mainAxisSize: MainAxisSize.min,
                                            children: [
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.remove_circle_outline,
                                                  size: 20,
                                                ),
                                                onPressed: () {
                                                  setModalState(() {
                                                    if (qty > 1) {
                                                      selectedItems[pid] =
                                                          qty - 1;
                                                    }
                                                  });
                                                },
                                              ),
                                              Text(
                                                '$qty',
                                                style: const TextStyle(
                                                  fontWeight: FontWeight.bold,
                                                ),
                                              ),
                                              IconButton(
                                                icon: const Icon(
                                                  Icons.add_circle_outline,
                                                  size: 20,
                                                ),
                                                onPressed: () {
                                                  setModalState(() {
                                                    selectedItems[pid] =
                                                        qty + 1;
                                                  });
                                                },
                                              ),
                                            ],
                                          )
                                        : null,
                                    onChanged: (checked) {
                                      setModalState(() {
                                        if (checked == true) {
                                          selectedItems[pid] = 1;
                                        } else {
                                          selectedItems.remove(pid);
                                        }
                                        modalError = null;
                                      });
                                    },
                                  );
                                },
                              ),
                      ),
                      const SizedBox(height: 16),

                      // Inline Error Banner (visible inside modal)
                      if (modalError != null)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(10),
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.red.shade50,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: Colors.red.shade200),
                          ),
                          child: Text(
                            modalError!,
                            style: TextStyle(
                              color: Colors.red.shade900,
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),

                      // Save Button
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
                                  if (selectedItems.isEmpty) {
                                    setModalState(() {
                                      modalError = 'Select at least 1 item for the bundle.';
                                    });
                                    return;
                                  }

                                  setModalState(() {
                                    isSaving = true;
                                    modalError = null;
                                  });

                                  try {
                                    String? finalImageUrl = existingImageUrl;
                                    if (pickedImageBytes != null &&
                                        pickedImageName != null) {
                                      finalImageUrl = await _uploadBundleImage(
                                        pickedImageBytes!,
                                        pickedImageName!,
                                      );
                                    }

                                    final payload = {
                                      'name': capitalizeFirstWord(
                                        nameCtrl.text,
                                      ),
                                      'category': 'Bundle',
                                      'price': double.parse(
                                        priceCtrl.text.trim(),
                                      ),
                                      'is_set': true,
                                      'quantity': 0,
                                      'image_url': finalImageUrl,
                                    };

                                    int setId;
                                    if (isEdit) {
                                      setId = (existing['id'] as num).toInt();
                                      await supabase
                                          .from('products')
                                          .update(payload)
                                          .eq('id', setId);
                                      await supabase
                                          .from('product_sets')
                                          .delete()
                                          .eq('set_product_id', setId);
                                    } else {
                                      final inserted = await supabase
                                          .from('products')
                                          .insert(payload)
                                          .select('id')
                                          .single();
                                      setId = (inserted['id'] as num).toInt();
                                    }

                                    final linkRows = selectedItems.entries
                                        .map(
                                          (e) => {
                                            'set_product_id': setId,
                                            'component_product_id': e.key,
                                            'quantity_needed': e.value,
                                          },
                                        )
                                        .toList();
                                    await supabase
                                        .from('product_sets')
                                        .insert(linkRows);

                                    if (!ctx.mounted) return;
                                    Navigator.pop(ctx);
                                    _loadData();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      SnackBar(
                                        content: Text(
                                          isEdit
                                              ? 'Bundle updated!'
                                              : 'Bundle saved!',
                                        ),
                                      ),
                                    );
                                  } catch (e) {
                                    debugPrint('Bundle save error: $e');
                                    setModalState(() {
                                      isSaving = false;
                                      modalError = 'Save failed: $e';
                                    });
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
                                  isEdit
                                      ? 'APPLY BUNDLE UPDATES'
                                      : 'SAVE BUNDLE SET',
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
    return Scaffold(
      appBar: AppBar(
        title: const Text(
          'Bundles / Set Creator',
          style: TextStyle(fontWeight: FontWeight.bold),
        ),
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: GadekTheme.forestDark,
        foregroundColor: Colors.white,
        onPressed: () => _showBundleForm(),
        icon: const Icon(Icons.add),
        label: const Text('New Bundle'),
      ),
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : RefreshIndicator(
              onRefresh: _loadData,
              child: _bundles.isEmpty
                  ? ListView(
                      children: const [
                        SizedBox(height: 80),
                        Center(
                          child: Text(
                            'No combo bundles created yet.',
                            style: TextStyle(color: Colors.grey),
                          ),
                        ),
                      ],
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 88),
                      itemCount: _bundles.length,
                      itemBuilder: (ctx, i) {
                        final b = _bundles[i];
                        final id = (b['id'] as num).toInt();
                        final name = capitalizeFirstWord(
                          (b['name'] ?? '').toString(),
                        );
                        final price = (b['price'] as num?)?.toDouble() ?? 0;
                        final imageUrl = (b['image_url'] ?? '').toString();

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
                                color: Colors.orange.shade50,
                                child: imageUrl.isNotEmpty
                                    ? Image.network(
                                        imageUrl,
                                        fit: BoxFit.cover,
                                        errorBuilder: (_, __, ___) =>
                                            const Icon(
                                              Icons.layers,
                                              color: Colors.orange,
                                            ),
                                      )
                                    : const Icon(
                                        Icons.layers,
                                        color: Colors.orange,
                                      ),
                              ),
                            ),
                            title: Text(
                              name,
                              style: const TextStyle(
                                fontWeight: FontWeight.w900,
                                fontSize: 14,
                                color: GadekTheme.forestDark,
                              ),
                            ),
                            subtitle: Text(
                              'Combo Price: RM ${_currency.format(price)}',
                              style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: GadekTheme.mossGreen,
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
                                  onPressed: () => _showBundleForm(existing: b),
                                ),
                                IconButton(
                                  tooltip: 'Delete',
                                  icon: Icon(
                                    Icons.delete_outline,
                                    color: Colors.red.shade700,
                                    size: 20,
                                  ),
                                  onPressed: () => _deleteBundle(id, name),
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
