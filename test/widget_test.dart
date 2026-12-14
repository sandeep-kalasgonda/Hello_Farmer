import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_farmer/screens/language_selection_screen.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  testWidgets('language selection offers all supported languages', (tester) async {
    SharedPreferences.setMockInitialValues({});

    await tester.pumpWidget(
      ChangeNotifierProvider(
        create: (_) => LanguageService(),
        child: const MaterialApp(home: LanguageSelectionScreen()),
      ),
    );

    expect(find.text('Choose your language'), findsOneWidget);
    for (final name in ['English', 'हिंदी', 'मराठी', 'ಕನ್ನಡ']) {
      expect(find.text(name), findsOneWidget, reason: name);
    }
  });
}
