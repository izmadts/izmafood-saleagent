import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

import '../providers/auth_provider.dart';
import '../providers/locale_provider.dart';
import '../services/api_service.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _formKey = GlobalKey<FormState>();
  int _step = 0;

  // Personal info
  final _name = TextEditingController();
  final _guardianName = TextEditingController();
  final _cnic = TextEditingController();
  final _phone = TextEditingController();
  final _whatsapp = TextEditingController();
  final _email = TextEditingController();
  final _city = TextEditingController();
  final _address = TextEditingController();

  // Documents
  _PickedImage? _cnicFront;
  _PickedImage? _cnicBack;
  _PickedImage? _personalPhoto;
  String? _documentsError;

  // Payout
  String _payoutAccountType = 'bank';
  final _payoutTitle = TextEditingController();
  final _payoutNumber = TextEditingController();
  final _payoutProvider = TextEditingController();

  // Reference (optional)
  final _referenceName = TextEditingController();
  final _referencePhone = TextEditingController();
  final _referenceAddress = TextEditingController();

  // Security
  final _password = TextEditingController();
  final _passwordConfirmation = TextEditingController();
  bool _obscurePassword = true;
  bool _obscureConfirm = true;
  bool _policyAccepted = false;

  final _picker = ImagePicker();

  @override
  void dispose() {
    _name.dispose();
    _guardianName.dispose();
    _cnic.dispose();
    _phone.dispose();
    _whatsapp.dispose();
    _email.dispose();
    _city.dispose();
    _address.dispose();
    _payoutTitle.dispose();
    _payoutNumber.dispose();
    _payoutProvider.dispose();
    _referenceName.dispose();
    _referencePhone.dispose();
    _referenceAddress.dispose();
    _password.dispose();
    _passwordConfirmation.dispose();
    super.dispose();
  }

  bool _validateStep(int step) {
    switch (step) {
      case 0:
        return _name.text.trim().isNotEmpty &&
            _cnic.text.replaceAll('-', '').length == 13 &&
            _phone.text.trim().isNotEmpty &&
            _email.text.trim().contains('@') &&
            _city.text.trim().isNotEmpty &&
            _address.text.trim().isNotEmpty;
      case 1:
        return _cnicFront != null && _cnicBack != null && _personalPhoto != null;
      case 2:
        return _payoutTitle.text.trim().isNotEmpty &&
            _payoutNumber.text.trim().isNotEmpty &&
            _payoutProvider.text.trim().isNotEmpty;
      default:
        return true;
    }
  }

  void _next() {
    final loc = context.read<LocaleProvider>();
    if (_step == 1) {
      setState(() {
        _documentsError = _validateStep(1) ? null : loc.t('register_all_images_required');
      });
      if (_documentsError != null) return;
    } else {
      // Steps built with Form fields validate themselves; nudge the user if
      // required fields are still empty before letting them continue.
      if (!_validateStep(_step)) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(loc.t('register_fill_required_fields'))),
        );
        return;
      }
    }
    if (_step < 3) {
      setState(() => _step += 1);
    } else {
      _submit();
    }
  }

  void _back() {
    if (_step == 0) {
      Navigator.of(context).pop();
    } else {
      setState(() => _step -= 1);
    }
  }

  Future<void> _pickImage(_ImageSlot slot) async {
    final loc = context.read<LocaleProvider>();
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(16)),
      ),
      builder: (sheetContext) => SafeArea(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 4),
              child: Align(
                alignment: Alignment.centerRight,
                child: Text(loc.t('register_choose_image_source'), style: const TextStyle(fontWeight: FontWeight.bold)),
              ),
            ),
            ListTile(
              leading: const Icon(Icons.camera_alt, color: Colors.blue),
              title: Text(loc.t('register_scan_camera')),
              onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
            ),
            ListTile(
              leading: const Icon(Icons.photo_library, color: Colors.blue),
              title: Text(loc.t('register_upload_gallery')),
              onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
            ),
          ],
        ),
      ),
    );
    if (source == null) return;

    // Unguarded, a denied camera permission, a phone with no camera app, or
    // the picker being killed by the OS on a low-memory device threw here and
    // the agent saw the tile simply do nothing.
    XFile? picked;
    try {
      picked = await _picker.pickImage(
        source: source,
        imageQuality: 82,
        maxWidth: 1600,
      );
    } on PlatformException catch (e) {
      if (!mounted) return;
      final denied = e.code == 'camera_access_denied' || e.code == 'photo_access_denied';
      _showSnack(denied ? loc.t('register_camera_denied') : loc.t('register_picker_failed'));
      return;
    } catch (_) {
      if (!mounted) return;
      _showSnack(loc.t('register_picker_failed'));
      return;
    }
    if (picked == null) return;

    final Uint8List bytes;
    try {
      bytes = await picked.readAsBytes();
    } catch (_) {
      if (!mounted) return;
      _showSnack(loc.t('register_picker_failed'));
      return;
    }
    if (bytes.lengthInBytes > 2 * 1024 * 1024) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.t('register_image_too_large'))),
      );
      return;
    }

    final image = _PickedImage(bytes: bytes, filename: picked.name);
    setState(() {
      switch (slot) {
        case _ImageSlot.cnicFront:
          _cnicFront = image;
        case _ImageSlot.cnicBack:
          _cnicBack = image;
        case _ImageSlot.personalPhoto:
          _personalPhoto = image;
      }
      if (_cnicFront != null && _cnicBack != null && _personalPhoto != null) {
        _documentsError = null;
      }
    });
  }

  Future<void> _submit() async {
    final loc = context.read<LocaleProvider>();
    if (!(_formKey.currentState?.validate() ?? false)) return;
    if (_cnicFront == null || _cnicBack == null || _personalPhoto == null) {
      setState(() => _step = 1);
      return;
    }
    if (!_policyAccepted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.t('register_accept_policy'))),
      );
      return;
    }
    if (_password.text != _passwordConfirmation.text) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(loc.t('profile_password_mismatch'))),
      );
      return;
    }

    final authProvider = context.read<AuthProvider>();
    authProvider.clearError();

    final fields = <String, String>{
      'name': _name.text.trim(),
      if (_guardianName.text.trim().isNotEmpty) 'guardian_name': _guardianName.text.trim(),
      'email': _email.text.trim(),
      'phone_number': _phone.text.trim(),
      if (_whatsapp.text.trim().isNotEmpty) 'whatsapp_number': _whatsapp.text.trim(),
      'address': _address.text.trim(),
      'city': _city.text.trim(),
      'cnic': _cnic.text.trim(),
      'payout_account_type': _payoutAccountType,
      'payout_account_title': _payoutTitle.text.trim(),
      'payout_account_number': _payoutNumber.text.trim(),
      'payout_account_provider': _payoutProvider.text.trim(),
      if (_referenceName.text.trim().isNotEmpty) 'reference_name': _referenceName.text.trim(),
      if (_referencePhone.text.trim().isNotEmpty) 'reference_phone_number': _referencePhone.text.trim(),
      if (_referenceAddress.text.trim().isNotEmpty) 'reference_address': _referenceAddress.text.trim(),
      'password': _password.text,
      'password_confirmation': _passwordConfirmation.text,
      'policy_accepted': '1',
    };

    final success = await authProvider.register(
      fields: fields,
      cnicFrontImage: RegisterImage(bytes: _cnicFront!.bytes, filename: _cnicFront!.filename),
      cnicBackImage: RegisterImage(bytes: _cnicBack!.bytes, filename: _cnicBack!.filename),
      personalPhoto: RegisterImage(bytes: _personalPhoto!.bytes, filename: _personalPhoto!.filename),
    );

    if (!mounted) return;
    if (success) {
      _showSuccessDialog();
    } else {
      _handleSubmitFailure(authProvider, loc);
    }
  }

  void _showSnack(String message) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(message), duration: const Duration(seconds: 6)));
  }

  /// Which wizard step a server-side field error belongs to.
  int _stepOfField(String field) {
    if (field == 'cnic_front_image' || field == 'cnic_back_image' || field == 'personal_photo') return 1;
    if (field.startsWith('payout_') || field.startsWith('reference_')) return 2;
    if (field == 'password' || field == 'password_confirmation' || field == 'policy_accepted') return 3;
    return 0;
  }

  /// Explains what went wrong in plain words and jumps back to the step
  /// that needs fixing. Previously a rejected application only ever showed
  /// a generic "Validation failed" snackbar - the agent couldn't tell that,
  /// say, their email or CNIC was already registered.
  void _handleSubmitFailure(AuthProvider authProvider, LocaleProvider loc) {
    final errors = authProvider.registerFieldErrors;
    final status = authProvider.registerErrorStatus;
    final lines = <String>[];
    var step = _step;

    if (errors != null && errors.isNotEmpty) {
      var earliest = 3;
      errors.forEach((field, messages) {
        final fieldStep = _stepOfField(field);
        if (fieldStep < earliest) earliest = fieldStep;
        final taken = messages.any((m) => m.toLowerCase().contains('already been taken'));
        if (taken && field == 'email') {
          lines.add(loc.t('register_email_taken'));
        } else if (taken && field == 'cnic') {
          lines.add(loc.t('register_cnic_taken'));
        } else {
          lines.addAll(messages);
        }
      });
      step = earliest;
    } else {
      lines.add(authProvider.error ?? loc.t('register_submit_failed'));
    }

    if (step != _step) setState(() => _step = step);

    // No response at all (timeout / dropped connection): the server may
    // still have created the account before the connection died.
    final maybeReceived = status == 0;

    showDialog<void>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        icon: Icon(Icons.error_outline, color: Colors.red.shade700, size: 44),
        title: Text(loc.t('register_error_dialog_title'), textAlign: TextAlign.center),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              if (errors != null && errors.isNotEmpty) ...[
                Text(loc.t('register_error_fix_hint'), style: const TextStyle(fontWeight: FontWeight.bold)),
                const SizedBox(height: 8),
              ],
              for (final line in lines)
                Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: Text(lines.length > 1 && !line.startsWith('•') ? '• $line' : line),
                ),
              if (maybeReceived) ...[
                const SizedBox(height: 10),
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: Colors.amber.shade50, borderRadius: BorderRadius.circular(8), border: Border.all(color: Colors.amber.shade200)),
                  child: Text(loc.t('register_may_have_succeeded'), style: TextStyle(fontSize: 12.5, color: Colors.amber.shade900)),
                ),
              ],
            ],
          ),
        ),
        actionsAlignment: MainAxisAlignment.center,
        actions: [
          ElevatedButton(onPressed: () => Navigator.pop(dialogContext), child: Text(loc.t('common_ok'))),
        ],
      ),
    );
  }

  void _showSuccessDialog() {
    final loc = context.read<LocaleProvider>();
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Column(
          children: [
            const Icon(Icons.check_circle, color: Colors.green, size: 56),
            const SizedBox(height: 12),
            Text(loc.t('register_success_title'), textAlign: TextAlign.center),
          ],
        ),
        content: Text(
          loc.t('register_success_body'),
          textAlign: TextAlign.center,
        ),
        actions: [
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: () {
                Navigator.of(dialogContext).pop();
                Navigator.of(context).pop();
              },
              child: Text(loc.t('register_go_to_login')),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final isLoading = context.watch<AuthProvider>().isLoading;
    final loc = context.watch<LocaleProvider>();

    return Scaffold(
      appBar: AppBar(title: Text(loc.t('login_create_account'))),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Column(
            children: [
              _StepHeader(step: _step, loc: loc),
              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: switch (_step) {
                    0 => _buildPersonalInfoStep(loc),
                    1 => _buildDocumentsStep(loc),
                    2 => _buildPayoutStep(loc),
                    _ => _buildSecurityStep(loc),
                  },
                ),
              ),
              _buildNavBar(isLoading, loc),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNavBar(bool isLoading, LocaleProvider loc) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Theme.of(context).scaffoldBackgroundColor,
        boxShadow: [BoxShadow(color: Colors.black.withValues(alpha: 0.06), blurRadius: 8, offset: const Offset(0, -2))],
      ),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          // Uploading three ID photos can take a while on a weak connection -
          // say so, instead of leaving a silent spinner the agent might
          // back out of (or retry on top of).
          if (isLoading) ...[
            const LinearProgressIndicator(),
            const SizedBox(height: 8),
            Text(loc.t('register_uploading'), textAlign: TextAlign.center, style: TextStyle(color: Colors.grey.shade700, fontSize: 13)),
            const SizedBox(height: 12),
          ],
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: isLoading ? null : _back,
                  child: Text(_step == 0 ? loc.t('common_cancel') : loc.t('register_back_button')),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: ElevatedButton(
                  onPressed: isLoading ? null : _next,
                  child: isLoading
                      ? const SizedBox(
                          height: 20,
                          width: 20,
                          child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white),
                        )
                      : Text(_step == 3 ? loc.t('register_submit_button') : loc.t('register_next_button')),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildPersonalInfoStep(LocaleProvider loc) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(loc.t('register_personal_info_title'), Icons.person_outline),
        const SizedBox(height: 16),
        TextFormField(
          controller: _name,
          decoration: InputDecoration(labelText: loc.t('register_full_name_label'), border: const OutlineInputBorder()),
          validator: (v) => (v == null || v.trim().isEmpty) ? loc.t('profile_name_required') : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _guardianName,
          decoration: InputDecoration(labelText: loc.t('register_guardian_name_label'), border: const OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _cnic,
          decoration: InputDecoration(
            labelText: loc.t('register_cnic_label'),
            hintText: '12345-1234567-1',
            border: const OutlineInputBorder(),
          ),
          keyboardType: TextInputType.number,
          inputFormatters: [_CnicInputFormatter()],
          validator: (v) => (v == null || v.replaceAll('-', '').length != 13) ? loc.t('register_cnic_invalid') : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _phone,
          decoration: InputDecoration(labelText: loc.t('register_phone_label'), border: const OutlineInputBorder()),
          keyboardType: TextInputType.phone,
          validator: (v) => (v == null || v.trim().isEmpty) ? loc.t('register_phone_required') : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _whatsapp,
          decoration: InputDecoration(labelText: loc.t('profile_whatsapp_label'), border: const OutlineInputBorder()),
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _email,
          decoration: InputDecoration(labelText: loc.t('register_email_label'), border: const OutlineInputBorder()),
          keyboardType: TextInputType.emailAddress,
          validator: (v) => (v == null || !v.contains('@')) ? loc.t('login_email_invalid') : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _city,
          decoration: InputDecoration(labelText: loc.t('register_city_label'), border: const OutlineInputBorder()),
          validator: (v) => (v == null || v.trim().isEmpty) ? loc.t('register_city_required') : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _address,
          decoration: InputDecoration(labelText: loc.t('register_address_label'), border: const OutlineInputBorder()),
          maxLines: 2,
          validator: (v) => (v == null || v.trim().isEmpty) ? loc.t('register_address_required') : null,
        ),
      ],
    );
  }

  Widget _buildDocumentsStep(LocaleProvider loc) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(loc.t('register_documents_title'), Icons.badge_outlined),
        const SizedBox(height: 4),
        Text(
          loc.t('register_documents_desc'),
          style: TextStyle(color: Colors.grey.shade600, fontSize: 13),
        ),
        const SizedBox(height: 16),
        _ImagePickerTile(
          label: loc.t('register_cnic_front_label'),
          image: _cnicFront,
          onTap: () => _pickImage(_ImageSlot.cnicFront),
        ),
        const SizedBox(height: 12),
        _ImagePickerTile(
          label: loc.t('register_cnic_back_label'),
          image: _cnicBack,
          onTap: () => _pickImage(_ImageSlot.cnicBack),
        ),
        const SizedBox(height: 12),
        _ImagePickerTile(
          label: loc.t('register_personal_photo_label'),
          image: _personalPhoto,
          onTap: () => _pickImage(_ImageSlot.personalPhoto),
          circular: true,
        ),
        if (_documentsError != null) ...[
          const SizedBox(height: 12),
          Text(_documentsError!, style: const TextStyle(color: Colors.red)),
        ],
      ],
    );
  }

  Widget _buildPayoutStep(LocaleProvider loc) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(loc.t('register_payout_title'), Icons.account_balance_wallet_outlined),
        const SizedBox(height: 16),
        DropdownButtonFormField<String>(
          initialValue: _payoutAccountType,
          decoration: InputDecoration(labelText: loc.t('register_account_type_label'), border: const OutlineInputBorder()),
          items: [
            DropdownMenuItem(value: 'bank', child: Text(loc.t('register_bank_account'))),
            DropdownMenuItem(value: 'easypaisa', child: Text(loc.t('register_easypaisa'))),
            DropdownMenuItem(value: 'jazzcash', child: Text(loc.t('register_jazzcash'))),
          ],
          onChanged: (v) => setState(() => _payoutAccountType = v ?? 'bank'),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _payoutTitle,
          decoration: InputDecoration(labelText: loc.t('register_account_title_label'), border: const OutlineInputBorder()),
          validator: (v) => (v == null || v.trim().isEmpty) ? loc.t('register_account_title_required') : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _payoutNumber,
          decoration: InputDecoration(labelText: loc.t('register_account_number_label'), border: const OutlineInputBorder()),
          keyboardType: TextInputType.text,
          validator: (v) => (v == null || v.trim().isEmpty) ? loc.t('register_account_number_required') : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _payoutProvider,
          decoration: InputDecoration(
            labelText: loc.t('register_provider_name_label'),
            hintText: loc.t('register_provider_name_hint'),
            border: const OutlineInputBorder(),
          ),
          validator: (v) => (v == null || v.trim().isEmpty) ? loc.t('register_provider_name_required') : null,
        ),
        const SizedBox(height: 24),
        _SectionTitle(loc.t('register_reference_title'), Icons.people_outline),
        const SizedBox(height: 16),
        TextFormField(
          controller: _referenceName,
          decoration: InputDecoration(labelText: loc.t('register_reference_name_label'), border: const OutlineInputBorder()),
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _referencePhone,
          decoration: InputDecoration(labelText: loc.t('register_reference_phone_label'), border: const OutlineInputBorder()),
          keyboardType: TextInputType.phone,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _referenceAddress,
          decoration: InputDecoration(labelText: loc.t('register_reference_address_label'), border: const OutlineInputBorder()),
          maxLines: 2,
        ),
      ],
    );
  }

  Widget _buildSecurityStep(LocaleProvider loc) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        _SectionTitle(loc.t('register_security_title'), Icons.lock_outline),
        const SizedBox(height: 16),
        TextFormField(
          controller: _password,
          obscureText: _obscurePassword,
          decoration: InputDecoration(
            labelText: loc.t('register_password_label'),
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              icon: Icon(_obscurePassword ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => _obscurePassword = !_obscurePassword),
            ),
          ),
          validator: (v) => (v == null || v.length < 8) ? loc.t('register_password_too_short') : null,
        ),
        const SizedBox(height: 12),
        TextFormField(
          controller: _passwordConfirmation,
          obscureText: _obscureConfirm,
          decoration: InputDecoration(
            labelText: loc.t('register_confirm_password_label'),
            border: const OutlineInputBorder(),
            suffixIcon: IconButton(
              icon: Icon(_obscureConfirm ? Icons.visibility_off : Icons.visibility),
              onPressed: () => setState(() => _obscureConfirm = !_obscureConfirm),
            ),
          ),
          validator: (v) => (v != _password.text) ? loc.t('profile_password_mismatch') : null,
        ),
        const SizedBox(height: 16),
        CheckboxListTile(
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          value: _policyAccepted,
          onChanged: (v) => setState(() => _policyAccepted = v ?? false),
          title: Text(loc.t('register_accept_terms')),
        ),
        Consumer<AuthProvider>(
          builder: (context, authProvider, _) {
            if (authProvider.error == null) return const SizedBox.shrink();
            return Container(
              width: double.infinity,
              padding: const EdgeInsets.all(12),
              margin: const EdgeInsets.only(top: 8),
              decoration: BoxDecoration(
                color: Colors.red.shade50,
                borderRadius: BorderRadius.circular(8),
                border: Border.all(color: Colors.red.shade200),
              ),
              child: Text(authProvider.error!, style: TextStyle(color: Colors.red.shade700)),
            );
          },
        ),
      ],
    );
  }
}

