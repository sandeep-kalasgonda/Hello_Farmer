import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:hello_farmer/enums/user_role.dart';
import 'package:hello_farmer/models/booking.dart';
import 'package:hello_farmer/models/tractor.dart';
import 'package:hello_farmer/models/user.dart';

Tractor _tractor({
  List<String> services = const [],
  Map<String, double> servicePrices = const {},
  double ratingSum = 0,
  int ratingCount = 0,
  double legacyRating = 0,
}) =>
    Tractor(
      id: 't',
      name: 'Mahindra 575',
      type: '',
      pricePerHour: 500,
      location: const GeoPoint(0, 0),
      imageUrl: '',
      ownerId: 'o',
      description: '',
      services: services,
      servicePrices: servicePrices,
      ratingSum: ratingSum,
      ratingCount: ratingCount,
      legacyRating: legacyRating,
    );

void main() {
  group('Tractor', () {
    test('offers only the services its owner picked', () {
      final tractor = _tractor(services: ['plowing', 'seeding']);

      expect(tractor.offers('Plowing'), isTrue);
      expect(tractor.offers('Harvesting'), isFalse);
    });

    test('tractors without a service list are offered for every job', () {
      expect(_tractor().offers('Harvesting'), isTrue);
    });

    test('uses the per-service price, falling back to the hourly rate', () {
      final tractor = _tractor(servicePrices: {'plowing': 650});

      expect(tractor.priceFor('Plowing'), 650);
      expect(tractor.priceFor('Seeding'), 500);
      expect(tractor.priceFor(null), 500);
    });

    test('rating is the average of real ratings', () {
      expect(_tractor(ratingSum: 9, ratingCount: 2).rating, 4.5);
    });

    test('falls back to the stored rating when nobody has rated yet', () {
      expect(_tractor(legacyRating: 4.2).rating, 4.2);
    });
  });
  group('UserRole.fromString', () {
    test('parses known roles case-insensitively', () {
      expect(UserRole.fromString('farmer'), UserRole.farmer);
      expect(UserRole.fromString('OWNER'), UserRole.owner);
      expect(UserRole.fromString('Both'), UserRole.both);
    });

    test('falls back to farmer for unknown values', () {
      expect(UserRole.fromString('admin'), UserRole.farmer);
    });
  });

  group('CustomUser', () {
    test('fromMap reads profile fields and role', () {
      final user = CustomUser.fromMap(
        {'email': 'a@b.com', 'name': 'Ravi', 'phone': '+911234567890', 'role': 'owner'},
        'uid1',
      );

      expect(user.uid, 'uid1');
      expect(user.name, 'Ravi');
      expect(user.phone, '+911234567890');
      expect(user.role, UserRole.owner);
    });

    test('fromMap defaults role to farmer', () {
      expect(CustomUser.fromMap({}, 'uid1').role, UserRole.farmer);
    });

    test('toMap round-trips through fromMap', () {
      final original = CustomUser(uid: 'u', email: 'e@x.com', name: 'N', phone: 'p', role: UserRole.both);
      final copy = CustomUser.fromMap(original.toMap(), 'u');

      expect(copy.email, original.email);
      expect(copy.name, original.name);
      expect(copy.phone, original.phone);
      expect(copy.role, original.role);
    });
  });

  group('Booking.toMap', () {
    final start = DateTime(2030, 1, 1, 8);
    final end = DateTime(2030, 1, 1, 11);

    test('stores times as Timestamps and core fields', () {
      final map = Booking(
        id: 'ignored',
        tractorId: 't1',
        tractorName: 'Mahindra 575',
        userId: 'farmer1',
        ownerId: 'owner1',
        startTime: start,
        endTime: end,
        totalPrice: 1500,
        status: 'pending',
      ).toMap();

      expect(map['tractorId'], 't1');
      expect(map['userId'], 'farmer1');
      expect(map['ownerId'], 'owner1');
      expect(map['status'], 'pending');
      expect(map['totalPrice'], 1500);
      expect((map['startTime'] as Timestamp).toDate(), start);
      expect((map['endTime'] as Timestamp).toDate(), end);
      expect(map.containsKey('id'), isFalse);
    });

    test('omits optional fields that are not set', () {
      final map = Booking(
        id: '',
        tractorId: 't1',
        userId: 'u',
        ownerId: 'o',
        startTime: start,
        endTime: end,
        totalPrice: 0,
        status: 'pending',
      ).toMap();

      for (final key in ['fieldLocation', 'fieldSize', 'serviceType', 'notes', 'rating', 'review']) {
        expect(map.containsKey(key), isFalse, reason: key);
      }
    });

    test('includes field details needed by owners and tracking', () {
      final map = Booking(
        id: '',
        tractorId: 't1',
        userId: 'u',
        ownerId: 'o',
        startTime: start,
        endTime: end,
        totalPrice: 0,
        status: 'pending',
        fieldLocation: const GeoPoint(18.52, 73.85),
        fieldSize: 2.5,
        serviceType: 'plowing',
      ).toMap();

      expect(map['fieldLocation'], const GeoPoint(18.52, 73.85));
      expect(map['fieldSize'], 2.5);
      expect(map['serviceType'], 'plowing');
    });
  });
}
