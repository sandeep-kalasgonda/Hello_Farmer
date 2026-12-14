import 'package:flutter/material.dart';
import 'package:hello_farmer/models/booking.dart';
import 'package:hello_farmer/models/user.dart';
import 'package:hello_farmer/services/booking_service.dart';
import 'package:hello_farmer/services/database.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/services/notification_service.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/cancel_reason_sheet.dart';
import 'package:hello_farmer/widgets/loading_widget.dart';
import 'package:hello_farmer/widgets/ui.dart';
import 'package:hello_farmer/screens/tracking_screen.dart';
import 'package:hello_farmer/screens/chat_screen.dart';
import 'package:hello_farmer/screens/service_selection_screen.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

class MyBookingsScreen extends StatelessWidget {
  final CustomUser user;

  const MyBookingsScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final db = DatabaseService();
    final lang = Provider.of<LanguageService>(context).locale.languageCode;

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr('my_bookings', lang)),
          bottom: TabBar(
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.inkMuted,
            indicatorColor: AppColors.primary,
            labelStyle: const TextStyle(fontWeight: FontWeight.w700),
            tabs: [Tab(text: tr('upcoming', lang)), Tab(text: tr('past', lang))],
          ),
        ),
        body: StreamBuilder<List<Booking>>(
          stream: db.getBookings(user.uid),
          builder: (context, snapshot) {
            if (snapshot.connectionState == ConnectionState.waiting) {
              return LoadingWidget(message: tr('loading', lang));
            }
            if (snapshot.hasError) {
              return EmptyState(
                icon: Icons.error_outline_rounded,
                title: tr('error', lang),
                message: '${snapshot.error}',
              );
            }

            final now = DateTime.now();
            final all = snapshot.data ?? [];
            bool isActive(Booking b) => const ['pending', 'confirmed'].contains(b.displayStatusAt(now));
            final upcoming = all.where(isActive).toList()..sort((a, b) => a.startTime.compareTo(b.startTime));
            final past = all.where((b) => !isActive(b)).toList();

            Widget list(List<Booking> bookings, String emptyKey) {
              if (bookings.isEmpty) {
                return EmptyState(
                  icon: Icons.event_available_rounded,
                  title: tr(emptyKey, lang),
                  message: tr('book_tractor_hint', lang),
                );
              }
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: bookings.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) => _buildBookingCard(context, bookings[index], lang, now),
              );
            }

            return TabBarView(
              children: [
                list(upcoming, 'no_upcoming'),
                list(past, 'no_past'),
              ],
            );
          },
        ),
      ),
    );
  }

  Widget _buildBookingCard(BuildContext context, Booking booking, String lang, DateTime now) {
    final displayStatus = booking.displayStatusAt(now);
    final isActive = displayStatus == 'pending' || displayStatus == 'confirmed';
    final service = ServiceSelectionScreen.services.firstWhere(
      (s) => (s['name'] as String).toLowerCase() == booking.serviceType,
      orElse: () => const {'icon': Icons.agriculture_rounded, 'color': AppColors.primary},
    );
    final serviceColor = service['color'] as Color;
    final subtitle = [
      if (booking.serviceType != null) tr(booking.serviceType!, lang),
      if (booking.fieldSize != null) '${booking.fieldSize!.toStringAsFixed(1)} ${tr('acres', lang)}',
    ].join(' · ');
    final textTheme = Theme.of(context).textTheme;
    final userName = user.name ?? user.email ?? 'User';

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 46,
                height: 46,
                decoration: BoxDecoration(
                  color: serviceColor.withValues(alpha: 0.12),
                  borderRadius: BorderRadius.circular(AppRadius.md),
                ),
                child: Icon(service['icon'] as IconData, color: serviceColor),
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
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.ink),
                    ),
                    if (subtitle.isNotEmpty) Text(subtitle, style: textTheme.bodySmall),
                  ],
                ),
              ),
              const SizedBox(width: 8),
              StatusPill(status: displayStatus, lang: lang),
            ],
          ),
          const SizedBox(height: 14),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: AppColors.background,
              borderRadius: BorderRadius.circular(AppRadius.md),
            ),
            child: Row(
              children: [
                const Icon(Icons.calendar_today_rounded, size: 16, color: AppColors.inkMuted),
                const SizedBox(width: 6),
                Text(
                  DateFormat('EEE, d MMM').format(booking.startTime),
                  style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.ink),
                ),
                const Spacer(),
                const Icon(Icons.schedule_rounded, size: 16, color: AppColors.inkMuted),
                const SizedBox(width: 6),
                Text(
                  '${DateFormat('h a').format(booking.startTime)} – ${DateFormat('h a').format(booking.endTime)}',
                  style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.ink),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Text(tr('total_amount', lang), style: textTheme.bodyMedium),
              const Spacer(),
              Text(
                '₹${booking.totalPrice.toStringAsFixed(0)}',
                style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.ink),
              ),
            ],
          ),
          if (displayStatus == 'pending' && booking.expiresAt != null) ...[
            const SizedBox(height: 10),
            Row(
              children: [
                const Icon(Icons.hourglass_top_rounded, size: 16, color: AppColors.warning),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${tr('awaiting_owner', lang)} ${DateFormat('h:mm a, d MMM').format(booking.expiresAt!)}',
                    style: const TextStyle(fontSize: 13, color: AppColors.warning, fontWeight: FontWeight.w500),
                  ),
                ),
              ],
            ),
          ],
          if (booking.status == 'cancelled' && booking.cancelledBy != null) ...[
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: AppColors.dangerSoft,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Text(
                [
                  tr(booking.cancelledBy == 'owner' ? 'cancelled_by_owner' : 'cancelled_by_you', lang),
                  if (booking.cancelReason != null) booking.cancelReason!,
                ].join(': '),
                style: const TextStyle(fontSize: 13, color: AppColors.danger, fontWeight: FontWeight.w500),
              ),
            ),
          ],
          if (booking.status == 'completed') ...[
            const SizedBox(height: 12),
            if (booking.rating != null)
              Row(
                children: [
                  for (var i = 1; i <= 5; i++)
                    Icon(
                      i <= booking.rating! ? Icons.star_rounded : Icons.star_outline_rounded,
                      color: AppColors.accent,
                      size: 20,
                    ),
                  const SizedBox(width: 8),
                  Text(tr('thanks_for_rating', lang), style: textTheme.bodySmall),
                ],
              )
            else
              SizedBox(
                width: double.infinity,
                child: OutlinedButton.icon(
                  onPressed: () => _showRatingSheet(context, booking, lang),
                  icon: const Icon(Icons.star_outline_rounded, color: AppColors.accent),
                  label: Text(tr('rate_this_job', lang)),
                ),
              ),
          ],
          if (isActive) ...[
            const SizedBox(height: 14),
            Row(
              children: [
                if (displayStatus == 'confirmed') ...[
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TrackingScreen(
                            booking: booking,
                            currentUserId: user.uid,
                            currentUserName: userName,
                          ),
                        ),
                      ),
                      style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
                      icon: const Icon(Icons.near_me_rounded, size: 18, color: AppColors.primary),
                      label: Text(tr('track', lang)),
                    ),
                  ),
                  const SizedBox(width: 10),
                ],
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: () => Navigator.push(
                      context,
                      MaterialPageRoute(
                        builder: (_) => ChatScreen(
                          currentUserId: user.uid,
                          currentUserName: userName,
                          otherUserId: booking.ownerId,
                          otherUserName: booking.tractorName,
                        ),
                      ),
                    ),
                    style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
                    icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: AppColors.info),
                    label: Text(tr('chat', lang)),
                  ),
                ),
              ],
            ),
            Center(
              child: BookingService.farmerCanCancel(booking, now)
                  ? Column(
                      children: [
                        if (booking.status == 'confirmed')
                          Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: Text(
                              '${tr('free_cancel_until', lang)} ${DateFormat('h:mm a, d MMM').format(BookingService.farmerCancelDeadline(booking))}',
                              style: textTheme.bodySmall,
                            ),
                          ),
                        TextButton(
                          onPressed: () => _cancelBooking(context, booking, lang),
                          style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                          child: Text(tr('cancel_booking', lang)),
                        ),
                      ],
                    )
                  : Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(tr('cancel_closed', lang), textAlign: TextAlign.center, style: textTheme.bodySmall),
                    ),
            ),
          ],
        ],
      ),
    );
  }

  Future<void> _showRatingSheet(BuildContext context, Booking booking, String lang) async {
    var stars = 0;
    final reviewController = TextEditingController();
    final messenger = ScaffoldMessenger.of(context);

    final submitted = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(20, 24, 20, 20 + MediaQuery.of(sheetContext).viewInsets.bottom),
        child: StatefulBuilder(
          builder: (context, setSheetState) => Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(tr('rate_this_job', lang), style: Theme.of(context).textTheme.titleLarge),
              const SizedBox(height: 4),
              Text(booking.tractorName, style: Theme.of(context).textTheme.bodyMedium),
              const SizedBox(height: 16),
              Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  for (var i = 1; i <= 5; i++)
                    IconButton(
                      iconSize: 40,
                      onPressed: () => setSheetState(() => stars = i),
                      icon: Icon(
                        i <= stars ? Icons.star_rounded : Icons.star_outline_rounded,
                        color: AppColors.accent,
                      ),
                    ),
                ],
              ),
              const SizedBox(height: 12),
              TextField(
                controller: reviewController,
                maxLines: 3,
                maxLength: 300,
                decoration: InputDecoration(hintText: tr('review_hint', lang)),
              ),
              const SizedBox(height: 8),
              SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: stars == 0 ? null : () => Navigator.pop(context, true),
                  child: Text(tr('submit', lang)),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    if (submitted == true) {
      try {
        await BookingService().rate(booking, stars, reviewController.text);
        messenger.showSnackBar(SnackBar(content: Text(tr('thanks_for_rating', lang))));
      } catch (e) {
        messenger.showSnackBar(SnackBar(content: Text('Could not save rating: $e')));
      }
    }
    reviewController.dispose();
  }

  Future<void> _cancelBooking(BuildContext context, Booking booking, String lang) async {
    final messenger = ScaffoldMessenger.of(context);
    final reason = await showCancelReasonSheet(
      context,
      lang: lang,
      title: tr('cancel_booking_title', lang),
      message: tr('cancel_booking_confirm', lang),
      reasonKeys: const ['reason_plans_changed', 'reason_found_other', 'reason_weather', 'reason_mistake'],
      confirmLabel: tr('yes_cancel', lang),
    );
    if (reason == null) return;

    try {
      await BookingService().cancel(booking, by: 'farmer', reason: reason);
      messenger.showSnackBar(SnackBar(content: Text(tr('booking_cancelled', lang))));
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('${tr('failed_to_cancel', lang)}: $e')));
      return;
    }

    try {
      await NotificationService().createNotification(
        userId: booking.ownerId,
        title: 'Booking cancelled',
        message: '${user.name ?? 'The farmer'} cancelled ${booking.tractorName} on '
            '${DateFormat('d MMM, h a').format(booking.startTime)}. Reason: $reason',
        type: 'booking_cancelled',
        bookingId: booking.id,
      );
    } catch (_) {}
  }
}
