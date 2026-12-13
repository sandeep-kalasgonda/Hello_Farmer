import 'package:flutter_test/flutter_test.dart';
import 'package:hello_farmer/services/booking_service.dart';
import 'package:hello_farmer/utils/booking_slots.dart';

void main() {
  final day = DateTime(2030, 5, 10);

  Map<String, dynamic> slotAt(List<Map<String, dynamic>> slots, int hour) =>
      slots.firstWhere((s) => s['hour'] == hour);

  test('generates hourly slots from 06:00 to 19:00', () {
    final slots = buildTimeSlots(day, {});

    expect(slots, hasLength(14));
    expect(slots.first['time'], '06:00');
    expect(slots.last['time'], '19:00');
    expect(slots.every((s) => s['isBooked'] == false && s['isPast'] == false), isTrue);
  });

  test('marks every locked hour of a booking as taken', () {
    final taken = BookingService.hourStarts(DateTime(2030, 5, 10, 9), DateTime(2030, 5, 10, 12)).toSet();
    final slots = buildTimeSlots(day, taken);

    expect(slotAt(slots, 8)['isBooked'], isFalse);
    expect(slotAt(slots, 9)['isBooked'], isTrue);
    expect(slotAt(slots, 10)['isBooked'], isTrue);
    expect(slotAt(slots, 11)['isBooked'], isTrue);
    expect(slotAt(slots, 12)['isBooked'], isFalse, reason: 'booking ends exactly at 12:00');
  });

  test('ignores taken hours on other days', () {
    final slots = buildTimeSlots(day, {DateTime(2030, 5, 11, 9)});

    expect(slots.any((s) => s['isBooked'] == true), isFalse);
  });

  test('marks slots that already started as past', () {
    final slots = buildTimeSlots(day, {}, now: DateTime(2030, 5, 10, 10, 30));

    expect(slotAt(slots, 9)['isPast'], isTrue);
    expect(slotAt(slots, 10)['isPast'], isTrue);
    expect(slotAt(slots, 11)['isPast'], isFalse);
  });
}
