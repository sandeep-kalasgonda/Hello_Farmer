import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:hello_farmer/constants/app_constants.dart';
import 'package:hello_farmer/models/tractor.dart';
import 'package:hello_farmer/models/user.dart';
import 'package:hello_farmer/services/database.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/screens/tractor_detail_screen.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/utils/nearby.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/ui.dart';
import 'package:provider/provider.dart';
import 'package:geolocator/geolocator.dart';

class TractorListScreen extends StatelessWidget {
  final String serviceName;
  final double fieldArea;
  final double estimatedHours;
  final LatLng fieldLocation;

  const TractorListScreen({
    super.key,
    required this.serviceName,
    required this.fieldArea,
    required this.estimatedHours,
    required this.fieldLocation,
  });

  @override
  Widget build(BuildContext context) {
    final user = Provider.of<CustomUser?>(context);
    final lang = Provider.of<LanguageService>(context).locale.languageCode;
    final db = DatabaseService();

    return Scaffold(
      appBar: AppBar(title: Text(tr('available_tractors', lang))),
      body: Column(
        children: [
          Container(
            margin: const EdgeInsets.fromLTRB(16, 8, 16, 4),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.primarySoft,
              borderRadius: BorderRadius.circular(AppRadius.lg),
            ),
            child: Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        tr(serviceName.toLowerCase(), lang),
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        '${fieldArea.toStringAsFixed(2)} ${tr('acres', lang)}',
                        style: const TextStyle(color: AppColors.inkMuted),
                      ),
                    ],
                  ),
                ),
                Pill(
                  label: '~${estimatedHours.toStringAsFixed(1)} ${tr('hours', lang)}',
                  icon: Icons.schedule_rounded,
                  color: Colors.white,
                  background: AppColors.primary,
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Tractor>>(
              stream: db.tractors,
              builder: (context, snapshot) {
                if (snapshot.hasError) {
                  return EmptyState(
                    icon: Icons.cloud_off_rounded,
                    title: tr('error', lang),
                    message: '${snapshot.error}',
                  );
                }
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }

                double distanceTo(Tractor t) => Geolocator.distanceBetween(
                      fieldLocation.latitude,
                      fieldLocation.longitude,
                      t.location.latitude,
                      t.location.longitude,
                    );

                final nearby = nearestWithFallback(
                  (snapshot.data ?? []).where((t) => t.isAvailable && t.offers(serviceName)),
                  distanceTo,
                  radiusMeters: AppConstants.searchRadiusMeters,
                );
                final tractors = nearby.items;

                if (tractors.isEmpty) {
                  return EmptyState(
                    icon: Icons.agriculture_rounded,
                    title: tr('no_tractors_for_service', lang),
                    message: tr('no_tractors_for_service_hint', lang),
                  );
                }

                return ListView.builder(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 24),
                  itemCount: tractors.length + 1,
                  itemBuilder: (context, index) {
                    if (index == 0) {
                      if (nearby.outsideRadius) {
                        return Container(
                          margin: const EdgeInsets.only(bottom: 12),
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: AppColors.warningSoft,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: Row(
                            children: [
                              const Icon(Icons.info_outline_rounded, color: AppColors.warning, size: 20),
                              const SizedBox(width: 8),
                              Expanded(
                                child: Text(
                                  tr('showing_nearest_outside_radius', lang),
                                  style: const TextStyle(color: AppColors.warning, fontWeight: FontWeight.w500),
                                ),
                              ),
                            ],
                          ),
                        );
                      }
                      return Padding(
                        padding: const EdgeInsets.only(bottom: 12, left: 4),
                        child: Text(
                          '${tractors.length} ${tr('available_tractors', lang).toLowerCase()}',
                          style: const TextStyle(color: AppColors.inkMuted, fontWeight: FontWeight.w600),
                        ),
                      );
                    }
                    final tractor = tractors[index - 1];
                    final price = tractor.priceFor(serviceName);
                    final estimatedCost = estimatedHours * price;

                    return Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Material(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.lg),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => Navigator.push(
                            context,
                            MaterialPageRoute(
                              builder: (_) => TractorDetailScreen(
                                tractor: tractor,
                                user: user!,
                                estimatedHours: estimatedHours,
                                serviceName: serviceName,
                                fieldArea: fieldArea,
                                fieldLocation: fieldLocation,
                              ),
                            ),
                          ),
                          child: Ink(
                            decoration: BoxDecoration(
                              borderRadius: BorderRadius.circular(AppRadius.lg),
                              border: Border.all(color: AppColors.outline),
                            ),
                            child: Column(
                              children: [
                                Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Row(
                                    children: [
                                      TractorAvatar(imageUrl: tractor.imageUrl, size: 76),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment: CrossAxisAlignment.start,
                                          children: [
                                            Text(
                                              tractor.name,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                                            ),
                                            const SizedBox(height: 2),
                                            Text(
                                              tractor.type,
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: const TextStyle(color: AppColors.inkMuted, fontSize: 13),
                                            ),
                                            const SizedBox(height: 6),
                                            Wrap(
                                              spacing: 10,
                                              runSpacing: 4,
                                              crossAxisAlignment: WrapCrossAlignment.center,
                                              children: [
                                                RatingLabel(rating: tractor.rating, count: tractor.ratingCount, lang: lang),
                                                Row(
                                                  mainAxisSize: MainAxisSize.min,
                                                  children: [
                                                    const Icon(Icons.near_me_rounded, size: 14, color: AppColors.info),
                                                    const SizedBox(width: 3),
                                                    Text(
                                                      formatDistance(distanceTo(tractor)),
                                                      style: const TextStyle(fontSize: 13, color: AppColors.info, fontWeight: FontWeight.w600),
                                                    ),
                                                  ],
                                                ),
                                              ],
                                            ),
                                          ],
                                        ),
                                      ),
                                      const Icon(Icons.chevron_right_rounded, color: AppColors.inkFaint),
                                    ],
                                  ),
                                ),
                                Container(
                                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
                                  color: AppColors.background,
                                  child: Row(
                                    children: [
                                      Text(
                                        '₹${price.toStringAsFixed(0)} ${tr('per_hour', lang)}',
                                        style: const TextStyle(color: AppColors.inkMuted, fontSize: 13),
                                      ),
                                      const Spacer(),
                                      Text(
                                        '~₹${estimatedCost.toStringAsFixed(0)}',
                                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.primary),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