enum _ImageSlot { cnicFront, cnicBack, personalPhoto }

class _PickedImage {
  final Uint8List bytes;
  final String filename;
  _PickedImage({required this.bytes, required this.filename});
}

class _StepHeader extends StatelessWidget {
  final int step;
  final LocaleProvider loc;
  const _StepHeader({required this.step, required this.loc});

  @override
  Widget build(BuildContext context) {
    final labels = [
      loc.t('register_step_info'),
      loc.t('register_documents_title'),
      loc.t('register_step_payout'),
      loc.t('register_step_security'),
    ];
    return Padding(
      padding: const EdgeInsets.fromLTRB(20, 12, 20, 4),
      child: Row(
        children: List.generate(labels.length, (i) {
          final active = i <= step;
          return Expanded(
            child: Column(
              children: [
                Row(
                  children: [
                    if (i > 0)
                      Expanded(
                        child: Container(height: 2, color: i <= step ? Colors.blue.shade700 : Colors.grey.shade300),
                      ),
                    CircleAvatar(
                      radius: 14,
                      backgroundColor: active ? Colors.blue.shade700 : Colors.grey.shade300,
                      child: i < step
                          ? const Icon(Icons.check, size: 16, color: Colors.white)
                          : Text('${i + 1}', style: TextStyle(color: active ? Colors.white : Colors.grey.shade600, fontSize: 12)),
                    ),
                    if (i < labels.length - 1)
                      Expanded(
                        child: Container(height: 2, color: i < step ? Colors.blue.shade700 : Colors.grey.shade300),
                      ),
                  ],
                ),
                const SizedBox(height: 4),
                Text(
                  labels[i],
                  style: TextStyle(
                    fontSize: 11,
                    color: active ? Colors.blue.shade700 : Colors.grey.shade600,
                    fontWeight: active ? FontWeight.bold : FontWeight.normal,
                  ),
                ),
              ],
            ),
          );
        }),
      ),
    );
  }
}

