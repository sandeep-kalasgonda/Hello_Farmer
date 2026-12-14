import 'package:cloud_firestore/cloud_firestore.dart';

class Tractor {
  final String id;
  final String name;
  final String type;
  final double pricePerHour;
  final GeoPoint location;
  final String imageUrl;
  final String ownerId;
  final String description;
  final bool isAvailable;
  final int totalBookings;
  final String ownerName;
  final String ownerPhone;
  final List<String> services;
  final Map<String, double> servicePrices;
  final double ratingSum;
  final int ratingCount;
  final double legacyRating;
  /// Days the owner marked unavailable, as yyyyMMdd keys.
  final Set<String> blockedDays;

  Tractor({
    required this.id,
    required this.name,
    required this.type,
    required this.pricePerHour,
    required this.location,
    required this.imageUrl,
    required this.ownerId,
    required this.description,
    this.isAvailable = true,
    this.totalBookings = 0,
    this.ownerName = '',
    this.ownerPhone = '',
    this.services = const [],
    this.servicePrices = const {},
    this.ratingSum = 0,
    this.ratingCount = 0,
    this.legacyRating = 0,
    this.blockedDays = const {},
  });

  double get rating => ratingCount > 0 ? ratingSum / ratingCount : legacyRating;

  /// Tractors listed before owners picked services are treated as offering everything.
  bool offers(String service) => services.isEmpty || services.contains(service.toLowerCase());

  double priceFor(String? service) =>
      service == null ? pricePerHour : servicePrices[service.toLowerCase()] ?? pricePerHour;

  factory Tractor.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Tractor(
      id: doc.id,
      name: data['name'] ?? 'Unknown Tractor',
      type: data['type'] ?? 'General',
      pricePerHour: (data['pricePerHour'] ?? 0.0).toDouble(),
      location: data['location'] ?? const GeoPoint(0, 0),
      imageUrl: data['imageUrl'] ?? '',
      ownerId: data['ownerId'] ?? '',
      description: data['description'] ?? '',
      isAvailable: data['isAvailable'] ?? true,
      totalBookings: data['totalBookings'] ?? 0,
      ownerName: data['ownerName'] ?? 'Owner',
      ownerPhone: data['ownerPhone'] ?? '',
      services: List<String>.from(data['services'] ?? const []),
      servicePrices: (data['servicePrices'] as Map<String, dynamic>? ?? const {})
          .map((k, v) => MapEntry(k, (v as num).toDouble())),
      ratingSum: (data['ratingSum'] ?? 0).toDouble(),
      ratingCount: data['ratingCount'] ?? 0,
      legacyRating: (data['rating'] ?? 0.0).toDouble(),
      blockedDays: Set<String>.from(data['blockedDays'] ?? const []),
    );
  }
}
