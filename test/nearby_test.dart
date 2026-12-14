import 'package:flutter_test/flutter_test.dart';
import 'package:hello_farmer/utils/nearby.dart';

void main() {
  double distance(int km) => km * 1000.0;

  test('returns items within the radius, nearest first', () {
    final result = nearestWithFallback([30, 5, 80, 12], distance, radiusMeters: 50000);

    expect(result.items, [5, 12, 30]);
    expect(result.outsideRadius, isFalse);
  });

  test('falls back to the nearest items when none are within the radius', () {
    final result = nearestWithFallback([300, 90, 120], distance, radiusMeters: 50000, fallbackLimit: 2);

    expect(result.items, [90, 120]);
    expect(result.outsideRadius, isTrue);
  });

  test('is empty without fallback when there is nothing at all', () {
    final result = nearestWithFallback(<int>[], distance, radiusMeters: 50000);

    expect(result.items, isEmpty);
    expect(result.outsideRadius, isFalse);
  });
}
