import 'package:flutter/material.dart';
import 'package:hello_farmer/services/auth_service.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/screens/phone_login_screen.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/auth_layout.dart';
import 'package:provider/provider.dart';

class LoginScreen extends StatefulWidget {
  final Function toggleView;
  const LoginScreen({super.key, required this.toggleView});

  @override
  State<LoginScreen> createState() => _LoginScreenState();
}

class _LoginScreenState extends State<LoginScreen> {
  final AuthService _auth = AuthService();
  final _formKey = GlobalKey<FormState>();

  String email = '';
  String password = '';
  String error = '';
  bool loading = false;

  Future<void> _signInWithEmail(String lang) async {
    if (!_formKey.currentState!.validate()) return;
    setState(() {
      loading = true;
      error = '';
    });
    final result = await _auth.signInWithEmailAndPassword(email.trim(), password);
    if (result == null && mounted) {
      setState(() {
        error = tr('invalid_login', lang);
        loading = false;
      });
    }
  }

  Future<void> _signInWithGoogle(String lang) async {
    setState(() {
      loading = true;
      error = '';
    });
    final result = await _auth.signInWithGoogle();
    if (result == null && mounted) {
      setState(() {
        error = tr('google_failed', lang);
        loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;

    return AuthLayout(
      title: tr('welcome_back', lang),
      subtitle: tr('sign_in_subtitle', lang),
      footer: TextButton(
        onPressed: () => widget.toggleView(),
        child: Text.rich(
          TextSpan(
            text: '${tr('no_account', lang)} ',
            style: const TextStyle(color: AppColors.inkMuted, fontWeight: FontWeight.w500),
            children: [
              TextSpan(
                text: tr('register', lang),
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
            PasswordField(
              label: tr('password', lang),
              validator: (val) => (val ?? '').length < 6 ? tr('password_min', lang) : null,
              onChanged: (val) => password = val,
            ),
            if (error.isNotEmpty) ...[
              const SizedBox(height: 12),
              AuthErrorBanner(message: error),
            ],
            const SizedBox(height: 24),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                onPressed: loading ? null : () => _signInWithEmail(lang),
                child: loading
                    ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                    : Text(tr('sign_in', lang)),
              ),
            ),
            const SizedBox(height: 20),
            OrDivider(label: tr('or', lang)),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: loading
                    ? null
                    : () => Navigator.push(context, MaterialPageRoute(builder: (_) => const PhoneLoginScreen())),
                icon: const Icon(Icons.phone_android_rounded, color: AppColors.primary),
                label: Text(tr('continue_phone', lang)),
              ),
            ),
            const SizedBox(height: 12),
            SizedBox(
              width: double.infinity,
              child: OutlinedButton.icon(
                onPressed: loading ? null : () => _signInWithGoogle(lang),
                icon: const Icon(Icons.g_mobiledata_rounded, size: 30, color: Color(0xFFDB4437)),
                label: Text(tr('continue_google', lang)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
