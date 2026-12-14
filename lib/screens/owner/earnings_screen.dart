import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:hello_farmer/models/booking.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/loading_widget.dart';
import 'package:hello_farmer/widgets/ui.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

class EarningsScreen extends StatelessWidget {
  const EarningsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;
    final userId = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(title: Text(tr('earnings', lang))),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('bookings')
            .where('ownerId', isEqualTo: userId)
            .where('status', isEqualTo: 'completed')
            .snapshots(),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return EmptyState(icon: Icons.error_outline_rounded, title: tr('error', lang), message: '${snapshot.error}');
          }
          if (!snapshot.hasData) {
            return LoadingWidget(message: tr('loading', lang));
          }

          final bookings = snapshot.data!.docs.map(Booking.fromFirestore).toList()
            ..sort((a, b) => b.startTime.compareTo(a.startTime));

          if (bookings.isEmpty) {
            return EmptyState(
              icon: Icons.currency_rupee_rounded,
              title: tr('no_earnings', lang),
              message: tr('no_earnings_hint', lang),
            );
          }

          final now = DateTime.now();
          final total = bookings.fold<double>(0, (sum, b) => sum + b.totalPrice);
          final thisMonth = bookings
              .where((b) => b.startTime.year == now.year && b.startTime.month == now.month)
              .fold<double>(0, (sum, b) => sum + b.totalPrice);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: AppColors.primaryDark,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(tr('total_earnings', lang), style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w500)),
                    const SizedBox(height: 4),
                    Text(
                      '₹${total.toStringAsFixed(0)}',
                      style: const TextStyle(color: Colors.white, fontSize: 34, fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 16),
                    Row(
                      children: [
                        Expanded(child: _summary(tr('this_month', lang), '₹${thisMonth.toStringAsFixed(0)}')),
                        Expanded(child: _summary(tr('completed_bookings', lang), '${bookings.length}')),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 24),
              SectionHeader(title: tr('history', lang)),
              const SizedBox(height: 10),
              for (final booking in bookings) ...[
                _EarningTile(booking: booking, lang: lang),
                const SizedBox(height: 10),
              ],
            ],
          );
        },
      ),
    );
  }

  Widget _summary(String label, String value) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Colors.white70, fontSize: 12)),
        const SizedBox(height: 2),
        Text(value, style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.w700)),
      ],
    );
  }
}

class _EarningTile extends StatelessWidget {
  final Booking booking;
  final String lang;

  const _EarningTile({required this.booking, required this.lang});

  @override
  Widget build(BuildContext context) {
    final hours = booking.endTime.difference(booking.startTime).inHours;
    final details = [
      DateFormat('d MMM yyyy').format(booking.startTime),
      if (booking.serviceType != null) tr(booking.serviceType!, lang),
      '$hours ${tr(hours == 1 ? 'hour' : 'hours', lang)}',
    ].join(' · ');

    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(AppRadius.md)),
            child: const Icon(Icons.currency_rupee_rounded, color: AppColors.primary),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  booking.tractorName,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
                ),
                const SizedBox(height: 2),
                Text(details, maxLines: 1, overflow: TextOverflow.ellipsis, style: Theme.of(context).textTheme.bodySmall),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Text(
            '+₹${booking.totalPrice.toStringAsFixed(0)}',
            style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
          ),
        ],
      ),
    );
  }
}
