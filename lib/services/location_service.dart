import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

class LocationService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  static final Map<String, StreamSubscription<Position>> _subscriptions = {};

  Future<void> startTracking(String bookingId) async {
    if (_subscriptions.containsKey(bookingId)) return;

    // Request permission first
    final permission = await Geolocator.checkPermission();
    if (permission == LocationPermission.denied) {
      await Geolocator.requestPermission();
    }

    // Get current position and update immediately
    try {
      final position = await Geolocator.getCurrentPosition();
      await _firestore.collection('bookings').doc(bookingId).update({
        'tractorLocation': GeoPoint(position.latitude, position.longitude),
        'lastLocationUpdate': FieldValue.serverTimestamp(),
      });
    } catch (e) {
      debugPrint('Error getting location: $e');
    }

    // Start continuous tracking
    const locationSettings = LocationSettings(
      accuracy: LocationAccuracy.high,
      distanceFilter: 10,
    );

    _subscriptions[bookingId] =
        Geolocator.getPositionStream(locationSettings: locationSettings).listen((position) {
      _firestore.collection('bookings').doc(bookingId).update({
        'tractorLocation': GeoPoint(position.latitude, position.longitude),
        'lastLocationUpdate': FieldValue.serverTimestamp(),
      });
    }, onError: (Object e) => debugPrint('Location stream error: $e'));
  }

  Future<void> stopTracking(String bookingId) async {
    await _subscriptions.remove(bookingId)?.cancel();
    await _firestore.collection('bookings').doc(bookingId).update({
      'tractorLocation': FieldValue.delete(),
    });
  }
}
