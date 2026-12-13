import 'package:flutter/material.dart';
import 'package:hello_farmer/models/booking.dart';
import 'package:hello_farmer/models/user.dart';
import 'package:hello_farmer/services/booking_service.dart';
import 'package:hello_farmer/services/database.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/loading_widget.dart';
import 'package:hello_farmer/widgets/ui.dart';
import 'package:hello_farmer/screens/tracking_screen.dart';
import 'package:hello_farmer/screens/chat_screen.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

class MyBookingsScreen extends StatelessWidget {
  final CustomUser user;

  const MyBookingsScreen({super.key, required this.user});

  @override
  Widget build(BuildContext context) {
    final db = DatabaseService();
    final lang = Provider.of<LanguageService>(context).locale.languageCode;

    return Scaffold(
      backgroundColor: Colors.white,
      appBar: AppBar(
        title: Text(tr('my_bookings', lang)),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 0,
      ),
      body: StreamBuilder<List<Booking>>(
        stream: db.getBookings(user.uid),
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return LoadingWidget(message: tr('loading', lang));
          }
          if (snapshot.hasError) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.error_outline, size: 60, color: Colors.red[300]),
                  const SizedBox(height: 16),
                  const Text('Something went wrong.'),
                ],
              ),
            );
          }
          if (!snapshot.hasData || snapshot.data!.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.event_busy, size: 80, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(
                    tr('no_bookings', lang),
                    style: TextStyle(fontSize: 18, color: Colors.grey[600]),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    'Book a tractor to see it here',
                    style: TextStyle(color: Colors.grey[500]),
                  ),
                ],
              ),
            );
          }

          final bookings = snapshot.data!;

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: bookings.length,
            itemBuilder: (context, index) {
              final booking = bookings[index];
              final displayStatus = booking.displayStatusAt(DateTime.now());
              final statusColor = displayStatus == 'confirmed'
                  ? Colors.green
                  : displayStatus == 'completed'
                      ? Colors.blue
                      : displayStatus == 'cancelled'
                          ? Colors.red
                          : displayStatus == 'expired'
                              ? Colors.grey
                              : Colors.orange;
              final canCancel = displayStatus == 'pending' || displayStatus == 'confirmed';

              return Container(
                margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.grey[200]!),
                ),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 4,
                            height: 40,
                            decoration: BoxDecoration(
                              color: statusColor,
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  booking.tractorName,
                                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '${booking.fieldSize?.toStringAsFixed(1) ?? '0'} acres',
                                  style: TextStyle(color: Colors.grey[600], fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                          StatusPill(status: displayStatus, lang: lang),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Icon(Icons.calendar_today_outlined, size: 14, color: Colors.grey[600]),
                          const SizedBox(width: 6),
                          Text(
                            DateFormat('MMM dd, yyyy').format(booking.startTime),
                            style: TextStyle(color: Colors.grey[700], fontSize: 13),
                          ),
                          const SizedBox(width: 16),
                          Icon(Icons.access_time_outlined, size: 14, color: Colors.grey[600]),
                          const SizedBox(width: 6),
                          Text(
                            DateFormat.jm().format(booking.startTime),
                            style: TextStyle(color: Colors.grey[700], fontSize: 13),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Divider(height: 1, color: Colors.grey[200]),
                      const SizedBox(height: 12),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            tr('total_amount', lang),
                            style: TextStyle(color: Colors.grey[600], fontSize: 13),
                          ),
                          Text(
                            '₹${booking.totalPrice.toStringAsFixed(0)}',
                            style: const TextStyle(
                              fontSize: 18,
                              fontWeight: FontWeight.bold,
                              color: Colors.black,
                            ),
                          ),
                        ],
                      ),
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
                              Text(tr('thanks_for_rating', lang), style: Theme.of(context).textTheme.bodySmall),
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
                      if (canCancel) ...[
                        const SizedBox(height: 16),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => TrackingScreen(
                                      booking: booking,
                                      currentUserId: user.uid,
                                      currentUserName: user.name ?? user.email ?? 'User',
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.location_on_outlined, size: 16),
                                label: const Text('Track', style: TextStyle(fontSize: 13)),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.green[700],
                                  side: BorderSide(color: Colors.green[200]!),
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ChatScreen(
                                      currentUserId: user.uid,
                                      currentUserName: user.name ?? user.email ?? 'User',
                                      otherUserId: booking.ownerId,
                                      otherUserName: booking.tractorName,
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.chat_bubble_outline, size: 16),
                                label: const Text('Chat', style: TextStyle(fontSize: 13)),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.blue[700],
                                  side: BorderSide(color: Colors.blue[200]!),
                                  padding: const EdgeInsets.symmetric(vertical: 10),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        TextButton(
                          onPressed: () => _cancelBooking(context, booking, lang),
                          style: TextButton.styleFrom(
                            foregroundColor: Colors.red,
                            padding: const EdgeInsets.symmetric(vertical: 8),
                          ),
                          child: Text(tr('cancel_booking', lang), style: const TextStyle(fontSize: 13)),
                        ),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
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
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('cancel_booking_title', lang)),
        content: Text(tr('cancel_booking_confirm', lang)),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: Text(tr('no', lang)),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
            child: Text(tr('yes_cancel', lang)),
          ),
        ],
      ),
    );

    if (confirmed != true) return;

    try {
      await BookingService().cancel(booking);

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(tr('booking_cancelled', lang)),
            backgroundColor: Colors.orange,
          ),
        );
      }
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${tr('failed_to_cancel', lang)}: $e')),
        );
      }
    }
  }
}
