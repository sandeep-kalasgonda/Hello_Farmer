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
import 'package:hello_farmer/utils/translations.dart';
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

  Future<void> _updateStatus(BuildContext context, Booking booking, String status) async {
    final messenger = ScaffoldMessenger.of(context);
    final bookings = BookingService();
    try {
      switch (status) {
        case 'confirmed':
          await bookings.confirm(booking);
        case 'cancelled':
          await bookings.cancel(booking);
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
      } else if (status == 'completed') {
        await LocationService().stopTracking(booking.id);
      }
    } catch (e) {
      messenger.showSnackBar(SnackBar(content: Text('Location tracking unavailable: $e')));
    }

    try {
      await NotificationService().createNotification(
        userId: booking.userId,
        title: _statusTitles[status]!,
        message: 'Your booking for ${booking.tractorName} has been ${_statusVerbs[status]}',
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

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(tr('booking_requests', lang)),
        elevation: 0,
      ),
      body: StreamBuilder<QuerySnapshot>(
        stream: FirebaseFirestore.instance
            .collection('bookings')
            .where('ownerId', isEqualTo: userId)
            .where('status', whereIn: ['pending', 'confirmed'])
            .snapshots(),
        builder: (context, snapshot) {
          if (!snapshot.hasData) {
            return LoadingWidget(message: tr('loading', lang));
          }

          final bookings = snapshot.data!.docs;

          if (bookings.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.inbox, size: 80, color: Colors.grey[400]),
                  const SizedBox(height: 16),
                  Text(tr('no_requests', lang), style: TextStyle(fontSize: 18, color: Colors.grey[600])),
                ],
              ),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: bookings.length,
            itemBuilder: (context, index) {
              final booking = bookings[index];
              final data = booking.data() as Map<String, dynamic>;
              final date = (data['startTime'] as Timestamp?)?.toDate() ?? DateTime.now();
              final isPending = data['status'] == 'pending';

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Expanded(
                            child: Text(data['tractorName'] ?? '', style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 16)),
                          ),
                          StatusPill(
                            status: Booking.fromFirestore(booking).displayStatusAt(DateTime.now()),
                            lang: lang,
                          ),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text('${tr('service', lang)}: ${data['serviceType'] != null ? tr(data['serviceType'], lang) : 'N/A'}', style: TextStyle(color: Colors.grey[600])),
                      Text('${tr('date', lang)}: ${DateFormat('dd MMM yyyy').format(date)}', style: TextStyle(color: Colors.grey[600])),
                      Text('${tr('time', lang)}: ${DateFormat('HH:mm').format(date)} - ${DateFormat('HH:mm').format((data['endTime'] as Timestamp?)?.toDate() ?? DateTime.now())}', style: TextStyle(color: Colors.grey[600])),
                      Text('${tr('field_size', lang)}: ${data['fieldSize']?.toStringAsFixed(1) ?? 0} ${tr('acres', lang)}', style: TextStyle(color: Colors.grey[600])),
                      const SizedBox(height: 8),
                      Text('₹${data['totalPrice']}', style: TextStyle(color: Colors.green[700], fontWeight: FontWeight.bold, fontSize: 18)),
                      if (isPending) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton(
                                onPressed: () => _updateStatus(context, Booking.fromFirestore(booking), 'cancelled'),
                                style: OutlinedButton.styleFrom(
                                  foregroundColor: Colors.red,
                                  side: const BorderSide(color: Colors.red),
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                child: Text(tr('reject', lang)),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: ElevatedButton(
                                onPressed: () => _updateStatus(context, Booking.fromFirestore(booking), 'confirmed'),
                                style: ElevatedButton.styleFrom(
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                                ),
                                child: Text(tr('accept', lang)),
                              ),
                            ),
                          ],
                        ),
                      ] else ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {
                                  // Create a temporary Booking object for tracking
                                  final tempBooking = {
                                    'id': booking.id,
                                    'tractorName': data['tractorName'] ?? '',
                                    'status': data['status'] ?? '',
                                    'fieldLocation': data['fieldLocation'],
                                    'userId': data['userId'] ?? '',
                                    'ownerId': userId ?? '',
                                  };
                                  
                                  Navigator.push(
                                    context,
                                    MaterialPageRoute(
                                      builder: (_) => TrackingScreen(
                                        booking: Booking(
                                          id: tempBooking['id'] as String,
                                          tractorId: '',
                                          tractorName: tempBooking['tractorName'] as String,
                                          userId: tempBooking['userId'] as String,
                                          ownerId: tempBooking['ownerId'] as String,
                                          startTime: date,
                                          endTime: (data['endTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
                                          totalPrice: (data['totalPrice'] ?? 0).toDouble(),
                                          status: tempBooking['status'] as String,
                                          fieldLocation: tempBooking['fieldLocation'] as GeoPoint?,
                                          fieldSize: (data['fieldSize'] ?? 0).toDouble(),
                                        ),
                                        currentUserId: userId ?? '',
                                        currentUserName: myName,
                                      ),
                                    ),
                                  );
                                },
                                icon: const Icon(Icons.location_on),
                                label: const Text('Track'),
                                style: OutlinedButton.styleFrom(foregroundColor: Colors.green[700]),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => ChatScreen(
                                      currentUserId: userId ?? '',
                                      currentUserName: myName,
                                      otherUserId: data['userId'] ?? '',
                                      otherUserName: tr('farmer', lang),
                                    ),
                                  ),
                                ),
                                icon: const Icon(Icons.chat),
                                label: const Text('Chat'),
                                style: OutlinedButton.styleFrom(foregroundColor: Colors.blue[700]),
                              ),
                            ),
                          ],
                        ),
                        const SizedBox(height: 8),
                        SizedBox(
                          width: double.infinity,
                          child: ElevatedButton.icon(
                            onPressed: () => _updateStatus(context, Booking.fromFirestore(booking), 'completed'),
                            icon: const Icon(Icons.task_alt),
                            label: const Text('Mark Completed'),
                            style: ElevatedButton.styleFrom(
                              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(8)),
                            ),
                          ),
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
}
