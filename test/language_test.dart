import 'package:flutter_test/flutter_test.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  group('tr', () {
    test('returns the translation for the requested language', () {
      expect(tr('completed', 'en'), 'Completed');
      expect(tr('completed', 'kn'), isNot('Completed'));
    });

    test('falls back to English, then to the key itself', () {
      expect(tr('completed', 'fr'), 'Completed');
      expect(tr('no_such_key', 'en'), 'no_such_key');
    });

    test('every supported language translates every English key', () {
      final englishKeys = translations['en']!.keys.toSet();
      for (final lang in ['hi', 'mr', 'kn']) {
        final missing = englishKeys.difference(translations[lang]!.keys.toSet());
        expect(missing, isEmpty, reason: '$lang is missing $missing');
      }
    });

    test('service names used by the booking flow are translatable', () {
      for (final service in ['plowing', 'cultivating', 'harvesting', 'leveling', 'seeding', 'spraying']) {
        expect(tr(service, 'en'), isNot(service), reason: service);
      }
    });

    test('booking statuses are translatable', () {
      for (final status in ['pending', 'confirmed', 'completed', 'cancelled']) {
        expect(tr(status, 'en'), isNot(status), reason: status);
      }
    });
  });

  group('LanguageService', () {
    test('first launch has no saved language and defaults to English', () async {
      SharedPreferences.setMockInitialValues({});
      final service = LanguageService();
      await service.loadLanguage();

      expect(service.isFirstTime, isTrue);
      expect(service.locale.languageCode, 'en');
    });

    test('setLanguage persists the choice for the next launch', () async {
      SharedPreferences.setMockInitialValues({});
      await LanguageService().setLanguage('hi');

      final reloaded = LanguageService();
      await reloaded.loadLanguage();

      expect(reloaded.isFirstTime, isFalse);
      expect(reloaded.locale.languageCode, 'hi');
    });

    test('notifies listeners when the language changes', () async {
      SharedPreferences.setMockInitialValues({});
      final service = LanguageService();
      var notified = 0;
      service.addListener(() => notified++);

      await service.setLanguage('mr');

      expect(notified, 1);
    });
  });
}
