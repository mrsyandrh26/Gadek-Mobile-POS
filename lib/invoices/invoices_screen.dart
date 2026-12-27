import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:intl/intl.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../main.dart';
import '../theme/gadek_theme.dart';

class InvoicesScreen extends StatefulWidget {
  const InvoicesScreen({super.key});

  @override
  State<InvoicesScreen> createState() => _InvoicesScreenState();
}

class _InvoicesScreenState extends State<InvoicesScreen> {
  bool _isLoading = true;
  String? _errorMessage;
  String _searchQuery = '';

  List<Map<String, dynamic>> _invoices = [];

  final List<String> _categories = const [
    'Plant',
    'Soil',
    'Stone',
    'Pot',
    'Tools',
    'General',
  ];

  @override
  void initState() {
    super.initState();
    _loadInvoices();
  }

  Future<void> _loadInvoices() async {
    setState(() {
      _isLoading = true;
      _errorMessage = null;
    });

    try {
      final res = await supabase
          .from('invoices')
          .select()
          .order('id', ascending: false);

      if (!mounted) return;
      setState(() {
        _invoices = List<Map<String, dynamic>>.from(res);
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _errorMessage = 'Failed to load invoices: $e');
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  Future<void> _openFilePath(String filePath) async {
    final publicUrl = supabase.storage.from('invoices').getPublicUrl(filePath);
    final uri = Uri.tryParse(publicUrl);
    if (uri == null) return;

    if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          backgroundColor: Colors.red,
          content: Text('Could not open invoice file.'),
        ),
      );
    }
  }

