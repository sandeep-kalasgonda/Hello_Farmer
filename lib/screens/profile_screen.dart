import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hello_farmer/constants/app_constants.dart';
import 'package:hello_farmer/models/user.dart' as model;
import 'package:hello_farmer/services/auth_service.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/ui.dart';
import 'package:provider/provider.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  static const _languageNames = {'en': 'English', 'hi': 'हिंदी', 'mr': 'मराठी', 'kn': 'ಕನ್ನಡ'};

  @override
  Widget build(BuildContext context) {
    final user = Provider.of<model.CustomUser?>(context);
    final languageService = Provider.of<LanguageService>(context);
    final lang = languageService.locale.languageCode;

    if (user == null) {
      return const Scaffold(body: Center(child: CircularProgressIndicator()));
    }

    final email = user.email ?? FirebaseAuth.instance.currentUser?.email;
    final name = (user.name?.trim().isNotEmpty ?? false) ? user.name!.trim() : email?.split('@').first ?? tr('farmer', lang);

    return Scaffold(
      appBar: AppBar(title: Text(tr('profile', lang))),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.outline),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: AppColors.primary,
                  child: Text(
                    name.substring(0, 1).toUpperCase(),
                    style: const TextStyle(color: Colors.white, fontSize: 26, fontWeight: FontWeight.w700),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(name, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
                      const SizedBox(height: 6),
                      Pill(label: user.role.displayName, color: AppColors.primaryDark, background: AppColors.primarySoft),
                    ],
                  ),
                ),
                IconButton.filledTonal(
                  tooltip: tr('edit_profile', lang),
                  icon: const Icon(Icons.edit_rounded),
                  onPressed: () => _showEditSheet(context, user, lang),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _Group(
            children: [
              _InfoRow(icon: Icons.phone_outlined, label: tr('mobile_number', lang), value: user.phone ?? '—'),
              _InfoRow(icon: Icons.mail_outline_rounded, label: tr('email', lang), value: email ?? '—'),
            ],
          ),
          const SizedBox(height: 16),
          _Group(
            children: [
              _InfoRow(
                icon: Icons.translate_rounded,
                label: tr('select_language', lang),
                value: _languageNames[lang] ?? lang,
                onTap: () => _showLanguageSheet(context, languageService),
              ),
            ],
          ),
          const SizedBox(height: 24),
          OutlinedButton.icon(
            style: OutlinedButton.styleFrom(
              foregroundColor: AppColors.danger,
              side: const BorderSide(color: AppColors.dangerSoft),
            ),
            onPressed: () async {
              final navigator = Navigator.of(context);
              await AuthService().signOut();
              navigator.popUntil((route) => route.isFirst);
            },
            icon: const Icon(Icons.logout_rounded),
            label: Text(tr('logout', lang)),
          ),
        ],
      ),
    );
  }

  void _showLanguageSheet(BuildContext context, LanguageService languageService) {
    final current = languageService.locale.languageCode;
    showModalBottomSheet(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final entry in _languageNames.entries)
                ListTile(
                  title: Text(entry.value, style: const TextStyle(fontWeight: FontWeight.w600)),
                  trailing: entry.key == current ? const Icon(Icons.check_circle_rounded, color: AppColors.primary) : null,
                  onTap: () {
                    languageService.setLanguage(entry.key);
                    Navigator.pop(sheetContext);
                  },
                ),
            ],
          ),
        ),
      ),
    );
  }

  void _showEditSheet(BuildContext context, model.CustomUser user, String lang) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      builder: (_) => _EditProfileSheet(user: user, lang: lang),
    );
  }
}

class _EditProfileSheet extends StatefulWidget {
  final model.CustomUser user;
  final String lang;

  const _EditProfileSheet({required this.user, required this.lang});

  @override
  State<_EditProfileSheet> createState() => _EditProfileSheetState();
}

class _EditProfileSheetState extends State<_EditProfileSheet> {
  final _formKey = GlobalKey<FormState>();
  late final _nameController = TextEditingController(text: widget.user.name ?? '');
  late final _phoneController = TextEditingController(text: (widget.user.phone ?? '').replaceFirst('+91', '').trim());
  bool _saving = false;

  @override
  void dispose() {
    _nameController.dispose();
    _phoneController.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;
    setState(() => _saving = true);
    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);
    try {
      final phone = _phoneController.text.trim();
      await FirebaseFirestore.instance.collection(AppConstants.usersCollection).doc(widget.user.uid).update({
        AppConstants.userNameField: _nameController.text.trim(),
        AppConstants.userPhoneField: phone.isEmpty ? null : '+91$phone',
      });
      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(tr('profile_saved', widget.lang))));
    } catch (e) {
      if (mounted) setState(() => _saving = false);
      messenger.showSnackBar(SnackBar(content: Text('${tr('error', widget.lang)}: $e'), backgroundColor: AppColors.danger));
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 20, 20, 20 + MediaQuery.viewInsetsOf(context).bottom),
      child: Form(
        key: _formKey,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(tr('edit_profile', lang), style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 20),
            TextFormField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              decoration: InputDecoration(labelText: tr('your_name', lang), prefixIcon: const Icon(Icons.person_outline_rounded)),
              validator: (v) => (v ?? '').trim().isEmpty ? tr('enter_name', lang) : null,
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
              decoration: InputDecoration(
                labelText: tr('mobile_number', lang),
                prefixIcon: const Icon(Icons.phone_outlined),
                prefixText: '+91 ',
              ),
              validator: (v) => (v ?? '').isEmpty || v!.length == 10 ? null : tr('enter_mobile', lang),
            ),
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: _saving ? null : _save,
                child: _saving
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : Text(tr('save', lang)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  final List<Widget> children;

  const _Group({required this.children});

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        children: [
          for (var i = 0; i < children.length; i++) ...[
            if (i > 0) const Divider(height: 1, indent: 56),
            children[i],
          ],
        ],
      ),
    );
  }
}

class _InfoRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  final VoidCallback? onTap;

  const _InfoRow({required this.icon, required this.label, required this.value, this.onTap});

  @override
  Widget build(BuildContext context) {
    return ListTile(
      onTap: onTap,
      leading: Icon(icon, color: AppColors.primary),
      title: Text(label, style: const TextStyle(fontSize: 13, color: AppColors.inkMuted)),
      subtitle: Text(value, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600, color: AppColors.ink)),
      trailing: onTap == null ? null : const Icon(Icons.chevron_right_rounded, color: AppColors.inkFaint),
    );
  }
}
