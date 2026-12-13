import 'package:flutter/material.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/wrapper.dart';
import 'package:provider/provider.dart';

class LanguageSelectionScreen extends StatelessWidget {
  const LanguageSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context, listen: false);

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            padding: const EdgeInsets.all(32),
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight - 64),
              child: IntrinsicHeight(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.all(24),
                      decoration: BoxDecoration(
                        color: Colors.green[50],
                        shape: BoxShape.circle,
                      ),
                      child: Icon(Icons.language, size: 64, color: Colors.green[700]),
                    ),
                    const SizedBox(height: 32),
                    const Text(
                      'Choose Language',
                      style: TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
                    ),
                    const SizedBox(height: 48),
                    _buildLanguageCard(context, lang, 'en', 'English', '🇬🇧'),
                    const SizedBox(height: 12),
                    _buildLanguageCard(context, lang, 'hi', 'हिंदी', '🇮🇳'),
                    const SizedBox(height: 12),
                    _buildLanguageCard(context, lang, 'mr', 'मराठी', '🇮🇳'),
                    const SizedBox(height: 12),
                    _buildLanguageCard(context, lang, 'kn', 'ಕನ್ನಡ', '🇮🇳'),
                    const Spacer(),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildLanguageCard(BuildContext context, LanguageService lang, String code, String name, String flag) {
    return InkWell(
      onTap: () async {
        await lang.setLanguage(code);
        if (context.mounted) {
          Navigator.of(context).pushAndRemoveUntil(
            MaterialPageRoute(builder: (_) => const Wrapper()),
            (route) => false,
          );
        }
      },
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 16),
        decoration: BoxDecoration(
          border: Border.all(color: Colors.grey[300]!),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Row(
          children: [
            Text(flag, style: const TextStyle(fontSize: 28)),
            const SizedBox(width: 16),
            Text(name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w500)),
            const Spacer(),
            Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey[400]),
          ],
        ),
      ),
    );
  }
}
