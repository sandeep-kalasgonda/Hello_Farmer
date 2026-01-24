import 'dart:async';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maps_toolkit/maps_toolkit.dart' as maps_toolkit;
import 'package:hello_farmer/screens/tractor_list_screen.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:provider/provider.dart';

class FieldSelectionScreen extends StatefulWidget {
  final String serviceName;
  final double timePerAcre;

  const FieldSelectionScreen({
    super.key,
    required this.serviceName,
    required this.timePerAcre,
  });

  @override
  State<FieldSelectionScreen> createState() => _FieldSelectionScreenState();
}

class _FieldSelectionScreenState extends State<FieldSelectionScreen> {
  final Completer<GoogleMapController> _controller = Completer();
  final List<LatLng> _polygonPoints = [];
  final Set<Marker> _markers = {};
  final Set<Polygon> _polygons = {};
  final Set<Polyline> _polylines = {};
  double _areaInAcres = 0.0;
  double _estimatedHours = 0.0;
  bool _isDrawing = false;

  @override
  void initState() {
    super.initState();
    _goToCurrentLocation();
  }

  Future<void> _goToCurrentLocation() async {
    try {
      final position = await Geolocator.getCurrentPosition();
      final controller = await _controller.future;
      controller.animateCamera(
        CameraUpdate.newCameraPosition(
          CameraPosition(
            target: LatLng(position.latitude, position.longitude),
            zoom: 16,
          ),
        ),
      );
    } catch (e) {
      // Handle error
    }
  }

  void _onMapTapped(LatLng point) {
    setState(() {
      _polygonPoints.add(point);
      _markers.add(
        Marker(
          markerId: MarkerId('point_${_polygonPoints.length}'),
          position: point,
          icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
          infoWindow: InfoWindow(title: 'Point ${_polygonPoints.length}'),
        ),
      );

      // Draw lines connecting points
      if (_polygonPoints.length > 1) {
        _polylines.clear();
        _polylines.add(
          Polyline(
            polylineId: const PolylineId('boundary'),
            points: _polygonPoints,
            color: Colors.green,
            width: 3,
            patterns: [PatternItem.dash(20), PatternItem.gap(10)],
          ),
        );
      }

      if (_polygonPoints.length > 2) {
        _polygons.clear();
        _polygons.add(
          Polygon(
            polygonId: const PolygonId('field'),
            points: _polygonPoints,
            fillColor: Colors.green.withOpacity(0.3),
            strokeColor: Colors.green,
            strokeWidth: 3,
          ),
        );

        // Calculate area
        final area = maps_toolkit.SphericalUtil.computeArea(
          _polygonPoints
              .map((e) => maps_toolkit.LatLng(e.latitude, e.longitude))
              .toList(),
        );
        _areaInAcres = area / 4046.86;
        _estimatedHours = _areaInAcres * widget.timePerAcre;
      }
    });
  }

  void _undoLastPoint() {
    if (_polygonPoints.isEmpty) return;
    setState(() {
      _polygonPoints.removeLast();
      _markers.clear();
      _polylines.clear();
      _polygons.clear();

      for (int i = 0; i < _polygonPoints.length; i++) {
        _markers.add(
          Marker(
            markerId: MarkerId('point_${i + 1}'),
            position: _polygonPoints[i],
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
            infoWindow: InfoWindow(title: 'Point ${i + 1}'),
          ),
        );
      }

      if (_polygonPoints.length > 1) {
        _polylines.add(
          Polyline(
            polylineId: const PolylineId('boundary'),
            points: _polygonPoints,
            color: Colors.green,
            width: 3,
            patterns: [PatternItem.dash(20), PatternItem.gap(10)],
          ),
        );
      }

      if (_polygonPoints.length > 2) {
        _polygons.add(
          Polygon(
            polygonId: const PolygonId('field'),
            points: _polygonPoints,
            fillColor: Colors.green.withOpacity(0.3),
            strokeColor: Colors.green,
            strokeWidth: 3,
          ),
        );
        final area = maps_toolkit.SphericalUtil.computeArea(
          _polygonPoints
              .map((e) => maps_toolkit.LatLng(e.latitude, e.longitude))
              .toList(),
        );
        _areaInAcres = area / 4046.86;
        _estimatedHours = _areaInAcres * widget.timePerAcre;
      } else {
        _areaInAcres = 0.0;
        _estimatedHours = 0.0;
      }
    });
  }

  void _clearPolygon() {
    setState(() {
      _polygonPoints.clear();
      _markers.clear();
      _polygons.clear();
      _polylines.clear();
      _areaInAcres = 0.0;
      _estimatedHours = 0.0;
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr(widget.serviceName.toLowerCase(), lang)),
        backgroundColor: Colors.green[700],
        foregroundColor: Colors.white,
        actions: [
          if (_polygonPoints.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.undo),
              onPressed: _undoLastPoint,
              tooltip: 'Undo',
            ),
          if (_polygonPoints.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete),
              onPressed: _clearPolygon,
              tooltip: tr('clear', lang),
            ),
        ],
      ),
      body: Stack(
        children: [
          GoogleMap(
            mapType: MapType.hybrid,
            initialCameraPosition: const CameraPosition(
              target: LatLng(28.6139, 77.2090),
              zoom: 14,
            ),
            onMapCreated: (controller) => _controller.complete(controller),
            onTap: _onMapTapped,
            markers: _markers,
            polygons: _polygons,
            polylines: _polylines,
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
          ),
          Positioned(
            top: 16,
            left: 16,
            right: 16,
            child: Card(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: BoxDecoration(
                            color: Colors.green.withOpacity(0.1),
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.touch_app, color: Colors.green[700], size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr('tap_to_add', lang),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              if (_polygonPoints.isNotEmpty)
                                Text(
                                  '${_polygonPoints.length} points added',
                                  style: TextStyle(color: Colors.grey[600], fontSize: 12),
                                ),
                            ],
                          ),
                        ),
                      ],
                    ),
                    if (_areaInAcres > 0) ...[
                      const Divider(height: 24),
                      Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr('field_area', lang),
                                style: TextStyle(color: Colors.grey[600], fontSize: 12),
                              ),
                              Text(
                                '${_areaInAcres.toStringAsFixed(2)} ${tr('acres', lang)}',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ],
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                tr('estimated_time', lang),
                                style: TextStyle(color: Colors.grey[600], fontSize: 12),
                              ),
                              Text(
                                '${_estimatedHours.toStringAsFixed(1)} ${tr('hours', lang)}',
                                style: TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: Colors.green[700],
                                ),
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
          ),
          if (_areaInAcres > 0)
            Positioned(
              bottom: 16,
              left: 16,
              right: 16,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: Colors.green[700],
                  foregroundColor: Colors.white,
                  padding: const EdgeInsets.symmetric(vertical: 16),
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(12),
                  ),
                ),
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TractorListScreen(
                      serviceName: widget.serviceName,
                      fieldArea: _areaInAcres,
                      estimatedHours: _estimatedHours,
                      fieldLocation: _polygonPoints.isNotEmpty
                          ? _polygonPoints.first
                          : const LatLng(0, 0),
                    ),
                  ),
                ),
                child: Text(
                  'Find Tractors (${_estimatedHours.toStringAsFixed(1)}h needed)',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _goToCurrentLocation,
        backgroundColor: Colors.white,
        child: const Icon(Icons.my_location, color: Colors.black),
      ),
    );
  }
}
