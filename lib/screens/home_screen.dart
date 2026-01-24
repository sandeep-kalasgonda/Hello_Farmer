import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'package:hello_farmer/models/user.dart';
import 'package:hello_farmer/screens/my_bookings_screen.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:firebase_auth/firebase_auth.dart';

import 'package:hello_farmer/models/tractor.dart';
import 'package:hello_farmer/screens/profile_screen.dart';
import 'package:hello_farmer/screens/tractor_detail_screen.dart';
import 'package:hello_farmer/services/auth_service.dart';
import 'package:hello_farmer/services/database.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/screens/add_sample_data_screen.dart';
import 'package:hello_farmer/screens/service_selection_screen.dart';
import 'package:hello_farmer/utils/translations.dart';

class MyHomePage extends StatefulWidget {
  const MyHomePage({super.key, required this.title});
  final String title;

  @override
  State<MyHomePage> createState() => _MyHomePageState();
}

class _MyHomePageState extends State<MyHomePage> {
  final AuthService _auth = AuthService();
  final DatabaseService _db = DatabaseService();
  final Completer<GoogleMapController> _controller = Completer();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();

  Set<Marker> _tractorMarkers = {};
  String _currentAddress = "Fetching location...";
  List<Tractor> _tractors = [];
  List<Tractor> _nearbyTractors = [];
  Tractor? _selectedTractor;
  Position? _currentPosition;
  BitmapDescriptor? _tractorIcon;

  @override
  void initState() {
    super.initState();
    _createTractorIcon();
    WidgetsBinding.instance.addPostFrameCallback((_) => _requestLocationPermission());
  }

  Future<void> _createTractorIcon() async {
    final icon = await _createMarkerIcon();
    setState(() {
      _tractorIcon = icon;
    });
  }

  Future<BitmapDescriptor> _createMarkerIcon() async {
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
    
    return BitmapDescriptor.fromBytes(buffer);
  }

  Future<void> _requestLocationPermission() async {
    final status = await Permission.location.request();
    if (status.isGranted) {
      _goToCurrentUserLocation();
    }
  }

  Future<void> _goToCurrentUserLocation() async {
    try {
      final position = await Geolocator.getCurrentPosition(
        desiredAccuracy: LocationAccuracy.high,
      );

      setState(() {
        _currentPosition = position;
      });

      final address = await _getAddressFromLatLng(position.latitude, position.longitude);

      if (!mounted) return;

      setState(() {
        _currentAddress = address ?? "Address not found";
      });

      final GoogleMapController controller = await _controller.future;
      controller.animateCamera(CameraUpdate.newCameraPosition(
        CameraPosition(
          target: LatLng(position.latitude, position.longitude),
          zoom: 14.0,
        ),
      ));

      _updateNearbyTractors();
    } catch (_) {
      setState(() {
        _currentAddress = "Could not get location";
      });
    }
  }

  Map<String, double> _tractorDistances = {};

  void _updateNearbyTractors() {
    if (_currentPosition == null) return;

    final tractorsWithDistance = _tractors.map((tractor) {
      final distance = Geolocator.distanceBetween(
        _currentPosition!.latitude,
        _currentPosition!.longitude,
        tractor.location.latitude,
        tractor.location.longitude,
      );
      return {'tractor': tractor, 'distance': distance};
    }).toList();

    tractorsWithDistance.sort((a, b) => (a['distance'] as double).compareTo(b['distance'] as double));

    setState(() {
      _nearbyTractors = tractorsWithDistance.take(5).map((e) => e['tractor'] as Tractor).toList();
      _tractorDistances = Map.fromEntries(
        tractorsWithDistance.map((e) => MapEntry((e['tractor'] as Tractor).id, e['distance'] as double)),
      );
    });
  }

