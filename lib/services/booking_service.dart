import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hello_farmer/models/booking.dart';

/// Thrown when an hour the farmer picked was taken by someone else first.
class SlotTakenException implements Exception {
  @override
  String toString() => 'One or more of the selected hours were just booked by someone else.';
}

/// Thrown when an owner tries to accept a request whose hours were released.
class RequestExpiredException implements Exception {
  @override
  String toString() => 'This request expired and its hours may have been booked by someone else.';
}

/// Bookings plus per-hour slot locks at `tractors/{id}/slots/{yyyyMMddHH}`.
///
/// A booking and its slot docs are written in one batch. Security rules only
/// allow creating a slot that doesn't exist (or whose pending hold expired),
/// so two farmers can never both get the same hour.
class BookingService {
  /// How long an unanswered request keeps its hours reserved.
  static const pendingHold = Duration(hours: 12);

  /// Farmers can cancel a confirmed booking until this long before it starts
  /// (mirrored in firestore.rules).
  static const farmerCancelCutoff = Duration(hours: 2);

  final FirebaseFirestore _db;

  BookingService({FirebaseFirestore? db}) : _db = db ?? FirebaseFirestore.instance;

  static String _two(int n) => n.toString().padLeft(2, '0');

  static String dayKey(DateTime d) => '${d.year}${_two(d.month)}${_two(d.day)}';

  static String slotId(DateTime hourStart) => '${dayKey(hourStart)}${_two(hourStart.hour)}';

  /// Start of every whole hour in [start, end).
  static List<DateTime> hourStarts(DateTime start, DateTime end) {
    final first = DateTime(start.year, start.month, start.day, start.hour);
    return [
      for (var h = first; h.isBefore(end); h = h.add(const Duration(hours: 1))) h,
    ];
  }

  /// When a new request's hold lapses: [pendingHold] from now, but never after
  /// the work would have started.
  static DateTime holdExpiry(DateTime now, DateTime startTime) {
    final byHold = now.add(pendingHold);
    return byHold.isBefore(startTime) ? byHold : startTime;
  }

  /// Whether a slot doc still blocks its hour.
  static bool slotBlocks(Map<String, dynamic> slot, DateTime now) {
    final holdUntil = (slot['holdUntil'] as Timestamp?)?.toDate();
    return holdUntil == null || holdUntil.isAfter(now);
  }

  /// Last moment the farmer may cancel [booking] themselves.
  static DateTime farmerCancelDeadline(Booking booking) => booking.startTime.subtract(farmerCancelCutoff);

  static bool farmerCanCancel(Booking booking, DateTime now) =>
      booking.status == 'pending' ||
      (booking.status == 'confirmed' && now.isBefore(farmerCancelDeadline(booking)));

  CollectionReference<Map<String, dynamic>> _slots(String tractorId) =>
      _db.collection('tractors').doc(tractorId).collection('slots');

  /// Hour starts on [day] that are confirmed or held by an unexpired request.
  Future<Set<DateTime>> takenHours(String tractorId, DateTime day) async {
    final snapshot = await _slots(tractorId).where('day', isEqualTo: dayKey(day)).get();
    final now = DateTime.now();
    return {
      for (final doc in snapshot.docs)
        if (slotBlocks(doc.data(), now)) (doc.data()['start'] as Timestamp).toDate(),
    };
  }

  /// Day keys from [from] to [to] (inclusive) that have at least one booked or held hour.
  Future<Set<String>> bookedDays(String tractorId, DateTime from, DateTime to) async {
    final snapshot = await _slots(tractorId)
        .where('day', isGreaterThanOrEqualTo: dayKey(from))
        .where('day', isLessThanOrEqualTo: dayKey(to))
        .get();
    final now = DateTime.now();
    return {
      for (final doc in snapshot.docs)
        if (slotBlocks(doc.data(), now)) doc.data()['day'] as String,
    };
  }

  /// Owner marks [day] unavailable (or available again) for new bookings.
  Future<void> setDayBlocked(String tractorId, DateTime day, bool blocked) {
    return _db.collection('tractors').doc(tractorId).update({
      'blockedDays': blocked ? FieldValue.arrayUnion([dayKey(day)]) : FieldValue.arrayRemove([dayKey(day)]),
    });
  }

