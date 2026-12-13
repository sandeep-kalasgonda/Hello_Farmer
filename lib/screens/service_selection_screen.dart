import 'package:flutter/material.dart';
import 'package:hello_farmer/screens/field_selection_screen.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/ui.dart';
import 'package:provider/provider.dart';

class ServiceSelectionScreen extends StatelessWidget {
  const ServiceSelectionScreen({super.key});

  static const services = [
    {'name': 'Plowing', 'icon': Icons.agriculture_rounded, 'time': 1.5, 'color': Color(0xFF8D5A3B)},
    {'name': 'Cultivating', 'icon': Icons.grass_rounded, 'time': 1.0, 'color': Color(0xFF2E7D32)},
    {'name': 'Harvesting', 'icon': Icons.eco_rounded, 'time': 2.0, 'color': Color(0xFFD98E04)},
    {'name': 'Leveling', 'icon': Icons.landscape_rounded, 'time': 1.2, 'color': Color(0xFF1E6FD9)},
    {'name': 'Seeding', 'icon': Icons.spa_rounded, 'time': 0.8, 'color': Color(0xFF00897B)},
    {'name': 'Spraying', 'icon': Icons.water_drop_rounded, 'time': 0.5, 'color': Color(0xFF0097A7)},
  ];

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;

    return Scaffold(
      appBar: AppBar(title: Text(tr('select_service', lang))),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 24),
        children: [
          Text(tr('what_do_you_need', lang), style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 6),
          Text(tr('select_service_hint', lang), style: Theme.of(context).textTheme.bodyMedium),
          const SizedBox(height: 20),
          GridView(
            shrinkWrap: true,
            padding: EdgeInsets.zero,
            physics: const NeverScrollableScrollPhysics(),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 2,
              mainAxisSpacing: 14,
              crossAxisSpacing: 14,
              mainAxisExtent: ServiceTile.extent(context) + 16,
            ),
            children: [
              for (final service in services)
                ServiceTile(
                  label: tr((service['name'] as String).toLowerCase(), lang),
                  subtitle: '~${service['time']} hr/${tr('acre', lang)}',
                  icon: service['icon'] as IconData,
                  color: service['color'] as Color,
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FieldSelectionScreen(
                        serviceName: service['name'] as String,
                        timePerAcre: service['time'] as double,
                      ),
                    ),
                  ),
                ),
            ],
          ),
        ],
      ),
    );
  }
}
