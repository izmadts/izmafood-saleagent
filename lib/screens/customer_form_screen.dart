import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../models/customer_model.dart';
import '../providers/customer_provider.dart';
import '../providers/locale_provider.dart';

class CustomerFormScreen extends StatefulWidget {
  final Customer? customer;

  const CustomerFormScreen({super.key, this.customer});

  @override
  State<CustomerFormScreen> createState() => _CustomerFormScreenState();
}

class _CustomerFormScreenState extends State<CustomerFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _name;
  late final TextEditingController _code;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  late final TextEditingController _mobile;
  late final TextEditingController _address;
  late final TextEditingController _city;
  late final TextEditingController _creditLimit;
  late final TextEditingController _creditDays;
  late final TextEditingController _notes;
  bool _isActive = true;
  int? _groupId;
  bool _submitting = false;
  String? _error;

  bool get _isEditing => widget.customer != null;

  @override
  void initState() {
    super.initState();
    final c = widget.customer;
    _name = TextEditingController(text: c?.name ?? '');
    _code = TextEditingController(text: c?.code ?? '');
    _email = TextEditingController(text: c?.email ?? '');
    _phone = TextEditingController(text: c?.phone ?? '');
    _mobile = TextEditingController(text: c?.mobile ?? '');
    _address = TextEditingController(text: c?.address ?? '');
    _city = TextEditingController(text: c?.city ?? '');
    _creditLimit = TextEditingController(text: c != null ? c.creditLimit.toString() : '0');
    _creditDays = TextEditingController(text: c != null ? c.creditDays.toString() : '0');
    _notes = TextEditingController(text: c?.notes ?? '');
    _isActive = c?.isActive ?? true;
    _groupId = c?.customerGroup?.id;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      context.read<CustomerProvider>().loadGroups();
    });
  }

  @override
  void dispose() {
    _name.dispose();
    _code.dispose();
    _email.dispose();
    _phone.dispose();
    _mobile.dispose();
    _address.dispose();
    _city.dispose();
    _creditLimit.dispose();
    _creditDays.dispose();
    _notes.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;

    setState(() {
      _submitting = true;
      _error = null;
    });

    final customerProvider = context.read<CustomerProvider>();
    final customer = Customer(
      id: widget.customer?.id ?? 0,
      code: _code.text.trim(),
      name: _name.text.trim(),
      email: _email.text.trim(),
      phone: _phone.text.trim(),
      mobile: _mobile.text.trim(),
      address: _address.text.trim(),
      city: _city.text.trim(),
      creditLimit: double.tryParse(_creditLimit.text) ?? 0,
      creditDays: int.tryParse(_creditDays.text) ?? 0,
      notes: _notes.text.trim(),
      isActive: _isActive,
    );

    final success = _isEditing
        ? await customerProvider.updateCustomer(widget.customer!.id, customer, customerGroupId: _groupId)
        : await customerProvider.createCustomer(customer, customerGroupId: _groupId);

    if (!mounted) return;
    setState(() => _submitting = false);

    if (success) {
      Navigator.pop(context, true);
    } else {
      setState(() => _error = customerProvider.error ?? context.read<LocaleProvider>().t('profile_save_failed'));
    }
  }

  @override
  Widget build(BuildContext context) {
    final groups = context.watch<CustomerProvider>().groups;
    final loc = context.watch<LocaleProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(_isEditing ? loc.t('customer_form_edit_title') : loc.t('customer_form_new_title'))),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            if (_error != null)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                margin: const EdgeInsets.only(bottom: 16),
                decoration: BoxDecoration(
                  color: Colors.red.shade50,
                  borderRadius: BorderRadius.circular(8),
                  border: Border.all(color: Colors.red.shade200),
                ),
                child: Text(_error!, style: TextStyle(color: Colors.red.shade700)),
              ),
            TextFormField(
              controller: _name,
              decoration: InputDecoration(labelText: loc.t('customer_form_name_label'), border: const OutlineInputBorder()),
              validator: (v) => (v == null || v.trim().isEmpty) ? loc.t('profile_name_required') : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _code,
              decoration: InputDecoration(
                labelText: loc.t('customer_form_code_label'),
                border: const OutlineInputBorder(),
              ),
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<int>(
              initialValue: _groupId,
              decoration: InputDecoration(labelText: loc.t('customer_form_group_label'), border: const OutlineInputBorder()),
              items: groups
                  .map((g) => DropdownMenuItem(value: g.id, child: Text(g.name)))
                  .toList(),
              onChanged: (value) => setState(() => _groupId = value),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _email,
              decoration: InputDecoration(labelText: loc.t('profile_email_label'), border: const OutlineInputBorder()),
              keyboardType: TextInputType.emailAddress,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _phone,
              decoration: InputDecoration(labelText: loc.t('profile_phone_label'), border: const OutlineInputBorder()),
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _mobile,
              decoration: InputDecoration(labelText: loc.t('customer_form_mobile_label'), border: const OutlineInputBorder()),
              keyboardType: TextInputType.phone,
              validator: (v) => (v == null || v.trim().isEmpty) ? loc.t('customer_form_mobile_required') : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _address,
              decoration: InputDecoration(labelText: loc.t('profile_address_label'), border: const OutlineInputBorder()),
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _city,
              decoration: InputDecoration(labelText: loc.t('profile_city_label'), border: const OutlineInputBorder()),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _creditLimit,
                    decoration: InputDecoration(labelText: loc.t('customer_form_credit_limit_label'), border: const OutlineInputBorder()),
                    keyboardType: TextInputType.number,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _creditDays,
                    decoration: InputDecoration(labelText: loc.t('customer_form_credit_days_label'), border: const OutlineInputBorder()),
                    keyboardType: TextInputType.number,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _notes,
              decoration: InputDecoration(labelText: loc.t('create_sale_notes_label'), border: const OutlineInputBorder()),
              maxLines: 2,
            ),
            const SizedBox(height: 12),
            // Once a customer exists only admin can stop/restart it (the
            // agent asks via "Not done > Stop this customer" in Aaj ka Kaam);
            // the server ignores is_active on edit.
            if (_isEditing)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: Icon(_isActive ? Icons.check_circle : Icons.person_off, color: _isActive ? Colors.green : Colors.grey),
                title: Text(loc.t(_isActive ? 'customer_status_active' : 'customer_status_inactive')),
                subtitle: Text(loc.t('customer_form_status_admin_only')),
              )
            else
              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: Text(loc.t('customer_form_active_label')),
                value: _isActive,
                onChanged: (v) => setState(() => _isActive = v),
              ),
            const SizedBox(height: 24),
            SizedBox(
              height: 52,
              child: ElevatedButton(
                onPressed: _submitting ? null : _submit,
                child: _submitting
                    ? const SizedBox(
                        height: 20,
                        width: 20,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                      )
                    : Text(_isEditing ? loc.t('common_save') : loc.t('customer_form_add_customer_button')),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
