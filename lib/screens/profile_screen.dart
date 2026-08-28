import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../providers/auth_provider.dart';
import '../providers/locale_provider.dart';
import '../widgets/app_drawer.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  late final TextEditingController _address;
  late final TextEditingController _city;
  late final TextEditingController _whatsapp;
  bool _editMode = false;
  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    final agent = context.read<AuthProvider>().agent;
    _name = TextEditingController(text: agent?.name ?? '');
    _email = TextEditingController(text: agent?.email ?? '');
    _phone = TextEditingController(text: agent?.phone ?? '');
    _address = TextEditingController(text: agent?.address ?? '');
    _city = TextEditingController(text: agent?.city ?? '');
    _whatsapp = TextEditingController(text: agent?.whatsappNumber ?? '');
  }

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _address.dispose();
    _city.dispose();
    _whatsapp.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _submitting = true);

    final authProvider = context.read<AuthProvider>();
    final success = await authProvider.updateProfile({
      'name': _name.text.trim(),
      'email': _email.text.trim(),
      'phone': _phone.text.trim(),
      'address': _address.text.trim(),
      'city': _city.text.trim(),
      'whatsapp_number': _whatsapp.text.trim(),
    });

    if (!mounted) return;
    setState(() {
      _submitting = false;
      if (success) _editMode = false;
    });

    final loc = context.read<LocaleProvider>();
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(success ? loc.t('profile_saved') : (authProvider.error ?? loc.t('profile_save_failed')))),
    );
  }

  Future<void> _showChangePasswordDialog() async {
    final loc = context.read<LocaleProvider>();
    final currentController = TextEditingController();
    final newController = TextEditingController();
    final confirmController = TextEditingController();
    String? dialogError;

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, setDialogState) => AlertDialog(
          title: Text(loc.t('profile_change_password_title')),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: currentController,
                obscureText: true,
                decoration: InputDecoration(labelText: loc.t('profile_current_password'), border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: newController,
                obscureText: true,
                decoration: InputDecoration(labelText: loc.t('profile_new_password'), border: const OutlineInputBorder()),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmController,
                obscureText: true,
                decoration: InputDecoration(labelText: loc.t('profile_confirm_new_password'), border: const OutlineInputBorder()),
              ),
              if (dialogError != null) ...[
                const SizedBox(height: 8),
                Text(dialogError!, style: const TextStyle(color: Colors.red, fontSize: 12)),
              ],
            ],
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(dialogContext), child: Text(loc.t('common_cancel'))),
            ElevatedButton(
              onPressed: () async {
                if (newController.text.length < 8) {
                  setDialogState(() => dialogError = loc.t('profile_password_too_short'));
                  return;
                }
                if (newController.text != confirmController.text) {
                  setDialogState(() => dialogError = loc.t('profile_password_mismatch'));
                  return;
                }
                final authProvider = context.read<AuthProvider>();
                final scaffoldMessenger = ScaffoldMessenger.of(context);
                final success = await authProvider.changePassword(
                  currentPassword: currentController.text,
                  password: newController.text,
                  passwordConfirmation: confirmController.text,
                );
                if (success) {
                  if (dialogContext.mounted) Navigator.pop(dialogContext);
                  scaffoldMessenger.showSnackBar(SnackBar(content: Text(loc.t('profile_password_changed'))));
                } else {
                  setDialogState(() => dialogError = authProvider.error);
                }
              },
              child: Text(loc.t('profile_change_button')),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final authProvider = context.watch<AuthProvider>();
    final loc = context.watch<LocaleProvider>();
    final agent = authProvider.agent;

    return Scaffold(
      appBar: AppBar(
        title: Text(loc.t('profile_title')),
        actions: [
          IconButton(
            icon: Icon(_editMode ? Icons.close : Icons.edit),
            onPressed: () => setState(() => _editMode = !_editMode),
          ),
        ],
      ),
      drawer: const AppDrawer(currentRoute: '/profile'),
      body: agent == null
          ? const Center(child: CircularProgressIndicator())
          : Form(
              key: _formKey,
              child: ListView(
                padding: const EdgeInsets.all(16),
                children: [
                  Center(
                    child: CircleAvatar(
                      radius: 40,
                      backgroundColor: Colors.blue.shade700,
                      child: Text(
                        agent.name.isNotEmpty ? agent.name[0].toUpperCase() : '?',
                        style: const TextStyle(color: Colors.white, fontSize: 32),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),
                  TextFormField(
                    controller: _name,
                    enabled: _editMode,
                    decoration: InputDecoration(labelText: loc.t('profile_name_label'), border: const OutlineInputBorder()),
                    validator: (v) => (v == null || v.trim().isEmpty) ? loc.t('profile_name_required') : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _email,
                    enabled: _editMode,
                    decoration: InputDecoration(labelText: loc.t('profile_email_label'), border: const OutlineInputBorder()),
                    validator: (v) => (v == null || !v.contains('@')) ? loc.t('login_email_invalid') : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phone,
                    enabled: _editMode,
                    decoration: InputDecoration(labelText: loc.t('profile_phone_label'), border: const OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _whatsapp,
                    enabled: _editMode,
                    decoration: InputDecoration(labelText: loc.t('profile_whatsapp_label'), border: const OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _city,
                    enabled: _editMode,
                    decoration: InputDecoration(labelText: loc.t('profile_city_label'), border: const OutlineInputBorder()),
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _address,
                    enabled: _editMode,
                    decoration: InputDecoration(labelText: loc.t('profile_address_label'), border: const OutlineInputBorder()),
                    maxLines: 2,
                  ),
                  const SizedBox(height: 24),
                  if (_editMode)
                    SizedBox(
                      height: 52,
                      child: ElevatedButton(
                        onPressed: _submitting ? null : _save,
                        child: _submitting
                            ? const SizedBox(
                                height: 20,
                                width: 20,
                                child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                              )
                            : Text(loc.t('common_save')),
                      ),
                    ),
                  const SizedBox(height: 12),
                  OutlinedButton.icon(
                    onPressed: _showChangePasswordDialog,
                    icon: const Icon(Icons.lock_outline),
                    label: Text(loc.t('profile_change_password_button')),
                  ),
                  const SizedBox(height: 24),
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('${loc.t('profile_cash_commission_rate')}: ${agent.commissionRateCash}%'),
                          const SizedBox(height: 4),
                          Text('${loc.t('profile_credit_commission_rate')}: ${agent.commissionRateCredit}%'),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
    );
  }
}
