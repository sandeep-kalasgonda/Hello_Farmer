import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hello_farmer/services/auth_service.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/auth_layout.dart';
import 'package:provider/provider.dart';

class RegisterScreen extends StatefulWidget {
  final Function toggleView;
  const RegisterScreen({super.key, required this.toggleView});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final AuthService _auth = AuthService();
  final _formKey = GlobalKey<FormState>();

  String email = '';
  String password = '';
  String mobileNumber = '';
  String error = '';
  bool loading = false;

  Future<void> _register(String lang) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      loading = true;
      error = '';
    });
    final result = await _auth.registerWithEmailAndPassword(email.trim(), password, '+91$mobileNumber');
    if (result == null && mounted) {
      setState(() {
        error = tr('register_failed', lang);
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;

    return AuthLayout(
      title: tr('create_account', lang),
      subtitle: tr('register_subtitle', lang),
      footer: TextButton(
        onPressed: () => widget.toggleView(),
        child: Text.rich(
          TextSpan(
            text: '${tr('have_account', lang)} ',
            style: const TextStyle(color: AppColors.inkMuted, fontWeight: FontWeight.w500),
            children: [
              TextSpan(
                text: tr('sign_in', lang),
                style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700),
              ),
            ],
          ),
        ),
      ),
      child: Form(
        key: _formKey,
        child: Column(
          children: [
            TextFormField(
              keyboardType: TextInputType.emailAddress,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.email],
              decoration: InputDecoration(
                labelText: tr('email', lang),
                prefixIcon: const Icon(Icons.mail_outline_rounded),
              ),
              validator: (val) => (val ?? '').trim().contains('@') ? null : tr('enter_valid_email', lang),
              onChanged: (val) => email = val,
            ),
            const SizedBox(height: 16),
            TextFormField(
              keyboardType: TextInputType.phone,
              textInputAction: TextInputAction.next,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
              decoration: InputDecoration(
                labelText: tr('mobile_number', lang),
                prefixIcon: const Icon(Icons.phone_outlined),
                prefixText: '+91 ',
              ),
              validator: (val) => (val ?? '').length == 10 ? null : tr('enter_mobile', lang),
              onChanged: (val) => mobileNumber = val,
            ),
            const SizedBox(height: 16),
            PasswordField(
              label: tr('password', lang),
              textInputAction: TextInputAction.next,
              validator: (val) => (val ?? '').length < 6 ? tr('password_min', lang) : null,
              onChanged: (val) => password = val,
            ),
            const SizedBox(height: 16),
            PasswordField(
              label: tr('confirm_password', lang),
              validator: (val) => val != password ? tr('passwords_dont_match', lang) : null,
              onChanged: (_) {},
            ),
            if (error.isNotEmpty) ...[
              const SizedBox(height: 12),
              AuthErrorBanner(message: error),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: loading ? null : () => _register(lang),
                child: loading
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : Text(tr('create_account', lang)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
