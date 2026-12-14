import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:hello_farmer/models/booking.dart';
import 'package:hello_farmer/models/tractor.dart';

class DatabaseService {
  final String? uid;
  DatabaseService({this.uid});

  // Collection references
  final CollectionReference userCollection = FirebaseFirestore.instance.collection('users');
  final CollectionReference tractorCollection = FirebaseFirestore.instance.collection('tractors');
  final CollectionReference bookingCollection = FirebaseFirestore.instance.collection('bookings');

  // Update user data
  Future<void> updateUserData(String mobileNumber) async {
    if (uid == null) {
      return;
    }
    try {
      await userCollection.doc(uid).set({
        'mobileNumber': mobileNumber,
      });
    } catch (e) {
      // In a real app, you'd want to handle this error more gracefully
    }
  }

  // Get user document stream
  Stream<DocumentSnapshot> get userData {
    return userCollection.doc(uid!).snapshots();
  }

  // --- Tractor Methods ---

  // Get stream of all tractors
  Stream<List<Tractor>> get tractors {
    return tractorCollection.snapshots().map(_tractorListFromSnapshot);
  }

  // One malformed tractor doc shouldn't hide every other tractor.
  List<Tractor> _tractorListFromSnapshot(QuerySnapshot snapshot) {
    final tractors = <Tractor>[];
    for (final doc in snapshot.docs) {
      try {
        tractors.add(Tractor.fromFirestore(doc));
      } catch (e) {
        debugPrint("Skipping tractor ${doc.id}: $e");
      }
    }
    return tractors;
  }

  // --- Booking Methods ---

  // Create a new booking
  Future<void> createBooking(Booking booking) async {
    try {
      await bookingCollection.add(booking.toMap());
    } catch (e) {
      debugPrint("Error creating booking: $e");
      rethrow; // Rethrow the error to be handled by the UI
    }
  }

  // Get stream of bookings for a specific user
  Stream<List<Booking>> getBookings(String userId) {
    return bookingCollection
        .where('userId', isEqualTo: userId)
        .snapshots()
        .map((snapshot) {
          final bookings = _bookingListFromSnapshot(snapshot);
          bookings.sort((a, b) => b.startTime.compareTo(a.startTime));
          return bookings;
        });
  }

  // Helper to convert snapshot to a list of Bookings
  List<Booking> _bookingListFromSnapshot(QuerySnapshot snapshot) {
    try {
      return snapshot.docs.map((doc) {
        return Booking.fromFirestore(doc);
      }).toList();
    } catch (e) {
      debugPrint("Error mapping bookings: $e");
      return [];
    }
  }
}
