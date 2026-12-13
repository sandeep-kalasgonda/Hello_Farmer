const int slotStartHour = 6;
const int slotEndHour = 20;

/// Hourly slots for [date] between [slotStartHour] and [slotEndHour]. A slot is
/// `isBooked` when its start is in [takenHourStarts] and `isPast` when it
/// starts before [now].
List<Map<String, dynamic>> buildTimeSlots(
  DateTime date,
  Set<DateTime> takenHourStarts, {
  DateTime? now,
}) {
  final slots = <Map<String, dynamic>>[];
  for (int hour = slotStartHour; hour < slotEndHour; hour++) {
    final slotStart = DateTime(date.year, date.month, date.day, hour);

    slots.add({
      'time': '${hour.toString().padLeft(2, '0')}:00',
      'hour': hour,
      'start': slotStart,
      'isBooked': takenHourStarts.contains(slotStart),
      'isPast': now != null && slotStart.isBefore(now),
    });
  }
  return slots;
}
