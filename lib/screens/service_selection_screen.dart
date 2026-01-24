import 'package:flutter/material.dart';
import 'package:hello_farmer/screens/field_selection_screen.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:provider/provider.dart';

class ServiceSelectionScreen extends StatelessWidget {
  const ServiceSelectionScreen({super.key});

  static const services = [
    {'name': 'Plowing', 'icon': Icons.agriculture, 'time': 1.5, 'color': Colors.brown},
    {'name': 'Cultivating', 'icon': Icons.grass, 'time': 1.0, 'color': Colors.green},
    {'name': 'Harvesting', 'icon': Icons.eco, 'time': 2.0, 'color': Colors.orange},
    {'name': 'Leveling', 'icon': Icons.landscape, 'time': 1.2, 'color': Colors.blue},
    {'name': 'Seeding', 'icon': Icons.spa, 'time': 0.8, 'color': Colors.teal},
    {'name': 'Spraying', 'icon': Icons.water_drop, 'time': 0.5, 'color': Colors.cyan},
  ];

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('select_service', lang)),
        backgroundColor: Colors.green[700],
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            color: Colors.green[50],
            child: Column(
              children: [
                Icon(Icons.agriculture, size: 48, color: Colors.green[700]),
                const SizedBox(height: 12),
                Text(
                  'What service do you need?',
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                ),
                const SizedBox(height: 8),
                Text(
                  'Select the type of work for your field',
                  style: TextStyle(color: Colors.grey[600]),
                ),
              ],
            ),
          ),
          Expanded(
            child: GridView.builder(
              padding: const EdgeInsets.all(16),
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                childAspectRatio: 1.1,
                crossAxisSpacing: 16,
                mainAxisSpacing: 16,
              ),
              itemCount: services.length,
              itemBuilder: (context, index) {
                final service = services[index];
                return GestureDetector(
                  onTap: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => FieldSelectionScreen(
                        serviceName: service['name'] as String,
                        timePerAcre: service['time'] as double,
                      ),
                    ),
                  ),
                  child: Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: Colors.grey[200]!),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.05),
                          blurRadius: 10,
                          offset: const Offset(0, 4),
                        ),
                      ],
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: (service['color'] as Color).withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(
                            service['icon'] as IconData,
                            size: 40,
                            color: service['color'] as Color,
                          ),
                        ),
                        const SizedBox(height: 12),
                        Text(
                          tr(service['name'].toString().toLowerCase(), lang),
                          style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '~${service['time']} hr/acre',
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.grey[600],
                          ),
                        ),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
