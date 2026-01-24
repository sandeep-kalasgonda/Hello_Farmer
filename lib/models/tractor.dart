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
  final double rating;
  final int totalBookings;
  final String ownerName;
  final String ownerPhone;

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
    this.rating = 0.0,
    this.totalBookings = 0,
    this.ownerName = '',
    this.ownerPhone = '',
  });

  factory Tractor.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Tractor(
      id: doc.id,
      name: data['name'] ?? 'Unknown Tractor',
      type: data['type'] ?? 'General',
      pricePerHour: (data['pricePerHour'] ?? 0.0).toDouble(),
      location: data['location'] ?? const GeoPoint(0, 0),
      imageUrl: data['imageUrl'] ?? 'https://via.placeholder.com/150',
      ownerId: data['ownerId'] ?? '',
      description: data['description'] ?? 'No description available.',
      isAvailable: data['isAvailable'] ?? true,
      rating: (data['rating'] ?? 0.0).toDouble(),
      totalBookings: data['totalBookings'] ?? 0,
      ownerName: data['ownerName'] ?? 'Owner',
      ownerPhone: data['ownerPhone'] ?? '',
    );
  }
}
