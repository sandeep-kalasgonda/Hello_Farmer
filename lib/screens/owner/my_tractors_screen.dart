import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:hello_farmer/models/tractor.dart';
import 'package:hello_farmer/screens/owner/add_tractor_screen.dart';
import 'package:hello_farmer/screens/owner/availability_screen.dart';
import 'package:hello_farmer/services/booking_service.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/ui.dart';
import 'package:provider/provider.dart';

class MyTractorsScreen extends StatelessWidget {
  const MyTractorsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;
    final userId = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(title: Text(tr('my_tractors', lang))),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddTractorScreen())),
        icon: const Icon(Icons.add_rounded),
        label: Text(tr('add_tractor', lang)),
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance.collection('tractors').where('ownerId', isEqualTo: userId).snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return EmptyState(icon: Icons.cloud_off_rounded, title: tr('error', lang), message: '${snapshot.error}');
          }
          if (!snapshot.hasData) {
            return const Center(child: CircularProgressIndicator());
          }

          final tractors = snapshot.data!.docs.map(Tractor.fromFirestore).toList()
            ..sort((a, b) => a.name.toLowerCase().compareTo(b.name.toLowerCase()));

          if (tractors.isEmpty) {
            return EmptyState(
              icon: Icons.agriculture_rounded,
              title: tr('no_tractors', lang),
              message: tr('no_tractors_owner_hint', lang),
            );
          }

          return ListView.separated(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 96),
            itemCount: tractors.length,
            separatorBuilder: (_, __) => const SizedBox(height: 12),
            itemBuilder: (context, index) => _OwnedTractorCard(tractor: tractors[index], lang: lang),
          );
        },
      ),
    );
  }
}

class _OwnedTractorCard extends StatelessWidget {
  final Tractor tractor;
  final String lang;

  const _OwnedTractorCard({required this.tractor, required this.lang});

  Future<void> _setAvailable(BuildContext context, bool value) async {
    try {
      await FirebaseFirestore.instance.collection('tractors').doc(tractor.id).update({'isAvailable': value});
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${tr('error', lang)}: $e'), backgroundColor: AppColors.danger),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(
              children: [
                TractorAvatar(imageUrl: tractor.imageUrl, size: 68),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(tractor.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
                      const SizedBox(height: 4),
                      Wrap(
                        spacing: 10,
                        runSpacing: 4,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          RatingLabel(rating: tractor.rating, count: tractor.ratingCount, lang: lang),
                          Text(
                            '${tractor.totalBookings} ${tr('bookings', lang).toLowerCase()}',
                            style: const TextStyle(color: AppColors.inkMuted, fontSize: 13),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      Text(
                        tractor.services.isEmpty
                            ? '₹${tractor.pricePerHour.toStringAsFixed(0)} ${tr('per_hour', lang)}'
                            : tractor.services.map((s) => tr(s, lang)).join(' • '),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(color: AppColors.inkMuted, fontSize: 13),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const Divider(height: 1),
          Padding(
            padding: const EdgeInsets.fromLTRB(14, 4, 6, 4),
            child: Row(
              children: [
                Icon(
                  tractor.isAvailable ? Icons.check_circle_rounded : Icons.pause_circle_rounded,
                  size: 18,
                  color: tractor.isAvailable ? AppColors.primary : AppColors.inkFaint,
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    tractor.isAvailable ? tr('available', lang) : tr('unavailable', lang),
                    style: TextStyle(
                      fontWeight: FontWeight.w600,
                      color: tractor.isAvailable ? AppColors.primary : AppColors.inkMuted,
                    ),
                  ),
                ),
                Switch(value: tractor.isAvailable, onChanged: (v) => _setAvailable(context, v)),
                IconButton(
                  tooltip: tr('availability', lang),
                  icon: Badge(
                    isLabelVisible: tractor.blockedDays.any((day) => day.compareTo(BookingService.dayKey(DateTime.now())) >= 0),
                    smallSize: 8,
                    backgroundColor: AppColors.danger,
                    child: const Icon(Icons.event_busy_outlined),
                  ),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => AvailabilityScreen(tractor: tractor)),
                  ),
                ),
                IconButton(
                  tooltip: tr('edit_tractor', lang),
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: () => Navigator.push(
                    context,
                    MaterialPageRoute(builder: (_) => AddTractorScreen(tractor: tractor)),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
