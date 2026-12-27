import 'package:flutter/material.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../main.dart';
import '../theme/gadek_theme.dart';
import '../utils/text_formatters.dart';

class UserProfileScreen extends StatefulWidget {
  final bool isCustomerMode;
  final VoidCallback onToggleMode;
  final VoidCallback onLogout;

  const UserProfileScreen({
    super.key,
    required this.isCustomerMode,
    required this.onToggleMode,
    required this.onLogout,
  });

  @override
  State<UserProfileScreen> createState() => _UserProfileScreenState();
}

class _UserProfileScreenState extends State<UserProfileScreen> {
  final _nameCtrl = TextEditingController();
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final user = supabase.auth.currentUser;
    _nameCtrl.text =
        user?.userMetadata?['full_name']?.toString() ??
        user?.email?.split('@').first ??
        'Gadek User';
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    super.dispose();
  }

  Future<void> _saveProfile() async {
    final name = capitalizeFirstWord(_nameCtrl.text);
    if (name.isEmpty) return;

    setState(() => _saving = true);
    try {
      await supabase.auth.updateUser(UserAttributes(data: {'full_name': name}));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Profile updated successfully!')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            backgroundColor: Colors.red,
            content: Text('Update failed: $e'),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final user = supabase.auth.currentUser;
    final email = user?.email ?? 'Not signed in';
    final displayName = _nameCtrl.text.trim().isEmpty
        ? 'Gadek User'
        : _nameCtrl.text.trim();
    final initials = displayName.substring(0, 1).toUpperCase();

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                CircleAvatar(
                  radius: 36,
                  backgroundColor: GadekTheme.forestDark,
                  child: Text(
                    initials,
                    style: const TextStyle(
                      color: GadekTheme.limeAccent,
                      fontSize: 28,
                      fontWeight: FontWeight.w900,
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  displayName,
                  style: const TextStyle(
                    fontSize: 18,
                    fontWeight: FontWeight.w900,
                    color: GadekTheme.forestDark,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  email,
                  style: const TextStyle(color: Colors.grey, fontSize: 13),
                ),
                const SizedBox(height: 8),
                Chip(
                  label: Text(
                    widget.isCustomerMode
                        ? 'Customer Shop Mode'
                        : 'Staff / Admin Mode',
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 11,
                    ),
                  ),
                  backgroundColor: widget.isCustomerMode
                      ? GadekTheme.mossGreen
                      : GadekTheme.forestDark,
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Edit Profile',
                  style: TextStyle(
                    fontWeight: FontWeight.w900,
                    fontSize: 15,
                    color: GadekTheme.forestDark,
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: _nameCtrl,
                  textCapitalization: TextCapitalization.words,
                  inputFormatters: [FirstLetterCapitalizer()],
                  decoration: const InputDecoration(
                    labelText: 'Display Name',
                    prefixIcon: Icon(Icons.person_outline),
                  ),
                ),
                const SizedBox(height: 12),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _saving ? null : _saveProfile,
                    icon: _saving
                        ? const SizedBox(
                            height: 16,
                            width: 16,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: Colors.white,
                            ),
                          )
                        : const Icon(Icons.save_outlined),
                    label: const Text('SAVE PROFILE'),
                  ),
                ),
              ],
            ),
          ),
        ),
        const SizedBox(height: 12),
        Card(
          child: ListTile(
            leading: Icon(
              widget.isCustomerMode
                  ? Icons.admin_panel_settings
                  : Icons.storefront,
              color: GadekTheme.mossGreen,
            ),
            title: Text(
              widget.isCustomerMode
                  ? 'Switch to Staff / Organization Mode'
                  : 'Switch to Customer Shop Mode',
              style: const TextStyle(fontWeight: FontWeight.bold),
            ),
            subtitle: Text(
              widget.isCustomerMode
                  ? 'Access Dashboard, Inventory, Bundles & Expenses'
                  : 'Browse catalog, cart, checkout & order history',
              style: const TextStyle(fontSize: 12),
            ),
            onTap: widget.onToggleMode,
          ),
        ),
        const SizedBox(height: 8),
        Card(
          child: ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: const Text(
              'Logout',
              style: TextStyle(color: Colors.red, fontWeight: FontWeight.bold),
            ),
            onTap: widget.onLogout,
          ),
        ),
      ],
    );
  }
}
