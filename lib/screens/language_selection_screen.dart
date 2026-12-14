import 'package:flutter/material.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/wrapper.dart';
import 'package:provider/provider.dart';

class LanguageSelectionScreen extends StatelessWidget {
  const LanguageSelectionScreen({super.key});

  // Each label is in its own script, and the heading is in all four, because
  // the user hasn't picked a language yet.
  static const _languages = [
    ('en', 'English', 'A'),
    ('hi', 'हिंदी', 'अ'),
    ('mr', 'मराठी', 'म'),
    ('kn', 'ಕನ್ನಡ', 'ಕ'),
  ];

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context, listen: false);

    return Scaffold(
      backgroundColor: AppColors.surface,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(24),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    padding: const EdgeInsets.all(14),
                    decoration: BoxDecoration(
                      color: AppColors.primarySoft,
                      borderRadius: BorderRadius.circular(AppRadius.md),
                    ),
                    child: const Icon(Icons.translate_rounded, color: AppColors.primary, size: 30),
                  ),
                  const SizedBox(height: 24),
                  Text('Choose your language', style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800)),
                  const SizedBox(height: 6),
                  const Text(
                    'भाषा चुनें  •  भाषा निवडा  •  ಭಾಷೆ ಆಯ್ಕೆಮಾಡಿ',
                    style: TextStyle(color: AppColors.inkMuted, fontSize: 15),
                  ),
                  const SizedBox(height: 28),
                  for (final (code, name, glyph) in _languages) ...[
                    _LanguageTile(
                      name: name,
                      glyph: glyph,
                      onTap: () async {
                        await lang.setLanguage(code);
                        if (context.mounted) {
                          Navigator.of(context).pushAndRemoveUntil(
                            MaterialPageRoute(builder: (_) => const Wrapper()),
                            (route) => false,
                          );
                        }
                      },
                    ),
                    const SizedBox(height: 12),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _LanguageTile extends StatelessWidget {
  final String name;
  final String glyph;
  final VoidCallback onTap;

  const _LanguageTile({required this.name, required this.glyph, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.outline),
          ),
          child: Row(
            children: [
              Container(
                width: 44,
                height: 44,
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: AppColors.primarySoft,
                  borderRadius: BorderRadius.circular(AppRadius.sm),
                ),
                child: Text(glyph, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700, color: AppColors.primary)),
              ),
              const SizedBox(width: 14),
              Expanded(child: Text(name, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600))),
              const Icon(Icons.chevron_right_rounded, color: AppColors.inkFaint),
            ],
          ),
        ),
      ),
    );
  }
}
