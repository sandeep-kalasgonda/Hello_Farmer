import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:hello_farmer/models/booking.dart';
import 'package:hello_farmer/screens/chat_screen.dart';
import 'package:geolocator/geolocator.dart';
import 'package:flutter_polyline_points/flutter_polyline_points.dart';
import 'package:url_launcher/url_launcher.dart';

class TrackingScreen extends StatefulWidget {
  final Booking booking;
  final String currentUserId;
  final String currentUserName;

  const TrackingScreen({
    super.key,
    required this.booking,
    required this.currentUserId,
    required this.currentUserName,
  });

  @override
  State<TrackingScreen> createState() => _TrackingScreenState();
}

class _TrackingScreenState extends State<TrackingScreen> with SingleTickerProviderStateMixin {
  final Completer<GoogleMapController> _controller = Completer();
  LatLng? _tractorLocation;
  LatLng? _previousTractorLocation;
  StreamSubscription? _locationSubscription;
  double? _distance;
  int? _eta;
  Set<Polyline> _polylines = {};
  List<LatLng> _routePoints = [];
  Set<Marker> _markers = {};
  BitmapDescriptor? _tractorIcon;
  late AnimationController _animationController;
  Animation<double>? _animation;
  String? _ownerPhone;

  @override
  void initState() {
    super.initState();
    _animationController = AnimationController(
      duration: const Duration(seconds: 2),
      vsync: this,
    );
    _createTractorIcon();
    _listenToTractorLocation();
    _fetchOwnerPhone();
  }

  Future<void> _fetchOwnerPhone() async {
    final doc = await FirebaseFirestore.instance.collection('users').doc(widget.booking.ownerId).get();
    if (doc.exists) {
      setState(() {
        _ownerPhone = doc.data()?['phone'] as String?;
      });
    }
  }

