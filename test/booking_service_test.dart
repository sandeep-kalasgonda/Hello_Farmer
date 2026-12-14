import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_farmer/models/booking.dart';
import 'package:hello_farmer/services/booking_service.dart';

Booking _booking({required String status, DateTime? expiresAt}) => Booking(
      id: 'b',
      tractorId: 't',
      userId: 'u',
      ownerId: 'o',
      startTime: DateTime(2030, 5, 10, 9),
      endTime: DateTime(2030, 5, 10, 12),
      totalPrice: 0,
      status: status,
      expiresAt: expiresAt,
    );

void main() {
  group('farmer cancellation window', () {
    final start = DateTime(2030, 5, 10, 9);

    test('pending requests can always be withdrawn', () {
      expect(BookingService.farmerCanCancel(_booking(status: 'pending'), start), isTrue);
    });

    test('confirmed bookings close 2 hours before the start', () {
      final booking = _booking(status: 'confirmed');
      expect(BookingService.farmerCancelDeadline(booking), DateTime(2030, 5, 10, 7));
      expect(BookingService.farmerCanCancel(booking, DateTime(2030, 5, 10, 6, 59)), isTrue);
      expect(BookingService.farmerCanCancel(booking, DateTime(2030, 5, 10, 7)), isFalse);
    });

    test('finished or cancelled bookings cannot be cancelled', () {
      expect(BookingService.farmerCanCancel(_booking(status: 'completed'), DateTime(2030)), isFalse);
      expect(BookingService.farmerCanCancel(_booking(status: 'cancelled'), DateTime(2030)), isFalse);
    });
  });

  group('slot ids', () {
    test('are zero-padded and sortable by time', () {
      expect(BookingService.slotId(DateTime(2030, 1, 5, 7)), '2030010507');
      expect(BookingService.dayKey(DateTime(2030, 12, 31, 23)), '20301231');
    });

    test('hourStarts lists each whole hour in [start, end)', () {
      final hours = BookingService.hourStarts(DateTime(2030, 5, 10, 9), DateTime(2030, 5, 10, 12));

      expect(hours, [
        DateTime(2030, 5, 10, 9),
        DateTime(2030, 5, 10, 10),
        DateTime(2030, 5, 10, 11),
      ]);
    });

    test('hourStarts is empty for an empty range', () {
      final t = DateTime(2030, 5, 10, 9);
      expect(BookingService.hourStarts(t, t), isEmpty);
    });
  });

  group('pending holds', () {
    test('last 12 hours for bookings far in the future', () {
      final now = DateTime(2030, 5, 1, 8);
      expect(BookingService.holdExpiry(now, DateTime(2030, 5, 10, 9)), DateTime(2030, 5, 1, 20));
    });

    test('never outlast the start of the work', () {
      final now = DateTime(2030, 5, 10, 6);
      final start = DateTime(2030, 5, 10, 9);
      expect(BookingService.holdExpiry(now, start), start);
    });

    test('confirmed slots (no hold) always block', () {
      expect(BookingService.slotBlocks({'holdUntil': null}, DateTime(2030)), isTrue);
    });

    test('held slots block only until the hold lapses', () {
      final slot = {'holdUntil': Timestamp.fromDate(DateTime(2030, 5, 1, 20))};

      expect(BookingService.slotBlocks(slot, DateTime(2030, 5, 1, 19)), isTrue);
      expect(BookingService.slotBlocks(slot, DateTime(2030, 5, 1, 21)), isFalse);
    });
  });

  group('booking expiry', () {
    final expiresAt = DateTime(2030, 5, 1, 20);

    test('an unanswered request shows as expired after its hold', () {
      final booking = _booking(status: 'pending', expiresAt: expiresAt);

      expect(booking.displayStatusAt(DateTime(2030, 5, 1, 19)), 'pending');
      expect(booking.displayStatusAt(DateTime(2030, 5, 1, 21)), 'expired');
    });

    test('answered bookings never expire', () {
      final booking = _booking(status: 'confirmed', expiresAt: expiresAt);
      expect(booking.displayStatusAt(DateTime(2031)), 'confirmed');
    });

    test('legacy bookings without an expiry stay pending', () {
      expect(_booking(status: 'pending').displayStatusAt(DateTime(2031)), 'pending');
    });

    test('expiresAt round-trips through toMap', () {
      final map = _booking(status: 'pending', expiresAt: expiresAt).toMap();
      expect((map['expiresAt'] as Timestamp).toDate(), expiresAt);
    });
  });
}
