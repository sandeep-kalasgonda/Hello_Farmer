import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:hello_farmer/services/tractor_photo_service.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/utils/translations.dart';

/// "350 m" under a kilometre, otherwise "1.2 km".
String formatDistance(double meters) =>
    meters < 1000 ? '${meters.round()} m' : '${(meters / 1000).toStringAsFixed(1)} km';

class TractorAvatar extends StatelessWidget {
  final String imageUrl;
  final double size;

  const TractorAvatar({super.key, required this.imageUrl, this.size = 64});

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(AppRadius.md),
      child: SizedBox(
        width: size,
        height: size,
        child: TractorImage(imageUrl: imageUrl, iconSize: size * 0.5),
      ),
    );
  }
}

/// Fills its box with a tractor photo: an https link or a stored `photo:` reference.
class TractorImage extends StatelessWidget {
  final String imageUrl;
  final double iconSize;

  const TractorImage({super.key, required this.imageUrl, this.iconSize = 40});

  @override
  Widget build(BuildContext context) {
    final placeholder = Container(
      color: AppColors.primarySoft,
      alignment: Alignment.center,
      child: Icon(Icons.agriculture_rounded, color: AppColors.primary, size: iconSize),
    );

    if (imageUrl.isEmpty) return placeholder;

    if (TractorPhotoService.isStoredPhoto(imageUrl)) {
      return FutureBuilder<Uint8List?>(
        future: TractorPhotoService().load(imageUrl),
        builder: (context, snapshot) => snapshot.data == null
            ? placeholder
            : Image.memory(snapshot.data!, fit: BoxFit.cover, gaplessPlayback: true),
      );
    }

    return Image.network(
      imageUrl,
      fit: BoxFit.cover,
      errorBuilder: (_, __, ___) => placeholder,
      frameBuilder: (_, child, frame, wasSynchronouslyLoaded) =>
          frame == null && !wasSynchronouslyLoaded ? placeholder : child,
    );
  }
}

/// Star rating, or a "New" badge for tractors nobody has rated yet
/// (a "0.0" rating reads as a bad tractor rather than an unrated one).
class RatingLabel extends StatelessWidget {
  final double rating;
  final int count;
  final String lang;

  const RatingLabel({super.key, required this.rating, required this.count, required this.lang});

  @override
  Widget build(BuildContext context) {
    if (count == 0) {
      return Pill(label: tr('new_listing', lang), color: AppColors.warning, background: AppColors.accentSoft);
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        const Icon(Icons.star_rounded, size: 16, color: AppColors.accent),
        const SizedBox(width: 2),
        Text(rating.toStringAsFixed(1), style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13, color: AppColors.ink)),
        Text(' ($count)', style: const TextStyle(fontSize: 13, color: AppColors.inkFaint)),
      ],
    );
  }
}

class Pill extends StatelessWidget {
  final String label;
  final Color color;
  final Color background;
  final IconData? icon;

  const Pill({super.key, required this.label, required this.color, required this.background, this.icon});

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(AppRadius.xl)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 14, color: color),
            const SizedBox(width: 4),
          ],
          Text(label, style: TextStyle(color: color, fontSize: 12, fontWeight: FontWeight.w700, letterSpacing: 0.2)),
        ],
      ),
    );
  }
}

class StatusPill extends StatelessWidget {
  final String status;
  final String lang;

  const StatusPill({super.key, required this.status, required this.lang});

  @override
  Widget build(BuildContext context) {
    final (color, background, icon) = switch (status) {
      'confirmed' => (AppColors.primary, AppColors.primarySoft, Icons.check_circle_rounded),
      'completed' => (AppColors.info, AppColors.infoSoft, Icons.task_alt_rounded),
      'cancelled' => (AppColors.danger, AppColors.dangerSoft, Icons.cancel_rounded),
      'expired' => (AppColors.inkMuted, AppColors.outline, Icons.timer_off_rounded),
      _ => (AppColors.warning, AppColors.warningSoft, Icons.schedule_rounded),
    };
    return Pill(label: tr(status, lang), color: color, background: background, icon: icon);
  }
}

class SectionHeader extends StatelessWidget {
  final String title;
  final Widget? trailing;

  const SectionHeader({super.key, required this.title, this.trailing});

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(child: Text(title, style: Theme.of(context).textTheme.titleMedium?.copyWith(fontWeight: FontWeight.w700))),
        if (trailing != null) trailing!,
      ],
    );
  }
}

class ServiceTile extends StatelessWidget {
  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;

  const ServiceTile({
    super.key,
    required this.label,
    required this.subtitle,
    required this.icon,
    required this.color,
    required this.onTap,
  });

  /// Tile height for grids, grown with the user's system font size so the
  /// two text lines never overflow.
  static double extent(BuildContext context) {
    final scaler = MediaQuery.textScalerOf(context);
    return 100 + 1.4 * (scaler.scale(14) + scaler.scale(11));
  }

  @override
  Widget build(BuildContext context) {
    return Material(
      color: AppColors.surface,
      borderRadius: BorderRadius.circular(AppRadius.lg),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.lg),
            border: Border.all(color: AppColors.outline),
          ),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 14),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(color: color.withValues(alpha: 0.12), shape: BoxShape.circle),
                child: Icon(icon, color: color, size: 26),
              ),
              const SizedBox(height: 10),
              Text(
                label,
                textAlign: TextAlign.center,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14, color: AppColors.ink),
              ),
              const SizedBox(height: 2),
              Text(subtitle, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: AppColors.inkFaint)),
            ],
          ),
        ),
      ),
    );
  }
}

/// Round white map-overlay button (menu, recenter).
class FloatingCircleButton extends StatelessWidget {
  final IconData icon;
  final VoidCallback onTap;

  const FloatingCircleButton({super.key, required this.icon, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return DecoratedBox(
      decoration: const BoxDecoration(shape: BoxShape.circle, boxShadow: AppShadows.floating),
      child: Material(
        color: AppColors.surface,
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Icon(icon, color: AppColors.ink, size: 24),
          ),
        ),
      ),
    );
  }
}

class EmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String? message;
  final Widget? action;

  const EmptyState({super.key, required this.icon, required this.title, this.message, this.action});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              padding: const EdgeInsets.all(18),
              decoration: const BoxDecoration(color: AppColors.primarySoft, shape: BoxShape.circle),
              child: Icon(icon, size: 32, color: AppColors.primary),
            ),
            const SizedBox(height: 16),
            Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
            if (message != null) ...[
              const SizedBox(height: 6),
              Text(message!, textAlign: TextAlign.center, style: Theme.of(context).textTheme.bodyMedium),
            ],
            if (action != null) ...[const SizedBox(height: 16), action!],
          ],
        ),
      ),
    );
  }
}
