import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:hello_farmer/services/auth_service.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/auth_layout.dart';
import 'package:provider/provider.dart';

class PhoneLoginScreen extends StatefulWidget {
  const PhoneLoginScreen({super.key});

  @override
  State<PhoneLoginScreen> createState() => _PhoneLoginScreenState();
}

class _PhoneLoginScreenState extends State<PhoneLoginScreen> {
  static const _resendDelay = 30;

  final AuthService _auth = AuthService();
  final _phoneController = TextEditingController();
  final _otpController = TextEditingController();
  final _nameController = TextEditingController();
  String? _verificationId;
  int? _resendToken;
  bool _loading = false;
  String _error = '';
  int _resendIn = 0;
  Timer? _resendTimer;

  bool get _codeSent => _verificationId != null;
  String get _lang => Provider.of<LanguageService>(context, listen: false).locale.languageCode;
  String get _fullNumber => '+91${_phoneController.text.trim()}';

  @override
  void dispose() {
    _resendTimer?.cancel();
    _phoneController.dispose();
    _otpController.dispose();
    _nameController.dispose();
    super.dispose();
  }

  void _startResendTimer() {
    _resendTimer?.cancel();
    setState(() => _resendIn = _resendDelay);
    _resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _resendIn <= 1) timer.cancel();
      if (mounted) setState(() => _resendIn--);
    });
  }

  Future<void> _sendOTP() async {
    if (_phoneController.text.trim().length != 10) {
      setState(() => _error = tr('enter_mobile', _lang));
      return;
    }
    setState(() {
      _loading = true;
      _error = '';
    });

    await _auth.verifyPhoneNumber(
      phoneNumber: _fullNumber,
      resendToken: _resendToken,
      onCodeSent: (verificationId, resendToken) {
        if (!mounted) return;
        setState(() {
          _verificationId = verificationId;
          _resendToken = resendToken;
          _loading = false;
        });
        _startResendTimer();
      },
      onError: (error) {
        if (!mounted) return;
        setState(() {
          _error = error;
          _loading = false;
        });
      },
      onAutoVerify: (credential) async {
        if (mounted) setState(() => _loading = true);
        final result = await _auth.signInWithPhoneCredential(credential, name: _nameController.text);
        _finish(result != null);
      },
    );
  }

  Future<void> _verifyOTP() async {
    if (_otpController.text.trim().length != 6) {
      setState(() => _error = tr('invalid_otp', _lang));
      return;
    }
    setState(() {
      _loading = true;
      _error = '';
    });
    final result = await _auth.signInWithOTP(_verificationId!, _otpController.text.trim(), name: _nameController.text);
    _finish(result != null);
  }

  /// The Wrapper underneath has already switched to the signed-in home, so
  /// close this pushed route instead of leaving it on top.
  void _finish(bool signedIn) {
    if (!mounted) return;
    if (signedIn) {
      Navigator.of(context).popUntil((route) => route.isFirst);
    } else {
      setState(() {
        _error = tr('invalid_otp', _lang);
        _loading = false;
      });
    }
  }

  void _changeNumber() {
    _resendTimer?.cancel();
    setState(() {
      _verificationId = null;
      _resendToken = null;
      _otpController.clear();
      _error = '';
      _resendIn = 0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;

    return AuthLayout(
      title: _codeSent ? tr('enter_code', lang) : tr('phone_title', lang),
      subtitle: _codeSent ? '${tr('code_sent_to', lang)} +91 ${_phoneController.text.trim()}' : tr('phone_subtitle', lang),
      footer: TextButton.icon(
        onPressed: () => Navigator.pop(context),
        icon: const Icon(Icons.arrow_back_rounded, size: 18),
        label: Text(tr('back_to_sign_in', lang)),
      ),
      child: Column(
        children: [
          if (!_codeSent) ...[
            TextField(
              controller: _nameController,
              textCapitalization: TextCapitalization.words,
              textInputAction: TextInputAction.next,
              autofillHints: const [AutofillHints.name],
              decoration: InputDecoration(
                labelText: tr('your_name', lang),
                prefixIcon: const Icon(Icons.person_outline_rounded),
              ),
            ),
            const SizedBox(height: 16),
            TextField(
              controller: _phoneController,
              keyboardType: TextInputType.phone,
              autofillHints: const [AutofillHints.telephoneNumberNational],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
              onSubmitted: (_) => _sendOTP(),
              decoration: InputDecoration(
                labelText: tr('mobile_number', lang),
                prefixIcon: const Icon(Icons.phone_outlined),
                prefixText: '+91 ',
              ),
            ),
          ] else
            TextField(
              controller: _otpController,
              autofocus: true,
              keyboardType: TextInputType.number,
              textAlign: TextAlign.center,
              autofillHints: const [AutofillHints.oneTimeCode],
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(6)],
              onChanged: (value) {
                if (value.length == 6 && !_loading) _verifyOTP();
              },
              style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w700, letterSpacing: 12),
              decoration: const InputDecoration(hintText: '••••••', counterText: ''),
            ),
          if (_error.isNotEmpty) ...[
            const SizedBox(height: 12),
            AuthErrorBanner(message: _error),
          ],
          const SizedBox(height: 24),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton(
              onPressed: _loading ? null : (_codeSent ? _verifyOTP : _sendOTP),
              child: _loading
                  ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                  : Text(_codeSent ? tr('verify_otp', lang) : tr('send_otp', lang)),
            ),
          ),
          if (_codeSent) ...[
            const SizedBox(height: 12),
            Text(
              tr('otp_delay_hint', lang),
              style: const TextStyle(color: AppColors.inkMuted, fontSize: 13),
            ),
            const SizedBox(height: 4),
            Row(
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                TextButton(onPressed: _loading ? null : _changeNumber, child: Text(tr('change_number', lang))),
                TextButton(
                  onPressed: _loading || _resendIn > 0 ? null : _sendOTP,
                  child: Text(
                    _resendIn > 0 ? '${tr('resend_otp', lang)} (${_resendIn}s)' : tr('resend_otp', lang),
                    style: TextStyle(color: _resendIn > 0 ? AppColors.inkFaint : null),
                  ),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}
