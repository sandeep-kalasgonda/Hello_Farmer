import 'dart:async';
import 'dart:ui' as ui;

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:hello_farmer/models/booking.dart';
import 'package:hello_farmer/screens/chat_screen.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/services/location_service.dart';
import 'package:hello_farmer/services/route_service.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/theme/map_style.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/ui.dart';
import 'package:provider/provider.dart';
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
  /// Typical road speed of a tractor, used for the ETA.
  static const _tractorKmh = 20.0;

  /// Re-route once the tractor has moved this far from where the last route started.
  static const _rerouteMeters = 300.0;

  final Completer<GoogleMapController> _controller = Completer();
  late final AnimationController _animation;
  StreamSubscription<DocumentSnapshot>? _subscription;
  Timer? _clock;

  LatLng? _tractorLocation;
  LatLng _animFrom = const LatLng(0, 0);
  LatLng _animTo = const LatLng(0, 0);
  DateTime? _lastUpdate;
  BitmapDescriptor? _tractorIcon;
  RoadRoute? _route;
  LatLng? _routeOrigin;
  bool _routing = false;
  String? _otherPhone;
  late String _otherName = _isOwner ? '' : widget.booking.tractorName;

  bool get _isOwner => widget.currentUserId == widget.booking.ownerId;
  String get _otherUserId => _isOwner ? widget.booking.userId : widget.booking.ownerId;
  LatLng? get _field => widget.booking.fieldLocation == null
      ? null
      : LatLng(widget.booking.fieldLocation!.latitude, widget.booking.fieldLocation!.longitude);
  String get _lang => Provider.of<LanguageService>(context, listen: false).locale.languageCode;

  @override
  void initState() {
    super.initState();
    _animation = AnimationController(duration: const Duration(seconds: 2), vsync: this)..addListener(_onAnimationTick);
    _createTractorIcon();
    _fetchOtherUser();
    _listenToTractorLocation();
    // The owner's phone is the tractor: (re)start sharing in case the app restarted since accepting.
    if (_isOwner) LocationService().startTracking(widget.booking.id).catchError((_) {});
    // Refreshes the "updated x min ago" label.
    _clock = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _subscription?.cancel();
    _clock?.cancel();
    _animation.dispose();
    super.dispose();
  }

  Future<void> _fetchOtherUser() async {
    final doc = await FirebaseFirestore.instance.collection('users').doc(_otherUserId).get();
    if (!doc.exists || !mounted) return;
    setState(() {
      _otherPhone = doc.data()?['phone'] as String?;
      final name = (doc.data()?['name'] as String?)?.trim();
      if (name != null && name.isNotEmpty) _otherName = name;
    });
  }

  Future<void> _makeCall() async {
    if (_otherPhone == null || _otherPhone!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('phone_not_available', _lang))));
      return;
    }
    await launchUrl(Uri.parse('tel:$_otherPhone'), mode: LaunchMode.externalApplication);
  }

  Future<void> _createTractorIcon() async {
    final recorder = ui.PictureRecorder();
    final canvas = Canvas(recorder);
    const size = 120.0;

    canvas.drawCircle(const Offset(size / 2, size / 2), size / 2, Paint()..color = Colors.white);
    canvas.drawCircle(
      const Offset(size / 2, size / 2),
      size / 2 - 2,
      Paint()
        ..color = AppColors.primary
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4,
    );
    final textPainter = TextPainter(
      textDirection: TextDirection.ltr,
      text: const TextSpan(text: '🚜', style: TextStyle(fontSize: 60)),
    )..layout();
    textPainter.paint(canvas, Offset((size - textPainter.width) / 2, (size - textPainter.height) / 2));

    final img = await recorder.endRecording().toImage(size.toInt(), size.toInt());
    final byteData = await img.toByteData(format: ui.ImageByteFormat.png);
    if (!mounted) return;
    setState(() => _tractorIcon = BitmapDescriptor.fromBytes(byteData!.buffer.asUint8List()));
  }

  void _listenToTractorLocation() {
    _subscription = FirebaseFirestore.instance
        .collection('bookings')
        .doc(widget.booking.id)
        .snapshots()
        .listen((snapshot) {
      final data = snapshot.data();
      final point = data?['tractorLocation'] as GeoPoint?;
      if (point == null || !mounted) return;

      final next = LatLng(point.latitude, point.longitude);
      _lastUpdate = (data?['lastLocationUpdate'] as Timestamp?)?.toDate() ?? DateTime.now();
      _refreshRoute(next);

      if (_tractorLocation == null) {
        setState(() => _tractorLocation = next);
        _fitBounds();
      } else {
        _animFrom = _tractorLocation!;
        _animTo = next;
        _animation.forward(from: 0);
      }
    });
  }

  Future<void> _refreshRoute(LatLng from) async {
    final field = _field;
    final origin = _routeOrigin;
    if (field == null || _routing) return;
    if (origin != null &&
        Geolocator.distanceBetween(origin.latitude, origin.longitude, from.latitude, from.longitude) < _rerouteMeters) {
      return;
    }
    _routing = true;
    final route = await RouteService().drivingRoute(from, field);
    _routing = false;
    if (!mounted || route == null) return;
    setState(() {
      _route = route;
      _routeOrigin = from;
    });
  }

  /// Road distance left, scaled from the last route by how much closer the tractor is now.
  double? _remainingMeters(LatLng tractor, LatLng field) {
    final straightNow = Geolocator.distanceBetween(tractor.latitude, tractor.longitude, field.latitude, field.longitude);
    final route = _route;
    final origin = _routeOrigin;
    if (route == null || origin == null) return straightNow;
    final straightAtOrigin =
        Geolocator.distanceBetween(origin.latitude, origin.longitude, field.latitude, field.longitude);
    if (straightAtOrigin < 1) return straightNow;
    return route.distanceMeters * (straightNow / straightAtOrigin);
  }

  void _onAnimationTick() {
    final t = _animation.value;
    setState(() {
      _tractorLocation = LatLng(
        _animFrom.latitude + (_animTo.latitude - _animFrom.latitude) * t,
        _animFrom.longitude + (_animTo.longitude - _animFrom.longitude) * t,
      );
    });
  }

  Future<void> _fitBounds() async {
    final tractor = _tractorLocation;
    final field = _field;
    final controller = await _controller.future;
    if (tractor == null && field == null) return;
    if (tractor == null || field == null) {
      controller.animateCamera(CameraUpdate.newLatLngZoom(tractor ?? field!, 15));
      return;
    }
    controller.animateCamera(CameraUpdate.newLatLngBounds(
      LatLngBounds(
        southwest: LatLng(
          tractor.latitude < field.latitude ? tractor.latitude : field.latitude,
          tractor.longitude < field.longitude ? tractor.longitude : field.longitude,
        ),
        northeast: LatLng(
          tractor.latitude > field.latitude ? tractor.latitude : field.latitude,
          tractor.longitude > field.longitude ? tractor.longitude : field.longitude,
        ),
      ),
      120,
    ));
  }

  String _updatedLabel(String lang) {
    final last = _lastUpdate;
    if (last == null) return '';
    final minutes = DateTime.now().difference(last).inMinutes;
    if (minutes < 1) return tr('updated_just_now', lang);
    return tr('updated_min_ago', lang).replaceFirst('{n}', '$minutes');
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;
    final tractor = _tractorLocation;
    final field = _field;
    final distanceMeters = tractor != null && field != null ? _remainingMeters(tractor, field) : null;
    final straightMeters = tractor != null && field != null
        ? Geolocator.distanceBetween(tractor.latitude, tractor.longitude, field.latitude, field.longitude)
        : null;
    final etaMinutes = distanceMeters == null ? null : (distanceMeters / 1000 / _tractorKmh * 60).round();
    final arrived = straightMeters != null && straightMeters < 100;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr('track', lang)),
        actions: [
          IconButton(tooltip: tr('call', lang), icon: const Icon(Icons.call_outlined), onPressed: _makeCall),
          IconButton(
            tooltip: tr('chat', lang),
            icon: const Icon(Icons.chat_bubble_outline_rounded),
            onPressed: () => Navigator.push(
              context,
              MaterialPageRoute(
                builder: (_) => ChatScreen(
                  currentUserId: widget.currentUserId,
                  currentUserName: widget.currentUserName,
                  otherUserId: _otherUserId,
                  otherUserName: _otherName,
                ),
              ),
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            initialCameraPosition: CameraPosition(target: field ?? const LatLng(20.5937, 78.9629), zoom: field == null ? 4.5 : 14),
            style: cleanMapStyle,
            onMapCreated: (controller) {
              if (!_controller.isCompleted) _controller.complete(controller);
            },
            markers: {
              if (tractor != null)
                Marker(
                  markerId: const MarkerId('tractor'),
                  position: tractor,
                  icon: _tractorIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
                  anchor: const Offset(0.5, 0.5),
                  flat: true,
                ),
              if (field != null)
                Marker(
                  markerId: const MarkerId('field'),
                  position: field,
                  icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueOrange),
                ),
            },
            polylines: {
              if (_route != null)
                Polyline(
                  polylineId: const PolylineId('route'),
                  points: _route!.points,
                  color: AppColors.primary,
                  width: 6,
                  jointType: JointType.round,
                  startCap: Cap.roundCap,
                  endCap: Cap.roundCap,
                )
              else if (tractor != null && field != null)
                Polyline(
                  polylineId: const PolylineId('route'),
                  points: [tractor, field],
                  color: AppColors.primary,
                  width: 4,
                  geodesic: true,
                  patterns: [PatternItem.dash(24), PatternItem.gap(12)],
                ),
            },
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            zoomControlsEnabled: false,
            mapToolbarEnabled: false,
          ),
          Positioned(
            right: 16,
            top: 16,
            child: FloatingCircleButton(icon: Icons.center_focus_strong_rounded, onTap: _fitBounds),
          ),
          Positioned(
            left: 16,
            right: 16,
            bottom: 16,
            child: SafeArea(
              top: false,
              child: Container(
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.circular(AppRadius.lg),
                  boxShadow: AppShadows.floating,
                ),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(10),
                          decoration: BoxDecoration(
                            color: AppColors.primarySoft,
                            borderRadius: BorderRadius.circular(AppRadius.md),
                          ),
                          child: const Icon(Icons.agriculture_rounded, color: AppColors.primary, size: 26),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                widget.booking.tractorName,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                              ),
                              if (_otherName.isNotEmpty && _isOwner)
                                Text(_otherName, style: const TextStyle(color: AppColors.inkMuted, fontSize: 13)),
                            ],
                          ),
                        ),
                        StatusPill(status: widget.booking.status, lang: lang),
                      ],
                    ),
                    const Divider(height: 24),
                    if (tractor == null)
                      Row(
                        children: [
                          const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              tr(_isOwner ? 'sharing_location' : 'waiting_for_location', lang),
                              style: const TextStyle(color: AppColors.inkMuted),
                            ),
                          ),
                        ],
                      )
                    else ...[
                      if (arrived)
                        Pill(
                          label: tr('tractor_arrived', lang),
                          icon: Icons.check_circle_rounded,
                          color: AppColors.primary,
                          background: AppColors.primarySoft,
                        )
                      else if (distanceMeters != null)
                        Row(
                          children: [
                            Expanded(child: _Stat(value: formatDistance(distanceMeters), label: tr('distance', lang))),
                            Container(width: 1, height: 36, color: AppColors.outline),
                            Expanded(child: _Stat(value: '~$etaMinutes min', label: tr('eta', lang))),
                          ],
                        ),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Icon(
                            _isOwner ? Icons.wifi_tethering_rounded : Icons.access_time_rounded,
                            size: 14,
                            color: AppColors.inkFaint,
                          ),
                          const SizedBox(width: 4),
                          Expanded(
                            child: Text(
                              _isOwner ? '${tr('sharing_location', lang)} · ${_updatedLabel(lang)}' : _updatedLabel(lang),
                              style: const TextStyle(color: AppColors.inkFaint, fontSize: 12),
                            ),
                          ),
                        ],
                      ),
                    ],
                    if (_isOwner && field != null && !arrived) ...[
                      const SizedBox(height: 12),
                      SizedBox(
                        width: double.infinity,
                        child: ElevatedButton.icon(
                          onPressed: () async {
                            final opened = await RouteService.openNavigation(field);
                            if (!opened && context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(content: Text(tr('maps_not_available', lang))),
                              );
                            }
                          },
                          icon: const Icon(Icons.navigation_rounded),
                          label: Text(tr('navigate_to_field', lang)),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _Stat extends StatelessWidget {
  final String value;
  final String label;

  const _Stat({required this.value, required this.label});

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        Text(value, style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(color: AppColors.inkMuted, fontSize: 12)),
      ],
    );
  }
}
