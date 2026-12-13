import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:provider/provider.dart';

class AddSampleDataScreen extends StatelessWidget {
  const AddSampleDataScreen({super.key});

  Future<void> _addSampleTractors(BuildContext context) async {
    try {
      // The tester owns the samples so they can accept their own test bookings.
      final ownerId = FirebaseAuth.instance.currentUser!.uid;
      final tractors = [
        {
          'name': 'John Deere 5050D',
          'type': 'Heavy Duty',
          'description': 'Powerful tractor suitable for all farming needs',
          'pricePerHour': 500.0,
          'location': const GeoPoint(28.6139, 77.2090),
          'imageUrl': 'https://images.unsplash.com/photo-1625246333195-78d9c38ad449?w=400',
          'ownerId': ownerId,
          'ownerName': 'Rajesh Kumar',
          'ownerPhone': '+91 98765 43210',
          'isAvailable': true,
          'rating': 4.5,
          'totalBookings': 45,
        },
        {
          'name': 'Mahindra 575 DI',
          'type': 'Medium Duty',
          'description': 'Reliable tractor for medium-sized farms',
          'pricePerHour': 350.0,
          'location': const GeoPoint(28.6200, 77.2100),
          'imageUrl': 'https://images.unsplash.com/photo-1589479190936-1c4e6546b1e1?w=400',
          'ownerId': ownerId,
          'ownerName': 'Suresh Patel',
          'ownerPhone': '+91 98765 43211',
          'isAvailable': true,
          'rating': 4.8,
          'totalBookings': 67,
        },
        {
          'name': 'Swaraj 855 FE',
          'type': 'Light Duty',
          'description': 'Compact tractor perfect for small fields',
          'pricePerHour': 250.0,
          'location': const GeoPoint(28.6100, 77.2000),
          'imageUrl': 'https://images.unsplash.com/photo-1574091372772-e6e2ab9ea3c7?w=400',
          'ownerId': ownerId,
          'ownerName': 'Amit Singh',
          'ownerPhone': '+91 98765 43212',
          'isAvailable': true,
          'rating': 4.2,
          'totalBookings': 32,
        },
      ];

      for (var tractor in tractors) {
        await FirebaseFirestore.instance.collection('tractors').add(tractor);
      }

      if (context.mounted) {
        final lang = Provider.of<LanguageService>(context, listen: false).locale.languageCode;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('sample_added', lang)),
            backgroundColor: Colors.green,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        final lang = Provider.of<LanguageService>(context, listen: false).locale.languageCode;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${tr('error', lang)}: $e'),
            backgroundColor: Colors.red,
            behavior: SnackBarBehavior.floating,
          ),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(tr('add_sample_data', lang)),
        elevation: 0,
      ),
      body: Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.agriculture, size: 80, color: Colors.green[700]),
              const SizedBox(height: 24),
              Text(
                tr('add_sample_tractors', lang),
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 12),
              Text(
                tr('sample_tractors_desc', lang),
                textAlign: TextAlign.center,
                style: TextStyle(color: Colors.grey[600]),
              ),
              const SizedBox(height: 32),
              ElevatedButton.icon(
                onPressed: () => _addSampleTractors(context),
                icon: const Icon(Icons.add),
                label: Text(tr('add_sample_tractors', lang)),
                style: ElevatedButton.styleFrom(
                  padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 16),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
