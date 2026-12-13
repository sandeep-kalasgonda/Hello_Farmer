import 'dart:async';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'package:hello_farmer/constants/app_constants.dart';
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
import 'package:hello_farmer/screens/field_selection_screen.dart';
import 'package:hello_farmer/screens/service_selection_screen.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/theme/map_style.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/app_drawer.dart';
import 'package:hello_farmer/widgets/ui.dart';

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
      _nearbyTractors = tractorsWithDistance
          .where((e) => (e['distance'] as double) <= AppConstants.searchRadiusMeters)
          .take(5)
          .map((e) => e['tractor'] as Tractor)
          .toList();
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
    final lang = Provider.of<LanguageService>(context).locale.languageCode;
    final screenHeight = MediaQuery.of(context).size.height;
    const sheetFraction = 0.46;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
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
                style: cleanMapStyle,
                initialCameraPosition: const CameraPosition(
                  target: LatLng(28.6139, 77.2090),
                  zoom: 12,
                ),
                onMapCreated: (GoogleMapController controller) {
                  _controller.complete(controller);
                },
                padding: EdgeInsets.only(bottom: screenHeight * sheetFraction),
                myLocationEnabled: true,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: false,
                mapToolbarEnabled: false,
                markers: _tractorMarkers,
              );
            },
          ),

          // Top bar: menu + current location
          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Row(
                  children: [
                    FloatingCircleButton(
                      icon: Icons.menu_rounded,
                      onTap: () => _scaffoldKey.currentState?.openDrawer(),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
                        decoration: BoxDecoration(
                          color: AppColors.surface,
                          borderRadius: BorderRadius.circular(AppRadius.xl),
                          boxShadow: AppShadows.floating,
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.location_on_rounded, color: AppColors.primary, size: 22),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                mainAxisSize: MainAxisSize.min,
                                children: [
                                  Text(
                                    tr('your_location', lang),
                                    style: const TextStyle(fontSize: 11, color: AppColors.inkFaint, fontWeight: FontWeight.w500),
                                  ),
                                  Text(
                                    _currentAddress,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600, color: AppColors.ink),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),

          Positioned(
            bottom: screenHeight * sheetFraction + 16,
            right: 16,
            child: FloatingCircleButton(
              icon: Icons.my_location_rounded,
              onTap: _goToCurrentUserLocation,
            ),
          ),

          DraggableScrollableSheet(
            initialChildSize: sheetFraction,
            minChildSize: 0.28,
            maxChildSize: 0.92,
            snap: true,
            snapSizes: const [sheetFraction],
            builder: (context, scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: AppColors.surface,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.xl)),
                  boxShadow: AppShadows.floating,
                ),
                child: ListView(
                  controller: scrollController,
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 24),
                  children: [
                    Center(
                      child: Container(
                        margin: const EdgeInsets.symmetric(vertical: 12),
                        width: 36,
                        height: 4,
                        decoration: BoxDecoration(
                          color: AppColors.outline,
                          borderRadius: BorderRadius.circular(2),
                        ),
                      ),
                    ),
                    Text(
                      '${tr('hello', lang)}, ${_firstName(user)}',
                      style: Theme.of(context).textTheme.bodyMedium,
                    ),
                    const SizedBox(height: 2),
                    Text(
                      tr('what_do_you_need', lang),
                      style: Theme.of(context).textTheme.headlineSmall,
                    ),
                    const SizedBox(height: 16),
                    GridView(
                      shrinkWrap: true,
                      padding: EdgeInsets.zero,
                      physics: const NeverScrollableScrollPhysics(),
                      gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                        crossAxisCount: 3,
                        mainAxisSpacing: 12,
                        crossAxisSpacing: 12,
                        mainAxisExtent: ServiceTile.extent(context),
                      ),
                      children: [
                        for (final service in ServiceSelectionScreen.services)
                          ServiceTile(
                            label: tr((service['name'] as String).toLowerCase(), lang),
                            subtitle: '~${service['time']} hr/${tr('acre', lang)}',
                            icon: service['icon'] as IconData,
                            color: service['color'] as Color,
                            onTap: () => Navigator.push(
                              context,
                              MaterialPageRoute(
                                builder: (_) => FieldSelectionScreen(
                                  serviceName: service['name'] as String,
                                  timePerAcre: service['time'] as double,
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 28),
                    SectionHeader(
                      title: tr('tractors_near_you', lang),
                      trailing: _nearbyTractors.isEmpty
                          ? null
                          : Text(
                              '${_nearbyTractors.length} ${tr('nearby', lang)}',
                              style: Theme.of(context).textTheme.bodySmall,
                            ),
                    ),
                    const SizedBox(height: 12),
                    if (_nearbyTractors.isEmpty)
                      _buildEmptyState()
                    else
                      for (final tractor in _nearbyTractors) _buildTractorCard(tractor, user!),
                  ],
                ),
              );
            },
          ),
        ],
      ),
      ),
    );
  }

  String _firstName(CustomUser? user) {
    final name = user?.name?.trim();
    if (name != null && name.isNotEmpty) return name.split(' ').first;
    final email = user?.email ?? FirebaseAuth.instance.currentUser?.email;
    if (email != null && email.isNotEmpty) return email.split('@').first;
    return tr('farmer', Provider.of<LanguageService>(context, listen: false).locale.languageCode);
  }

  Widget _buildEmptyState() {
    final lang = Provider.of<LanguageService>(context, listen: false).locale.languageCode;
    return EmptyState(
      icon: Icons.agriculture_rounded,
      title: tr('no_tractors', lang),
      message: tr('no_tractors_hint', lang),
      // Sample tractors belong to made-up owners, so they must never reach real users.
      action: !kDebugMode
          ? null
          : TextButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AddSampleDataScreen()),
              ),
              child: Text(tr('add_sample_data', lang)),
            ),
    );
  }

  Widget _buildTractorCard(Tractor tractor, CustomUser user) {
    final lang = Provider.of<LanguageService>(context, listen: false).locale.languageCode;
    final distance = _tractorDistances[tractor.id];
    final type = tractor.type.isEmpty ? '' : tractor.type[0].toUpperCase() + tractor.type.substring(1);

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.lg),
          onTap: () => Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const ServiceSelectionScreen()),
          ),
          child: Ink(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.outline),
            ),
            child: Row(
              children: [
                TractorAvatar(imageUrl: tractor.imageUrl),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.baseline,
                        textBaseline: TextBaseline.alphabetic,
                        children: [
                          Expanded(
                            child: Text(
                              tractor.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700, color: AppColors.ink),
                            ),
                          ),
                          Text(
                            '₹${tractor.pricePerHour.toStringAsFixed(0)}',
                            style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: AppColors.ink),
                          ),
                          const Text('/hr', style: TextStyle(fontSize: 12, color: AppColors.inkFaint)),
                        ],
                      ),
                      const SizedBox(height: 2),
                      Text(
                        type,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 13, color: AppColors.inkMuted),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          RatingLabel(rating: tractor.rating, count: tractor.ratingCount, lang: lang),
                          if (distance != null) ...[
                            const SizedBox(width: 12),
                            const Icon(Icons.near_me_rounded, size: 14, color: AppColors.primary),
                            const SizedBox(width: 3),
                            Text(
                              formatDistance(distance),
                              style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w600, color: AppColors.primary),
                            ),
                          ],
                        ],
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildDrawer(BuildContext context, CustomUser? user) {
    final langCode = Provider.of<LanguageService>(context, listen: false).locale.languageCode;

    return AppDrawer(
      user: user,
      logoutLabel: tr('logout', langCode),
      onLogout: _auth.signOut,
      items: [
        AppDrawerItem(
          icon: Icons.event_note_rounded,
          label: tr('my_bookings', langCode),
          onTap: () {
            if (user != null) {
              Navigator.push(context, MaterialPageRoute(builder: (_) => MyBookingsScreen(user: user)));
            }
          },
        ),
        AppDrawerItem(
          icon: Icons.person_rounded,
          label: tr('profile', langCode),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const ProfileScreen())),
        ),
        AppDrawerItem(
          icon: Icons.translate_rounded,
          label: tr('select_language', langCode),
          onTap: () => _showLanguageDialog(context),
        ),
      ],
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
