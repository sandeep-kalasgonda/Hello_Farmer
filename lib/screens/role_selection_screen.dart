import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:hello_farmer/constants/app_constants.dart';
import 'package:hello_farmer/enums/user_role.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/auth_layout.dart';
import 'package:hello_farmer/wrapper.dart';
import 'package:provider/provider.dart';

class RoleSelectionScreen extends StatefulWidget {
  final String userId;
  final String? name;
  final String? phone;

  const RoleSelectionScreen({
    super.key,
    required this.userId,
    this.name,
    this.phone,
  });

  @override
  State<RoleSelectionScreen> createState() => _RoleSelectionScreenState();
}

class _RoleSelectionScreenState extends State<RoleSelectionScreen> {
  final _nameController = TextEditingController();
  UserRole? _selectedRole;
  bool _loading = false;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _nameController.text = widget.name ?? '';
    _loadUserData();
  }

  @override
  void dispose() {
    _nameController.dispose();
    super.dispose();
  }

  Future<void> _loadUserData() async {
    final doc = await FirebaseFirestore.instance.collection(AppConstants.usersCollection).doc(widget.userId).get();
    final savedName = doc.data()?[AppConstants.userNameField] as String?;
    if (mounted && savedName != null && savedName.isNotEmpty && _nameController.text.isEmpty) {
      _nameController.text = savedName;
    }
  }

  Future<void> _saveRole(String lang) async {
    final name = _nameController.text.trim();
    if (name.isEmpty) {
      setState(() => _error = tr('enter_name', lang));
      return;
    }
    if (_selectedRole == null) return;

    setState(() {
      _loading = true;
      _error = '';
    });

    try {
      await FirebaseFirestore.instance.collection(AppConstants.usersCollection).doc(widget.userId).set({
        AppConstants.userRoleField: _selectedRole!.name,
        AppConstants.userNameField: name,
        if (widget.phone != null) AppConstants.userPhoneField: widget.phone,
        'roleSelected': true,
      }, SetOptions(merge: true));

      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const Wrapper()),
          (route) => false,
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() {
          _error = '${tr('error', lang)}: $e';
          _loading = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;

    return AuthLayout(
      title: tr('setup_title', lang),
      subtitle: tr('setup_subtitle', lang),
      footer: const SizedBox.shrink(),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TextField(
            controller: _nameController,
            textCapitalization: TextCapitalization.words,
            autofillHints: const [AutofillHints.name],
            decoration: InputDecoration(
              labelText: tr('your_name', lang),
              prefixIcon: const Icon(Icons.person_outline_rounded),
            ),
          ),
          const SizedBox(height: 24),
          Text(tr('i_want_to', lang), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
          const SizedBox(height: 12),
          _RoleCard(
            icon: Icons.agriculture_rounded,
            title: tr('role_farmer', lang),
            subtitle: tr('role_farmer_desc', lang),
            selected: _selectedRole == UserRole.farmer,
            onTap: () => setState(() => _selectedRole = UserRole.farmer),
          ),
          const SizedBox(height: 10),
          _RoleCard(
            icon: Icons.storefront_rounded,
            title: tr('role_owner', lang),
            subtitle: tr('role_owner_desc', lang),
            selected: _selectedRole == UserRole.owner,
            onTap: () => setState(() => _selectedRole = UserRole.owner),
          ),
          const SizedBox(height: 10),
          _RoleCard(
            icon: Icons.sync_alt_rounded,
            title: tr('role_both', lang),
            subtitle: tr('role_both_desc', lang),
            selected: _selectedRole == UserRole.both,
            onTap: () => setState(() => _selectedRole = UserRole.both),
          ),
          if (_error.isNotEmpty) ...[
            const SizedBox(height: 12),
            AuthErrorBanner(message: _error),
          ],
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _selectedRole == null || _loading ? null : () => _saveRole(lang),
              child: _loading
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : Text(tr('continue', lang)),
            ),
          ),
        ],
      ),
    );
  }
}

class _RoleCard extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final bool selected;
  final VoidCallback onTap;

  const _RoleCard({
    required this.icon,
    required this.title,
    required this.subtitle,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: selected ? AppColors.primarySoft : AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 150),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: selected ? AppColors.primary : AppColors.outline, width: selected ? 2 : 1),
          ),
          child: Row(
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: selected ? AppColors.primary : AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Icon(icon, color: selected ? Colors.white : AppColors.primary),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                    const SizedBox(height: 2),
                    Text(subtitle, style: const TextStyle(color: AppColors.inkMuted, fontSize: 13)),
                  ],
                ),
              ),
              Icon(
                selected ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                color: selected ? AppColors.primary : AppColors.inkFaint,
              ),
            ],
          ),
        ),
      ),
    );
  }
}
