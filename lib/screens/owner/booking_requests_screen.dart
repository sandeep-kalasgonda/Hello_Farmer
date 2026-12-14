import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:hello_farmer/models/booking.dart';
import 'package:hello_farmer/models/user.dart';
import 'package:hello_farmer/services/booking_service.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/services/notification_service.dart';
import 'package:hello_farmer/services/location_service.dart';
import 'package:hello_farmer/screens/chat_screen.dart';
import 'package:hello_farmer/screens/tracking_screen.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/cancel_reason_sheet.dart';
import 'package:hello_farmer/widgets/loading_widget.dart';
import 'package:hello_farmer/widgets/ui.dart';
import 'package:provider/provider.dart';
import 'package:intl/intl.dart';

class BookingRequestsScreen extends StatelessWidget {
  const BookingRequestsScreen({super.key});

  static const _statusTitles = {
    'confirmed': 'Booking Accepted',
    'cancelled': 'Booking Rejected',
    'completed': 'Booking Completed',
  };
  static const _statusVerbs = {
    'confirmed': 'accepted',
    'cancelled': 'rejected',
    'completed': 'marked as completed',
  };

  Future<void> _updateStatus(BuildContext context, Booking booking, String status, [String? reason]) async {
    final messenger = ScaffoldMessenger.of(context);
    final bookings = BookingService();
    try {
      switch (status) {
        case 'confirmed':
          await bookings.confirm(booking);
        case 'cancelled':
          await bookings.cancel(booking, by: 'owner', reason: reason);
        case 'completed':
          await bookings.complete(booking);
      }
    } on RequestExpiredException catch (e) {
      messenger.showSnackBar(SnackBar(content: Text(e.toString())));
      return;
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Could not update booking: $e')));
      return;
    }

    // Tracking and notifications are best-effort; the status change already succeeded.
    try {
      if (status == 'confirmed') {
        await LocationService().startTracking(booking.id);
      } else if (status == 'completed' || status == 'cancelled') {
        await LocationService().stopTracking(booking.id);
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Location tracking unavailable: $e')));
    }

    // Cancelling an accepted job reads differently to the farmer than rejecting a request.
    final wasAccepted = status == 'cancelled' && booking.status == 'confirmed';
    try {
      await NotificationService().createNotification(
        userId: booking.userId,
        title: wasAccepted ? 'Booking Cancelled' : _statusTitles[status]!,
        message: 'Your booking for ${booking.tractorName} has been '
            '${wasAccepted ? 'cancelled by the owner' : _statusVerbs[status]}'
            '${reason != null ? '. Reason: $reason' : ''}',
        type: 'booking_$status',
        bookingId: booking.id,
      );
    } catch (_) {}
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;
    final userId = FirebaseAuth.instance.currentUser?.uid;
    final me = Provider.of<CustomUser?>(context);
    final myName = (me?.name?.trim().isNotEmpty ?? false) ? me!.name!.trim() : 'Owner';

    return DefaultTabController(
      length: 2,
      child: Scaffold(
        appBar: AppBar(
          title: Text(tr('booking_requests', lang)),
          bottom: TabBar(
            labelColor: AppColors.primary,
            unselectedLabelColor: AppColors.inkMuted,
            indicatorColor: AppColors.primary,
            labelStyle: const TextStyle(fontWeight: FontWeight.w700),
            tabs: [Tab(text: tr('new_requests', lang)), Tab(text: tr('active_jobs', lang))],
          ),
        ),
        body: StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance
              .collection('bookings')
              .where('ownerId', isEqualTo: userId)
              .where('status', whereIn: ['pending', 'confirmed'])
              .snapshots(),
          builder: (context, snapshot) {
            if (snapshot.hasError) {
              return EmptyState(icon: Icons.error_outline_rounded, title: tr('error', lang), message: '${snapshot.error}');
            }
            if (!snapshot.hasData) {
              return LoadingWidget(message: tr('loading', lang));
            }

            final all = snapshot.data!.docs.map(Booking.fromFirestore).toList()
              ..sort((a, b) => a.startTime.compareTo(b.startTime));
            final pending = all.where((b) => b.status == 'pending').toList();
            final active = all.where((b) => b.status == 'confirmed').toList();

            Widget list(List<Booking> bookings, String emptyKey) {
              if (bookings.isEmpty) {
                return EmptyState(icon: Icons.inbox_rounded, title: tr(emptyKey, lang));
              }
              return ListView.separated(
                padding: const EdgeInsets.all(16),
                itemCount: bookings.length,
                separatorBuilder: (_, __) => const SizedBox(height: 12),
                itemBuilder: (context, index) => _RequestCard(
                  booking: bookings[index],
                  lang: lang,
                  onAction: (status, [reason]) => _updateStatus(context, bookings[index], status, reason),
                  onTrack: () => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => TrackingScreen(
                        booking: bookings[index],
                        currentUserId: userId ?? '',
                        currentUserName: myName,
                      ),
                    ),
                  ),
                  onChat: (farmerName) => Navigator.push(
                    context,
                    MaterialPageRoute(
                      builder: (_) => ChatScreen(
                        currentUserId: userId ?? '',
                        currentUserName: myName,
                        otherUserId: bookings[index].userId,
                        otherUserName: farmerName,
                      ),
                    ),
                  ),
                ),
              );
            }

            return TabBarView(
              children: [
                list(pending, 'no_requests'),
                list(active, 'no_active_jobs'),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _RequestCard extends StatefulWidget {
  final Booking booking;
  final String lang;
  final Future<void> Function(String status, [String? reason]) onAction;
  final VoidCallback onTrack;
  final void Function(String farmerName) onChat;

  const _RequestCard({
    required this.booking,
    required this.lang,
    required this.onAction,
    required this.onTrack,
    required this.onChat,
  });

  @override
  State<_RequestCard> createState() => _RequestCardState();
}

class _RequestCardState extends State<_RequestCard> {
  late final Future<DocumentSnapshot<Map<String, dynamic>>> _farmer =
      FirebaseFirestore.instance.collection('users').doc(widget.booking.userId).get();
  bool _busy = false;

  Future<void> _act(String status, [String? reason]) async {
    setState(() => _busy = true);
    await widget.onAction(status, reason);
    if (mounted) setState(() => _busy = false);
  }

  Future<void> _cancelWithReason({required bool isReject}) async {
    final lang = widget.lang;
    final reason = await showCancelReasonSheet(
      context,
      lang: lang,
      title: tr(isReject ? 'reject_request' : 'cancel_job', lang),
      message: tr(isReject ? 'reject_message' : 'cancel_job_message', lang),
      reasonKeys: const ['reason_not_available', 'reason_too_far', 'reason_repair', 'reason_weather'],
      confirmLabel: tr(isReject ? 'reject' : 'cancel_job', lang),
    );
    if (reason != null) await _act('cancelled', reason);
  }

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;
    final lang = widget.lang;
    final now = DateTime.now();
    final displayStatus = booking.displayStatusAt(now);
    final isPending = booking.status == 'pending';
    final textTheme = Theme.of(context).textTheme;

    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: FutureBuilder<DocumentSnapshot<Map<String, dynamic>>>(
        future: _farmer,
        builder: (context, snapshot) {
          final name = (snapshot.data?.data()?['name'] as String?)?.trim();
          final farmerName = (name == null || name.isEmpty) ? tr('farmer', lang) : name;

          return Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  CircleAvatar(
                    radius: 22,
                    backgroundColor: AppColors.primarySoft,
                    child: Text(
                      farmerName[0].toUpperCase(),
                      style: const TextStyle(color: AppColors.primaryDark, fontWeight: FontWeight.w700, fontSize: 18),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          farmerName,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.ink),
                        ),
                        Text(booking.tractorName, maxLines: 1, overflow: TextOverflow.ellipsis, style: textTheme.bodySmall),
                      ],
                    ),
                  ),
                  StatusPill(status: displayStatus, lang: lang),
                ],
              ),
              const SizedBox(height: 14),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: [
                  if (booking.serviceType != null)
                    Pill(
                      label: tr(booking.serviceType!, lang),
                      color: AppColors.primaryDark,
                      background: AppColors.primarySoft,
                      icon: Icons.agriculture_rounded,
                    ),
                  if (booking.fieldSize != null)
                    Pill(
                      label: '${booking.fieldSize!.toStringAsFixed(1)} ${tr('acres', lang)}',
                      color: AppColors.inkMuted,
                      background: AppColors.background,
                      icon: Icons.landscape_rounded,
                    ),
                ],
              ),
              const SizedBox(height: 12),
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
                  if (isPending && booking.expiresAt != null)
                    Expanded(
                      child: Text(
                        displayStatus == 'expired'
                            ? tr('request_expired_hint', lang)
                            : '${tr('respond_by', lang)} ${DateFormat('h:mm a, d MMM').format(booking.expiresAt!)}',
                        style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w500,
                          color: displayStatus == 'expired' ? AppColors.inkMuted : AppColors.warning,
                        ),
                      ),
                    )
                  else
                    const Spacer(),
                  Text(
                    '₹${booking.totalPrice.toStringAsFixed(0)}',
                    style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.ink),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              if (isPending)
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: _busy ? null : () => _cancelWithReason(isReject: true),
                        style: OutlinedButton.styleFrom(foregroundColor: AppColors.danger),
                        child: Text(tr('reject', lang)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: _busy ? null : () => _act('confirmed'),
                        child: Text(tr('accept', lang)),
                      ),
                    ),
                  ],
                )
              else ...[
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: widget.onTrack,
                        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
                        icon: const Icon(Icons.near_me_rounded, size: 18, color: AppColors.primary),
                        label: Text(tr('track', lang)),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => widget.onChat(farmerName),
                        style: OutlinedButton.styleFrom(padding: const EdgeInsets.symmetric(vertical: 12)),
                        icon: const Icon(Icons.chat_bubble_outline_rounded, size: 18, color: AppColors.info),
                        label: Text(tr('chat', lang)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton.icon(
                    onPressed: _busy ? null : () => _act('completed'),
                    icon: const Icon(Icons.task_alt_rounded),
                    label: Text(tr('mark_completed', lang)),
                  ),
                ),
                Center(
                  child: TextButton(
                    onPressed: _busy ? null : () => _cancelWithReason(isReject: false),
                    style: TextButton.styleFrom(foregroundColor: AppColors.danger),
                    child: Text(tr('cancel_job', lang)),
                  ),
                ),
              ],
            ],
          );
        },
      ),
    );
  }
}
