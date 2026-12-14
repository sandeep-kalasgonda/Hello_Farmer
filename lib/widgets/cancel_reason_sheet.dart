import 'package:flutter/material.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/utils/translations.dart';

/// Asks why a booking is being cancelled. Returns the reason text, or null if dismissed.
Future<String?> showCancelReasonSheet(
  BuildContext context, {
  required String lang,
  required String title,
  required String message,
  required List<String> reasonKeys,
  required String confirmLabel,
}) {
  return showModalBottomSheet<String>(
    context: context,
    isScrollControlled: true,
    builder: (_) => _CancelReasonSheet(
      lang: lang,
      title: title,
      message: message,
      reasonKeys: reasonKeys,
      confirmLabel: confirmLabel,
    ),
  );
}

class _CancelReasonSheet extends StatefulWidget {
  final String lang;
  final String title;
  final String message;
  final List<String> reasonKeys;
  final String confirmLabel;

  const _CancelReasonSheet({
    required this.lang,
    required this.title,
    required this.message,
    required this.reasonKeys,
    required this.confirmLabel,
  });

  @override
  State<_CancelReasonSheet> createState() => _CancelReasonSheetState();
}

class _CancelReasonSheetState extends State<_CancelReasonSheet> {
  final _otherController = TextEditingController();
  String? _selected;

  bool get _isOther => _selected == 'reason_other';

  String? get _reason {
    if (_selected == null) return null;
    if (_isOther) {
      final text = _otherController.text.trim();
      return text.isEmpty ? null : text;
    }
    return tr(_selected!, widget.lang);
  }

  @override
  void dispose() {
    _otherController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final lang = widget.lang;
    return Padding(
      padding: EdgeInsets.fromLTRB(20, 24, 20, 16 + MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.title, style: Theme.of(context).textTheme.titleLarge?.copyWith(fontWeight: FontWeight.w800)),
            const SizedBox(height: 6),
            Text(widget.message, style: const TextStyle(color: AppColors.inkMuted)),
            const SizedBox(height: 16),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final key in [...widget.reasonKeys, 'reason_other'])
                  ChoiceChip(
                    label: Text(tr(key, lang)),
                    selected: _selected == key,
                    onSelected: (_) => setState(() => _selected = key),
                  ),
              ],
            ),
            if (_isOther) ...[
              const SizedBox(height: 12),
              TextField(
                controller: _otherController,
                autofocus: true,
                maxLength: 200,
                maxLines: 2,
                onChanged: (_) => setState(() {}),
                decoration: InputDecoration(hintText: tr('reason_hint', lang)),
              ),
            ],
            const SizedBox(height: 16),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(backgroundColor: AppColors.danger),
                onPressed: _reason == null ? null : () => Navigator.pop(context, _reason),
                child: Text(widget.confirmLabel),
              ),
            ),
            Center(
              child: TextButton(
                onPressed: () => Navigator.pop(context),
                child: Text(tr('keep_booking', lang)),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