  /// Saves [booking] (its `id` is ignored) and locks its hours. Returns the new booking id.
  Future<String> createBooking(Booking booking) async {
    final now = DateTime.now();
    final expiresAt = holdExpiry(now, booking.startTime);
    final bookingRef = _db.collection('bookings').doc();
    final batch = _db.batch();

    batch.set(bookingRef, {
      ...booking.toMap(),
      'status': 'pending',
      'expiresAt': Timestamp.fromDate(expiresAt),
      'createdAt': FieldValue.serverTimestamp(),
    });
    for (final hour in hourStarts(booking.startTime, booking.endTime)) {
      batch.set(_slots(booking.tractorId).doc(slotId(hour)), {
        'bookingId': bookingRef.id,
        'userId': booking.userId,
        'ownerId': booking.ownerId,
        'day': dayKey(hour),
        'start': Timestamp.fromDate(hour),
        'holdUntil': Timestamp.fromDate(expiresAt),
      });
    }

    try {
      await batch.commit();
    } on FirebaseException catch (e) {
      // Rules reject the whole batch if any hour is already locked.
      if (e.code == 'permission-denied') throw SlotTakenException();
      rethrow;
    }
    return bookingRef.id;
  }

  /// Owner accepts: confirms the booking and makes its hour locks permanent.
  Future<void> confirm(Booking booking) async {
    final bookingRef = _db.collection('bookings').doc(booking.id);
    final slotRefs = [
      for (final hour in hourStarts(booking.startTime, booking.endTime))
        _slots(booking.tractorId).doc(slotId(hour)),
    ];

    await _db.runTransaction((tx) async {
      final slots = [for (final ref in slotRefs) await tx.get(ref)];
      // Legacy bookings made before slot locks have no slot docs to check.
      final ownsAll = slots.every((s) => !s.exists || s.data()!['bookingId'] == booking.id);
      if (!ownsAll) throw RequestExpiredException();

      tx.update(bookingRef, {'status': 'confirmed'});
      for (final slot in slots) {
        if (slot.exists) tx.update(slot.reference, {'holdUntil': null});
      }
    });
  }

  /// Rejecting or cancelling frees the booking's hours. [by] is 'farmer' or 'owner'.
  Future<void> cancel(Booking booking, {required String by, String? reason}) async {
    await _db.collection('bookings').doc(booking.id).update({
      'status': 'cancelled',
      'cancelledBy': by,
      if (reason != null && reason.trim().isNotEmpty) 'cancelReason': reason.trim(),
      'cancelledAt': FieldValue.serverTimestamp(),
    });

    for (final hour in hourStarts(booking.startTime, booking.endTime)) {
      final ref = _slots(booking.tractorId).doc(slotId(hour));
      try {
        final slot = await ref.get();
        if (slot.exists && slot.data()!['bookingId'] == booking.id) await ref.delete();
      } on FirebaseException {
        // Another booking already took over this hour; nothing to free.
      }
    }
  }

  /// Owner finishes the job; counts toward the tractor's completed trips.
  Future<void> complete(Booking booking) async {
    final batch = _db.batch();
    batch.update(_db.collection('bookings').doc(booking.id), {'status': 'completed'});
    batch.update(_db.collection('tractors').doc(booking.tractorId), {
      'totalBookings': FieldValue.increment(1),
    });
    await batch.commit();
  }

  /// Farmer rates a completed booking once; updates the tractor's average.
  Future<void> rate(Booking booking, int stars, String review) async {
    final rating = max(1, min(5, stars));
    final batch = _db.batch();
    batch.update(_db.collection('bookings').doc(booking.id), {
      'rating': rating,
      if (review.trim().isNotEmpty) 'review': review.trim(),
      'ratedAt': FieldValue.serverTimestamp(),
    });
    batch.update(_db.collection('tractors').doc(booking.tractorId), {
      'ratingSum': FieldValue.increment(rating),
      'ratingCount': FieldValue.increment(1),
      'lastRatedBooking': booking.id,
    });
    await batch.commit();
  }
}