class _SectionTitle extends StatelessWidget {
  final String title;
  final IconData icon;
  const _SectionTitle(this.title, this.icon);

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Icon(icon, color: Colors.blue.shade700),
        const SizedBox(width: 8),
        Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      ],
    );
  }
}

class _ImagePickerTile extends StatelessWidget {
  final String label;
  final _PickedImage? image;
  final VoidCallback onTap;
  final bool circular;

  const _ImagePickerTile({
    required this.label,
    required this.image,
    required this.onTap,
    this.circular = false,
  });

  @override
  Widget build(BuildContext context) {
    final loc = context.watch<LocaleProvider>();
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          border: Border.all(color: image != null ? Colors.blue.shade200 : Colors.grey.shade300),
          borderRadius: BorderRadius.circular(12),
          color: image != null ? Colors.blue.shade50 : Colors.grey.shade50,
        ),
        child: Row(
          children: [
            ClipRRect(
              borderRadius: BorderRadius.circular(circular ? 32 : 8),
              child: image != null
                  ? Image.memory(
                      image!.bytes,
                      width: 64,
                      height: 64,
                      fit: BoxFit.cover,
                    )
                  : Container(
                      width: 64,
                      height: 64,
                      color: Colors.grey.shade200,
                      child: Icon(Icons.image_outlined, color: Colors.grey.shade500),
                    ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(label, style: const TextStyle(fontWeight: FontWeight.w500)),
                  const SizedBox(height: 4),
                  Text(
                    image != null ? loc.t('register_image_change_hint') : loc.t('register_image_upload_hint'),
                    style: TextStyle(fontSize: 12, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
            Icon(
              image != null ? Icons.check_circle : Icons.add_a_photo_outlined,
              color: image != null ? Colors.green : Colors.blue.shade700,
            ),
          ],
        ),
      ),
    );
  }
}

/// Auto-inserts CNIC dashes as the user types: 12345-1234567-1.
class _CnicInputFormatter extends TextInputFormatter {
  @override
  TextEditingValue formatEditUpdate(TextEditingValue oldValue, TextEditingValue newValue) {
    var digits = newValue.text.replaceAll(RegExp(r'[^0-9]'), '');
    if (digits.length > 13) digits = digits.substring(0, 13);

    final buffer = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      buffer.write(digits[i]);
      if ((i == 4 || i == 11) && i != digits.length - 1) buffer.write('-');
    }

    final text = buffer.toString();
    return TextEditingValue(text: text, selection: TextSelection.collapsed(offset: text.length));
  }
}
