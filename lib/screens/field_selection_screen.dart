import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geolocator/geolocator.dart';
import 'package:maps_toolkit/maps_toolkit.dart' as maps_toolkit;
import 'package:hello_farmer/screens/tractor_list_screen.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/services/place_search_service.dart';
import 'package:hello_farmer/theme/app_theme.dart';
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
  final _searchController = TextEditingController();
  final List<LatLng> _polygonPoints = [];
  final List<Offset> _strokePoints = [];
  List<PlaceResult> _placeResults = [];
  bool _searching = false;
  double _areaInAcres = 0.0;
  double _estimatedHours = 0.0;
  bool _isDrawing = false;
  int? _draggingIndex;
  LatLng? _draggingPosition;

  // Minimum finger travel (logical px) between captured points, so a traced
  // boundary becomes a manageable number of draggable vertices.
  static const double _minStrokeSpacing = 30;

  @override
  void initState() {
    super.initState();
    _goToCurrentLocation();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  /// Farms are often away from where the farmer is standing, so let them jump to a village.
  Future<void> _searchPlace(String lang) async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _placeResults = [];
    });
    final results = await PlaceSearchService().search(query, language: lang);
    if (!mounted) return;
    setState(() {
      _searching = false;
      _placeResults = results;
    });
    if (results.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('location_not_found', lang))));
    }
  }

  Future<void> _selectPlace(PlaceResult place) async {
    setState(() {
      _placeResults = [];
      _searchController.text = place.name;
    });
    final controller = await _controller.future;
    controller.animateCamera(CameraUpdate.newCameraPosition(CameraPosition(target: place.position, zoom: 16)));
  }

  /// Centre of the drawn field, used to find tractors near it.
  LatLng get _fieldCenter {
    final lat = _polygonPoints.map((p) => p.latitude).reduce((a, b) => a + b) / _polygonPoints.length;
    final lng = _polygonPoints.map((p) => p.longitude).reduce((a, b) => a + b) / _polygonPoints.length;
    return LatLng(lat, lng);
  }

  Future<void> _goToCurrentLocation() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) return;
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
      _recalculateArea();
    });
  }

  void _undoLastPoint() {
    if (_polygonPoints.isEmpty) return;
    setState(() {
      _polygonPoints.removeLast();
      _recalculateArea();
    });
  }

  void _clearPolygon() {
    setState(() {
      _polygonPoints.clear();
      _recalculateArea();
    });
  }

  /// Boundary as currently shown, including a vertex mid-drag.
  List<LatLng> get _shapePoints {
    if (_draggingIndex == null) return _polygonPoints;
    return List.of(_polygonPoints)..[_draggingIndex!] = _draggingPosition!;
  }

  void _recalculateArea() {
    final points = _shapePoints;
    if (points.length > 2) {
      final area = maps_toolkit.SphericalUtil.computeArea(
        points.map((e) => maps_toolkit.LatLng(e.latitude, e.longitude)).toList(),
      );
      _areaInAcres = area / 4046.86;
      _estimatedHours = _areaInAcres * widget.timePerAcre;
    } else {
      _areaInAcres = 0.0;
      _estimatedHours = 0.0;
    }
  }

  // Marker positions stay fixed during a drag; updating a marker the native map is
  // dragging makes it jump, so only the outline follows the finger until release.
  void _onVertexDrag(int index, LatLng position) {
    setState(() {
      _draggingIndex = index;
      _draggingPosition = position;
      _recalculateArea();
    });
  }

  void _onVertexDragEnd(int index, LatLng position) {
    setState(() {
      _polygonPoints[index] = position;
      _draggingIndex = null;
      _draggingPosition = null;
      _recalculateArea();
    });
  }

  Set<Marker> get _markers => {
        for (int i = 0; i < _polygonPoints.length; i++)
          Marker(
            markerId: MarkerId('point_${i + 1}'),
            position: _polygonPoints[i],
            icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
            infoWindow: InfoWindow(title: 'Point ${i + 1}'),
            draggable: true,
            onDrag: (position) => _onVertexDrag(i, position),
            onDragEnd: (position) => _onVertexDragEnd(i, position),
          ),
      };

  Set<Polyline> get _polylines {
    final points = _shapePoints;
    if (points.length < 2) return {};
    return {
      Polyline(
        polylineId: const PolylineId('boundary'),
        points: points,
        color: Colors.green,
        width: 3,
        patterns: [PatternItem.dash(20), PatternItem.gap(10)],
      ),
    };
  }

  Set<Polygon> get _polygons {
    final points = _shapePoints;
    if (points.length < 3) return {};
    return {
      Polygon(
        polygonId: const PolygonId('field'),
        points: points,
        fillColor: Colors.green.withValues(alpha: 0.3),
        strokeColor: Colors.green,
        strokeWidth: 3,
      ),
    };
  }

  void _onStrokeStart(DragStartDetails details) {
    setState(() => _strokePoints
      ..clear()
      ..add(details.localPosition));
  }

  void _onStrokeUpdate(DragUpdateDetails details) {
    if ((details.localPosition - _strokePoints.last).distance < _minStrokeSpacing) return;
    setState(() => _strokePoints.add(details.localPosition));
  }

  Future<void> _onStrokeEnd(DragEndDetails details) async {
    final stroke = List.of(_strokePoints);
    if (stroke.length < 3) {
      setState(() => _strokePoints.clear());
      return;
    }

    // Android's map works in physical pixels; iOS and web use logical pixels.
    final scale = !kIsWeb && defaultTargetPlatform == TargetPlatform.android
        ? MediaQuery.of(context).devicePixelRatio
        : 1.0;
    final controller = await _controller.future;
    final points = await Future.wait(stroke.map((o) => controller.getLatLng(
          ScreenCoordinate(x: (o.dx * scale).round(), y: (o.dy * scale).round()),
        )));
    if (!mounted) return;

    setState(() {
      _polygonPoints
        ..clear()
        ..addAll(points);
      _strokePoints.clear();
      _isDrawing = false;
      _recalculateArea();
    });
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;

    return Scaffold(
      appBar: AppBar(
        title: Text(tr(widget.serviceName.toLowerCase(), lang)),
        actions: [
          if (_polygonPoints.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.undo_rounded),
              onPressed: _undoLastPoint,
              tooltip: tr('undo', lang),
            ),
          if (_polygonPoints.isNotEmpty)
            IconButton(
              icon: const Icon(Icons.delete_outline_rounded),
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
            onTap: _isDrawing ? null : _onMapTapped,
            markers: _markers,
            polygons: _polygons,
            polylines: _polylines,
            myLocationEnabled: true,
            myLocationButtonEnabled: false,
            scrollGesturesEnabled: !_isDrawing,
            zoomGesturesEnabled: !_isDrawing,
            rotateGesturesEnabled: !_isDrawing,
            tiltGesturesEnabled: !_isDrawing,
          ),
          if (_isDrawing)
            Positioned.fill(
              child: GestureDetector(
                behavior: HitTestBehavior.opaque,
                onPanStart: _onStrokeStart,
                onPanUpdate: _onStrokeUpdate,
                onPanEnd: _onStrokeEnd,
                child: CustomPaint(painter: _StrokePainter(_strokePoints)),
              ),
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
                    TextField(
                      controller: _searchController,
                      textInputAction: TextInputAction.search,
                      onSubmitted: (_) => _searchPlace(lang),
                      decoration: InputDecoration(
                        isDense: true,
                        hintText: tr('search_farm_location', lang),
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: _searching
                            ? const Padding(
                                padding: EdgeInsets.all(12),
                                child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                              )
                            : IconButton(
                                icon: const Icon(Icons.arrow_forward_rounded),
                                onPressed: () => _searchPlace(lang),
                              ),
                      ),
                    ),
                    if (_placeResults.isNotEmpty)
                      ConstrainedBox(
                        constraints: const BoxConstraints(maxHeight: 220),
                        child: ListView(
                          shrinkWrap: true,
                          padding: const EdgeInsets.only(top: 4),
                          children: [
                            for (final place in _placeResults)
                              ListTile(
                                dense: true,
                                contentPadding: EdgeInsets.zero,
                                leading: const Icon(Icons.place_outlined, color: AppColors.primary),
                                title: Text(place.name, style: const TextStyle(fontWeight: FontWeight.w600)),
                                subtitle: place.detail.isEmpty
                                    ? null
                                    : Text(place.detail, maxLines: 1, overflow: TextOverflow.ellipsis),
                                onTap: () => _selectPlace(place),
                              ),
                          ],
                        ),
                      ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      child: SegmentedButton<bool>(
                        segments: [
                          ButtonSegment(
                            value: false,
                            icon: const Icon(Icons.touch_app),
                            label: Text(tr('tap_mode', lang)),
                          ),
                          ButtonSegment(
                            value: true,
                            icon: const Icon(Icons.gesture),
                            label: Text(tr('draw_mode', lang)),
                          ),
                        ],
                        selected: {_isDrawing},
                        onSelectionChanged: (selection) => setState(() {
                          _isDrawing = selection.first;
                          _strokePoints.clear();
                        }),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      children: [
                        Container(
                          padding: const EdgeInsets.all(8),
                          decoration: const BoxDecoration(
                            color: AppColors.primarySoft,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(_isDrawing ? Icons.gesture : Icons.touch_app, color: AppColors.primary, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                tr(
                                  _isDrawing
                                      ? 'draw_hint'
                                      : _polygonPoints.length > 2
                                          ? 'drag_to_adjust'
                                          : 'tap_to_add',
                                  lang,
                                ),
                                style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 14),
                              ),
                              if (_polygonPoints.isNotEmpty)
                                Text(
                                  '${_polygonPoints.length} ${tr('points_added', lang)}',
                                  style: const TextStyle(color: AppColors.inkMuted, fontSize: 12),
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
                                style: const TextStyle(color: AppColors.inkMuted, fontSize: 12),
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
                                style: const TextStyle(color: AppColors.inkMuted, fontSize: 12),
                              ),
                              Text(
                                '${_estimatedHours.toStringAsFixed(1)} ${tr('hours', lang)}',
                                style: const TextStyle(
                                  fontSize: 18,
                                  fontWeight: FontWeight.bold,
                                  color: AppColors.primary,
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
                onPressed: () => Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => TractorListScreen(
                      serviceName: widget.serviceName,
                      fieldArea: _areaInAcres,
                      estimatedHours: _estimatedHours,
                      fieldLocation: _fieldCenter,
                    ),
                  ),
                ),
                child: Text(
                  '${tr('find_tractors', lang)} (${_estimatedHours.toStringAsFixed(1)} ${tr('hours', lang)})',
                  style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                ),
              ),
            ),
        ],
      ),
      floatingActionButton: Padding(
        // Sit above the full-width Find Tractors button once it appears.
        padding: EdgeInsets.only(bottom: _areaInAcres > 0 ? 64 : 0),
        child: FloatingActionButton(
          onPressed: _goToCurrentLocation,
          tooltip: tr('my_location', lang),
          backgroundColor: AppColors.surface,
          foregroundColor: AppColors.primary,
          child: const Icon(Icons.my_location_rounded),
        ),
      ),
    );
  }
}

class _StrokePainter extends CustomPainter {
  final List<Offset> points;

  _StrokePainter(this.points);

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final paint = Paint()
      ..color = Colors.yellowAccent
      ..strokeWidth = 4
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    canvas.drawPath(Path()..addPolygon(points, false), paint);
  }

  // The points list is mutated in place, so always repaint.
  @override
  bool shouldRepaint(_StrokePainter oldDelegate) => true;
}