  Future<void> _makeCall() async {
    if (_ownerPhone == null || _ownerPhone!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Phone number not available')),
      );
      return;
    }
    final uri = Uri.parse('tel:$_ownerPhone');
    if (await canLaunchUrl(uri)) {
      await launchUrl(uri, mode: LaunchMode.externalApplication);
    }
  }

  Future<void> _createTractorIcon() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const size = 120.0;

    final paint = Paint()..color = Colors.white;
    canvas.drawCircle(const Offset(size / 2, size / 2), size / 2, paint);

    final borderPaint = Paint()
      ..color = const Color(0xFF2E7D32)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 4;
    canvas.drawCircle(const Offset(size / 2, size / 2), size / 2 - 2, borderPaint);

    final textPainter = TextPainter(textDirection: TextDirection.ltr);
    textPainter.text = const TextSpan(
      text: '🚜',
      style: TextStyle(fontSize: 60),
    );
    textPainter.layout();
    textPainter.paint(
      canvas,
      Offset((size - textPainter.width) / 2, (size - textPainter.height) / 2),
    );

    final picture = recorder.endRecording();
    final img = await picture.toImage(size.toInt(), size.toInt());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    final buffer = byteData!.buffer.asUint8List();
    
    _tractorIcon = BitmapDescriptor.fromBytes(buffer);
  }

  void _listenToTractorLocation() {
    _locationSubscription = FirebaseFirestore.instance
        .collection('bookings')
        .doc(widget.booking.id)
        .snapshots()
        .listen((snapshot) {
      if (snapshot.exists && snapshot.data()?['tractorLocation'] != null) {
        final location = snapshot.data()!['tractorLocation'] as GeoPoint;
        final newLocation = LatLng(location.latitude, location.longitude);
        
        if (_tractorLocation != null) {
          _previousTractorLocation = _tractorLocation;
          _animateMarker(newLocation);
        } else {
          setState(() {
            _tractorLocation = newLocation;
            _calculateDistanceAndETA();
            _updateMarkers();
          });
          _updateCamera();
        }
      }
    });
  }

  void _animateMarker(LatLng newLocation) {
    _animation = Tween<double>(begin: 0.0, end: 1.0).animate(_animationController)
      ..addListener(() {
        if (_previousTractorLocation != null && _tractorLocation != null) {
          final lat = _previousTractorLocation!.latitude + 
              (_animation!.value * (newLocation.latitude - _previousTractorLocation!.latitude));
          final lng = _previousTractorLocation!.longitude + 
              (_animation!.value * (newLocation.longitude - _previousTractorLocation!.longitude));
          
          setState(() {
            _tractorLocation = LatLng(lat, lng);
            _calculateDistanceAndETA();
            _updateMarkers();
          });
        }
      });
    
    _animationController.forward(from: 0.0);
  }

  void _calculateDistanceAndETA() {
    if (_tractorLocation == null || widget.booking.fieldLocation == null) return;
    
    final distance = Geolocator.distanceBetween(
      _tractorLocation!.latitude,
      _tractorLocation!.longitude,
      widget.booking.fieldLocation!.latitude,
      widget.booking.fieldLocation!.longitude,
    );
    
    setState(() {
      _distance = distance / 1000;
      _eta = (distance / 1000 / 30 * 60).toInt();
    });
    
    _drawRoute();
  }

  void _drawRoute() {
    if (_tractorLocation == null || widget.booking.fieldLocation == null) return;

    final fieldLatLng = LatLng(
      widget.booking.fieldLocation!.latitude,
      widget.booking.fieldLocation!.longitude,
    );

    _routePoints = [
      _tractorLocation!,
      fieldLatLng,
    ];

    setState(() {
      _polylines = {
        Polyline(
          polylineId: const PolylineId('route'),
          points: _routePoints,
          color: Colors.blue.shade700,
          width: 5,
          geodesic: true,
        ),
      };
    });
  }

  void _updateMarkers() {
    if (_tractorLocation == null) return;

    final fieldLatLng = widget.booking.fieldLocation != null
        ? LatLng(
            widget.booking.fieldLocation!.latitude,
            widget.booking.fieldLocation!.longitude,
          )
        : const LatLng(28.6139, 77.2090);

    setState(() {
      _markers = {
        Marker(
          markerId: const MarkerId('tractor'),
          position: _tractorLocation!,
          icon: _tractorIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
          anchor: const Offset(0.5, 0.5),
          flat: true,
        ),
        Marker(
          markerId: const MarkerId('field'),
          position: fieldLatLng,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueRed),
        ),
      };
    });
  }

  Future<void> _updateCamera() async {
    if (_tractorLocation == null || widget.booking.fieldLocation == null) return;
    
    final controller = await _controller.future;
    controller.animateCamera(CameraUpdate.newLatLngBounds(
      LatLngBounds(
        southwest: LatLng(
          _tractorLocation!.latitude < widget.booking.fieldLocation!.latitude
              ? _tractorLocation!.latitude
              : widget.booking.fieldLocation!.latitude,
          _tractorLocation!.longitude < widget.booking.fieldLocation!.longitude
              ? _tractorLocation!.longitude
              : widget.booking.fieldLocation!.longitude,
        ),
        northeast: LatLng(
          _tractorLocation!.latitude > widget.booking.fieldLocation!.latitude
              ? _tractorLocation!.latitude
              : widget.booking.fieldLocation!.latitude,
          _tractorLocation!.longitude > widget.booking.fieldLocation!.longitude
              ? _tractorLocation!.longitude
              : widget.booking.fieldLocation!.longitude,
        ),
      ),
      100,
    ));
  }

  @override
  void dispose() {
    _locationSubscription?.cancel();
    _animationController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Track Tractor'),
        actions: [
          IconButton(
            icon: const Icon(Icons.call),
            onPressed: _makeCall,
          ),
          IconButton(
            icon: const Icon(Icons.chat_bubble_outline),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatScreen(
                  currentUserId: widget.currentUserId,
                  currentUserName: widget.currentUserName,
                  otherUserId: widget.booking.ownerId,
                  otherUserName: widget.booking.tractorName,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(
              target: widget.booking.fieldLocation != null
                  ? LatLng(
                      widget.booking.fieldLocation!.latitude,
                      widget.booking.fieldLocation!.longitude,
                    )
                  : const LatLng(28.6139, 77.2090),
              zoom: 14,
            ),
            onMapCreated: (controller) => _controller.complete(controller),
            markers: _markers,
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            polylines: _polylines,
          ),
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                boxShadow: [
                  BoxShadow(
                    color: Colors.black.withOpacity(0.1),
                    blurRadius: 10,
                    offset: const Offset(0, 2),
                  ),
                ],
              ),
              child: Column(
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.green[50],
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.agriculture, color: Colors.green[700], size: 32),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.booking.tractorName,
                              style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              widget.booking.status.toUpperCase(),
                              style: TextStyle(
                                color: Colors.green[700],
                                fontWeight: FontWeight.w600,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                  if (_distance != null && _eta != null) ...[
                    const SizedBox(height: 16),
                    const Divider(),
                    const SizedBox(height: 16),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceAround,
                      children: [
                        Column(
                          children: [
                            Text(
                              '${_distance!.toStringAsFixed(1)} km',
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'Distance',
                              style: TextStyle(color: Colors.grey[600], fontSize: 13),
                            ),
                          ],
                        ),
                        Container(width: 1, height: 40, color: Colors.grey[300]),
                        Column(
                          children: [
                            Text(
                              '$_eta min',
                              style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              'ETA',
                              style: TextStyle(color: Colors.grey[600], fontSize: 13),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ],
                ],
              ),
            ),
          ),
          Positioned(
            bottom: 16,
            right: 16,
            child: FloatingActionButton(
              onPressed: _updateCamera,
              backgroundColor: Colors.white,
              child: const Icon(Icons.my_location, color: Colors.black),
            ),
          ),
        ],
      ),
    );
  }
}