  Future<void> _deleteInvoice(Map<String, dynamic> inv) async {
    final id = (inv['id'] as num).toInt();
    final title = (inv['supplier_name'] ?? 'Invoice #$id').toString();

    final confirm = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Invoice'),
        content: Text('Remove "$title" permanently from the vault?'),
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
      final filePath = inv['file_path']?.toString();
      if (filePath != null && filePath.isNotEmpty) {
        await supabase.storage.from('invoices').remove([filePath]);
      }

      await supabase.from('invoices').delete().eq('id', id);

      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Deleted "$title"')));
      _loadInvoices();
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

  void _showUploadSheet() {
    final formKey = GlobalKey<FormState>();
    final supplierCtrl = TextEditingController();
    final invoiceNoCtrl = TextEditingController();
    String selectedCategory = _categories.first;

    PlatformFile? pickedFile;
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
                          const Text(
                            'Upload Supplier Invoice',
                            style: TextStyle(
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

                      TextFormField(
                        controller: supplierCtrl,
                        textCapitalization: TextCapitalization.words,
                        decoration: const InputDecoration(
                          labelText: 'Supplier Name',
                          hintText: 'e.g. Green Valley Nursery Sdn Bhd',
                        ),
                        validator: (v) => (v == null || v.trim().isEmpty)
                            ? 'Enter supplier name'
                            : null,
                      ),
                      const SizedBox(height: 12),

                      Row(
                        children: [
                          Expanded(
                            child: TextFormField(
                              controller: invoiceNoCtrl,
                              decoration: const InputDecoration(
                                labelText: 'Invoice #',
                                hintText: 'INV-2026-001',
                              ),
                              validator: (v) => (v == null || v.trim().isEmpty)
                                  ? 'Required'
                                  : null,
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: DropdownButtonFormField<String>(
                              value: selectedCategory,
                              decoration: const InputDecoration(
                                labelText: 'Category Type',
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
                        ],
                      ),
                      const SizedBox(height: 14),

                      OutlinedButton.icon(
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(double.infinity, 48),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                        ),
                        onPressed: () async {
                          final result = await FilePicker.platform.pickFiles(
                            type: FileType.custom,
                            allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg'],
                            withData: true,
                          );
                          if (result != null && result.files.isNotEmpty) {
                            setModalState(() {
                              pickedFile = result.files.first;
                            });
                          }
                        },
                        icon: const Icon(Icons.attach_file),
                        label: Text(
                          pickedFile == null
                              ? 'Attach PDF / Image (Required)'
                              : pickedFile!.name,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      const SizedBox(height: 20),

                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: isSaving
                              ? null
                              : () async {
                                  if (!formKey.currentState!.validate()) return;
                                  if (pickedFile == null ||
                                      pickedFile!.bytes == null) {
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Please attach an invoice PDF or image.',
                                        ),
                                      ),
                                    );
                                    return;
                                  }

                                  setModalState(() => isSaving = true);

                                  try {
                                    final safeName = pickedFile!.name
                                        .replaceAll(
                                          RegExp(r'[^a-zA-Z0-9._-]'),
                                          '_',
                                        );
                                    final path =
                                        '${DateTime.now().millisecondsSinceEpoch}_$safeName';

                                    await supabase.storage
                                        .from('invoices')
                                        .uploadBinary(
                                          path,
                                          pickedFile!.bytes!,
                                          fileOptions: const FileOptions(
                                            upsert: false,
                                          ),
                                        );

                                    await supabase.from('invoices').insert({
                                      'supplier_name': supplierCtrl.text.trim(),
                                      'invoice_number': invoiceNoCtrl.text
                                          .trim()
                                          .toUpperCase(),
                                      'category_type': selectedCategory,
                                      'file_path': path,
                                    });

                                    if (!ctx.mounted) return;
                                    Navigator.pop(ctx);
                                    _loadInvoices();
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Invoice uploaded to vault!',
                                        ),
                                      ),
                                    );
                                  } catch (e) {
                                    setModalState(() => isSaving = false);
                                    if (!ctx.mounted) return;
                                    ScaffoldMessenger.of(ctx).showSnackBar(
                                      SnackBar(
                                        backgroundColor: Colors.red,
                                        content: Text('Upload failed: $e'),
                                      ),
                                    );
                                  }
                                },
                          icon: isSaving
                              ? const SizedBox(
                                  height: 18,
                                  width: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                    color: Colors.white,
                                  ),
                                )
                              : const Icon(Icons.cloud_upload_outlined),
                          label: const Text('UPLOAD TO VAULT'),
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
    final filtered = _invoices.where((inv) {
      final q = _searchQuery.toLowerCase();
      final supplier = (inv['supplier_name'] ?? '').toString().toLowerCase();
      final invNo = (inv['invoice_number'] ?? '').toString().toLowerCase();
      final cat = (inv['category_type'] ?? '').toString().toLowerCase();
      return supplier.contains(q) || invNo.contains(q) || cat.contains(q);
    }).toList();

    return Scaffold(
      appBar: AppBar(title: const Text('Supplier Invoice Vault')),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: GadekTheme.forestDark,
        foregroundColor: Colors.white,
        onPressed: _showUploadSheet,
        icon: const Icon(Icons.upload_file),
        label: const Text('Upload'),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _searchQuery = v),
              decoration: InputDecoration(
                hintText: 'Search supplier, invoice #, or category...',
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
                          onPressed: _loadInvoices,
                          child: const Text('Retry'),
                        ),
                      ],
                    ),
                  )
                : RefreshIndicator(
                    onRefresh: _loadInvoices,
                    child: filtered.isEmpty
                        ? ListView(
                            children: const [
                              SizedBox(height: 80),
                              Center(
                                child: Text(
                                  'No supplier invoices uploaded yet.',
                                  style: TextStyle(color: Colors.grey),
                                ),
                              ),
                            ],
                          )
                        : ListView.builder(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 88),
                            itemCount: filtered.length,
                            itemBuilder: (ctx, i) {
                              final inv = filtered[i];
                              final filePath = (inv['file_path'] ?? '')
                                  .toString();
                              final cat = (inv['category_type'] ?? 'General')
                                  .toString();
                              final rawDate = inv['uploaded_at']?.toString();
                              final parsedDate = rawDate != null
                                  ? DateTime.tryParse(rawDate)?.toLocal()
                                  : null;
                              final dateText = parsedDate != null
                                  ? DateFormat('dd MMM yyyy, hh:mm a')
                                        .format(parsedDate)
                                  : '-';

                              return Card(
                                margin: const EdgeInsets.only(bottom: 10),
                                child: ListTile(
                                  contentPadding: const EdgeInsets.symmetric(
                                    horizontal: 14,
                                    vertical: 8,
                                  ),
                                  leading: Container(
                                    padding: const EdgeInsets.all(10),
                                    decoration: BoxDecoration(
                                      color: GadekTheme.limeAccent.withValues(
                                        alpha: 0.4,
                                      ),
                                      borderRadius: BorderRadius.circular(12),
                                    ),
                                    child: const Icon(
                                      Icons.description_outlined,
                                      color: GadekTheme.forestDark,
                                    ),
                                  ),
                                  title: Text(
                                    (inv['supplier_name'] ?? 'Supplier')
                                        .toString(),
                                    style: const TextStyle(
                                      fontWeight: FontWeight.w900,
                                      fontSize: 14,
                                      color: GadekTheme.forestDark,
                                    ),
                                  ),
                                  subtitle: Padding(
                                    padding: const EdgeInsets.only(top: 4),
                                    child: Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          '${inv['invoice_number'] ?? '-'} • $cat',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            fontWeight: FontWeight.bold,
                                            color: GadekTheme.mossGreen,
                                          ),
                                        ),
                                        Text(
                                          'Uploaded: $dateText',
                                          style: const TextStyle(
                                            fontSize: 11,
                                            color: Colors.grey,
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  trailing: Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      if (filePath.isNotEmpty)
                                        IconButton(
                                          tooltip: 'Open File',
                                          icon: const Icon(
                                            Icons.open_in_new,
                                            color: GadekTheme.mossGreen,
                                          ),
                                          onPressed: () =>
                                              _openFilePath(filePath),
                                        ),
                                      IconButton(
                                        tooltip: 'Delete',
                                        icon: Icon(
                                          Icons.delete_outline,
                                          color: Colors.red.shade700,
                                        ),
                                        onPressed: () => _deleteInvoice(inv),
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