  Future<String?> _getAddressFromLatLng(double lat, double lng) async {
    try {
      final placemarks = await placemarkFromCoordinates(lat, lng);
      if (placemarks.isNotEmpty) {
        final p = placemarks.first;
        return [p.street, p.subLocality, p.locality]
            .where((e) => e != null && e!.isNotEmpty)
            .join(', ');
      }
    } catch (_) {}
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final user = Provider.of<CustomUser?>(context);

    return Scaffold(
      key: _scaffoldKey,
      drawer: _buildDrawer(context, user),
      body: Stack(
        children: [
          StreamBuilder<List<Tractor>>(
            stream: _db.tractors,
            builder: (context, snapshot) {
              if (snapshot.hasData) {
                _tractors = snapshot.data!;
                WidgetsBinding.instance.addPostFrameCallback((_) {
                  _updateNearbyTractors();
                });
                _tractorMarkers = _tractors
                    .map((t) => Marker(
                          markerId: MarkerId(t.id),
                          position: LatLng(t.location.latitude, t.location.longitude),
                          icon: _tractorIcon ?? BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
                          infoWindow: InfoWindow(title: t.name, snippet: '₹${t.pricePerHour.toStringAsFixed(0)}/hr'),
                          onTap: () => setState(() => _selectedTractor = t),
                        ))
                    .toSet();
              }

              return GoogleMap(
                mapType: MapType.normal,
                initialCameraPosition: const CameraPosition(
                  target: LatLng(28.6139, 77.2090),
                  zoom: 12,
                ),
                onMapCreated: (GoogleMapController controller) {
                  _controller.complete(controller);
                },
                myLocationEnabled: true,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: false,
                markers: _tractorMarkers,
              );
            },
          ),
          
          // Top Bar
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Column(
                children: [
                  Container(
                    margin: const EdgeInsets.all(16),
                    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(12),
                      boxShadow: [
                        BoxShadow(
                          color: Colors.black.withOpacity(0.1),
                          blurRadius: 10,
                          offset: const Offset(0, 2),
                        ),
                      ],
                    ),
                    child: Row(
                      children: [
                        IconButton(
                          icon: const Icon(Icons.menu),
                          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
                        ),
                        Expanded(
                          child: Text(
                            _currentAddress,
                            style: const TextStyle(fontSize: 16),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        const SizedBox(width: 8),
                        const Icon(Icons.search, color: Colors.grey),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 16),
                    child: Consumer<LanguageService>(
                      builder: (context, lang, _) {
                        return ElevatedButton.icon(
                          onPressed: () => Navigator.push(
                            context,
                            MaterialPageRoute(builder: (_) => const ServiceSelectionScreen()),
                          ),
                          icon: const Icon(Icons.add_circle_outline),
                          label: Text(tr('book_service', lang.locale.languageCode)),
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.green[700],
                            foregroundColor: Colors.white,
                            minimumSize: const Size(double.infinity, 48),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(12),
                            ),
                          ),
                        );
                      },
                    ),
                  ),
                ],
              ),
            ),
          ),

          // Bottom Sheet
          DraggableScrollableSheet(
            initialChildSize: 0.35,
            minChildSize: 0.35,
            maxChildSize: 0.85,
            builder: (context, scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [
                    BoxShadow(
                      color: Colors.black26,
                      blurRadius: 10,
                      offset: Offset(0, -2),
                    ),
                  ],
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Container(
                      width: 40,
                      height: 4,
                      decoration: BoxDecoration(
                        color: Colors.grey[300],
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Consumer<LanguageService>(
                        builder: (context, lang, _) {
                          return Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                tr('available_tractors', lang.locale.languageCode),
                                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
                              ),
                              Text(
                                '${_nearbyTractors.length} nearby',
                                style: TextStyle(color: Colors.grey[600]),
                              ),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: _nearbyTractors.isEmpty
                          ? _buildEmptyState()
                          : ListView.builder(
                              controller: scrollController,
                              padding: const EdgeInsets.symmetric(horizontal: 16),
                              itemCount: _nearbyTractors.length,
                              itemBuilder: (context, index) {
                                final tractor = _nearbyTractors[index];
                                return _buildTractorCard(tractor, user!);
                              },
                            ),
                    ),
                  ],
                ),
              );
            },
          ),

          // Floating Action Button
          Positioned(
            bottom: MediaQuery.of(context).size.height * 0.4,
            right: 16,
            child: FloatingActionButton(
              onPressed: _goToCurrentUserLocation,
              backgroundColor: Colors.white,
              child: const Icon(Icons.my_location, color: Colors.black),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.agriculture_outlined, size: 40, color: Colors.grey[400]),
            const SizedBox(height: 8),
            Text(
              'No tractors available',
              style: TextStyle(fontSize: 13, color: Colors.grey[600]),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddSampleDataScreen()),
              ),
              child: const Text('Add Sample Data', style: TextStyle(fontSize: 12)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildTractorCard(Tractor tractor, CustomUser user) {
    final distance = _tractorDistances[tractor.id];
    final distanceText = distance != null ? '${(distance / 1000).toStringAsFixed(1)} km' : '';
    final eta = distance != null ? '${(distance / 1000 / 30 * 60).toInt()} min' : '';

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => const ServiceSelectionScreen()),
      ),
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.06),
              blurRadius: 8,
              offset: const Offset(0, 2),
            ),
          ],
        ),
        child: Row(
          children: [
            Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                color: Colors.green[50],
                borderRadius: BorderRadius.circular(12),
              ),
              child: ClipRRect(
                borderRadius: BorderRadius.circular(12),
                child: Image.network(
                  tractor.imageUrl,
                  fit: BoxFit.cover,
                  errorBuilder: (context, error, stackTrace) => Icon(
                    Icons.agriculture,
                    color: Colors.green[700],
                    size: 36,
                  ),
                ),
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          tractor.name,
                          style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w600),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (distance != null) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: Colors.green[50],
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Text(
                            distanceText,
                            style: TextStyle(
                              fontSize: 12,
                              fontWeight: FontWeight.w600,
                              color: Colors.green[700],
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      Icon(Icons.star, size: 15, color: Colors.amber[700]),
                      const SizedBox(width: 4),
                      Text(
                        tractor.rating.toStringAsFixed(1),
                        style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500),
                      ),
                      const SizedBox(width: 4),
                      Flexible(
                        child: Text(
                          '• ${tractor.type}${eta.isNotEmpty ? ' • $eta away' : ''}',
                          style: TextStyle(color: Colors.grey[600], fontSize: 13),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Text(
                        '₹${tractor.pricePerHour.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: Colors.grey[900],
                          fontSize: 18,
                        ),
                      ),
                      Text(
                        '/hr',
                        style: TextStyle(
                          color: Colors.grey[600],
                          fontSize: 14,
                        ),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context, CustomUser? user) {
    final lang = Provider.of<LanguageService>(context, listen: false);
    final langCode = lang.locale.languageCode;
    final firebaseUser = FirebaseAuth.instance.currentUser;
    final displayName = user?.name ?? user?.email?.split('@')[0] ?? firebaseUser?.email?.split('@')[0] ?? 'User';
    final displayEmail = user?.phone ?? user?.email ?? firebaseUser?.email ?? '';

    return Drawer(
      child: Column(
        children: [
          DrawerHeader(
            decoration: BoxDecoration(
              gradient: LinearGradient(
                colors: [Colors.green[700]!, Colors.green[500]!],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
              ),
            ),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: Colors.white,
                  child: Text(
                    displayName.isNotEmpty ? displayName.substring(0, 1).toUpperCase() : 'U',
                    style: TextStyle(color: Colors.green[700], fontSize: 32, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        displayName,
                        style: const TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      const SizedBox(height: 4),
                      Text(
                        displayEmail,
                        style: const TextStyle(color: Colors.white70, fontSize: 13),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          ListTile(
            leading: Icon(Icons.event_note, color: Colors.green[700]),
            title: Text(tr('my_bookings', langCode)),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () {
              Navigator.pop(context);
              if (user != null) {
                Navigator.push(context, MaterialPageRoute(builder: (_) => MyBookingsScreen(user: user)));
              }
            },
          ),
          ListTile(
            leading: Icon(Icons.person, color: Colors.green[700]),
            title: Text(tr('profile', langCode)),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () {
              Navigator.pop(context);
              Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen()));
            },
          ),
          ListTile(
            leading: Icon(Icons.language, color: Colors.green[700]),
            title: Text(tr('select_language', langCode)),
            trailing: const Icon(Icons.arrow_forward_ios, size: 16),
            onTap: () {
              Navigator.pop(context);
              _showLanguageDialog(context);
            },
          ),
          const Spacer(),
          const Divider(),
          ListTile(
            leading: const Icon(Icons.logout, color: Colors.red),
            title: Text(tr('logout', langCode)),
            onTap: () {
              Navigator.pop(context);
              _auth.signOut();
            },
          ),
          const SizedBox(height: 8),
        ],
      ),
    );
  }

  void _showProfileMenu(BuildContext context, CustomUser? user) {
    final lang = Provider.of<LanguageService>(context, listen: false);
    final langCode = lang.locale.languageCode;

    showModalBottomSheet(
      context: context,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            // User Profile Header
            Row(
              children: [
                CircleAvatar(
                  radius: 32,
                  backgroundColor: Colors.green[700],
                  child: Text(
                    user?.name?.substring(0, 1).toUpperCase() ?? user?.email?.substring(0, 1).toUpperCase() ?? 'U',
                    style: const TextStyle(color: Colors.white, fontSize: 24, fontWeight: FontWeight.bold),
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        user?.name ?? user?.email?.split('@')[0] ?? 'User',
                        style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                      ),
                      const SizedBox(height: 4),
                      Text(
                        user?.phone ?? user?.email ?? '',
                        style: TextStyle(color: Colors.grey[600], fontSize: 14),
                      ),
                    ],
                  ),
                ),
                IconButton(
                  icon: const Icon(Icons.edit),
                  onPressed: () {
                    Navigator.pop(context);
                    Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen()));
                  },
                ),
              ],
            ),
            const SizedBox(height: 20),
            Divider(color: Colors.grey[300]),
            const SizedBox(height: 8),
            ListTile(
              leading: Icon(Icons.event_note, color: Colors.green[700]),
              title: Text(tr('my_bookings', langCode)),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                Navigator.pop(context);
                if (user != null) {
                  Navigator.push(context, MaterialPageRoute(builder: (_) => MyBookingsScreen(user: user)));
                }
              },
            ),
            ListTile(
              leading: Icon(Icons.language, color: Colors.green[700]),
              title: Text(tr('select_language', langCode)),
              trailing: const Icon(Icons.arrow_forward_ios, size: 16),
              onTap: () {
                Navigator.pop(context);
                _showLanguageDialog(context);
              },
            ),
            ListTile(
              leading: const Icon(Icons.logout, color: Colors.red),
              title: Text(tr('logout', langCode), style: const TextStyle(color: Colors.red)),
              onTap: () {
                Navigator.pop(context);
                _auth.signOut();
              },
            ),
          ],
        ),
      ),
    );
  }

  void _showLanguageDialog(BuildContext context) {
    final lang = Provider.of<LanguageService>(context, listen: false);
    final currentLang = lang.locale.languageCode;

    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(tr('select_language', currentLang)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            _languageOption(context, 'en', tr('english', currentLang), currentLang),
            _languageOption(context, 'hi', tr('hindi', currentLang), currentLang),
            _languageOption(context, 'mr', tr('marathi', currentLang), currentLang),
            _languageOption(context, 'kn', tr('kannada', currentLang), currentLang),
          ],
        ),
      ),
    );
  }

  Widget _languageOption(BuildContext context, String code, String name, String currentLang) {
    final lang = Provider.of<LanguageService>(context, listen: false);
    final isSelected = currentLang == code;

    return ListTile(
      title: Text(name),
      trailing: isSelected ? const Icon(Icons.check, color: Colors.green) : null,
      onTap: () {
        lang.setLanguage(code);
        Navigator.pop(context);
      },
    );
  }
}
