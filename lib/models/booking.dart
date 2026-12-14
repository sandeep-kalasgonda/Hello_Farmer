import 'package:cloud_firestore/cloud_firestore.dart';

class Booking {
  final String id;
  final String tractorId;
  final String tractorName;
  final String userId;
  final String ownerId;
  final DateTime startTime;
  final DateTime endTime;
  final double totalPrice;
  final String status;
  final GeoPoint? fieldLocation;
  final double? fieldSize;
  final String? serviceType;
  final String? notes;
  final int? rating;
  final String? review;
  final DateTime? expiresAt;
  /// 'farmer' or 'owner' for cancelled bookings.
  final String? cancelledBy;
  final String? cancelReason;

  Booking({
    required this.id,
    required this.tractorId,
    this.tractorName = '',
    required this.userId,
    required this.ownerId,
    required this.startTime,
    required this.endTime,
    required this.totalPrice,
    required this.status,
    this.fieldLocation,
    this.fieldSize,
    this.serviceType,
    this.notes,
    this.rating,
    this.review,
    this.expiresAt,
    this.cancelledBy,
    this.cancelReason,
  });

  /// A pending request the owner didn't answer in time; its hours are free again.
  bool isExpiredAt(DateTime now) =>
      status == 'pending' && expiresAt != null && expiresAt!.isBefore(now);

  /// Status for display, with unanswered requests shown as expired.
  String displayStatusAt(DateTime now) => isExpiredAt(now) ? 'expired' : status;

  factory Booking.fromFirestore(DocumentSnapshot doc) {
    Map<String, dynamic> data = doc.data() as Map<String, dynamic>;
    return Booking(
      id: doc.id,
      tractorId: data['tractorId'] ?? '',
      tractorName: data['tractorName'] ?? '',
      userId: data['userId'] ?? '',
      ownerId: data['ownerId'] ?? '',
      startTime: (data['startTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      endTime: (data['endTime'] as Timestamp?)?.toDate() ?? DateTime.now(),
      totalPrice: (data['totalPrice'] ?? 0.0).toDouble(),
      status: data['status'] ?? 'pending',
      fieldLocation: data['fieldLocation'],
      fieldSize: data['fieldSize']?.toDouble(),
      serviceType: data['serviceType'],
      notes: data['notes'],
      rating: data['rating'],
      review: data['review'],
      expiresAt: (data['expiresAt'] as Timestamp?)?.toDate(),
      cancelledBy: data['cancelledBy'],
      cancelReason: data['cancelReason'],
    );
  }

  Map<String, dynamic> toMap() {
    return {
      'tractorId': tractorId,
      'tractorName': tractorName,
      'userId': userId,
      'ownerId': ownerId,
      'startTime': Timestamp.fromDate(startTime),
      'endTime': Timestamp.fromDate(endTime),
      'totalPrice': totalPrice,
      'status': status,
      if (fieldLocation != null) 'fieldLocation': fieldLocation,
      if (fieldSize != null) 'fieldSize': fieldSize,
      if (serviceType != null) 'serviceType': serviceType,
      if (notes != null) 'notes': notes,
      if (rating != null) 'rating': rating,
      if (review != null) 'review': review,
      if (expiresAt != null) 'expiresAt': Timestamp.fromDate(expiresAt!),
    };
  }
}
