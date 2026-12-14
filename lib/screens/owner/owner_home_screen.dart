import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:hello_farmer/models/booking.dart';
import 'package:hello_farmer/models/user.dart';
import 'package:hello_farmer/services/auth_service.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/theme/map_style.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/app_drawer.dart';
import 'package:hello_farmer/widgets/ui.dart';
import 'package:hello_farmer/screens/owner/add_tractor_screen.dart';
import 'package:hello_farmer/screens/owner/my_tractors_screen.dart';
import 'package:hello_farmer/screens/owner/booking_requests_screen.dart';
import 'package:hello_farmer/screens/owner/earnings_screen.dart';
import 'package:hello_farmer/screens/profile_screen.dart';

class OwnerHomeScreen extends StatefulWidget {
  const OwnerHomeScreen({super.key});

  @override
  State<OwnerHomeScreen> createState() => _OwnerHomeScreenState();
}

class _OwnerHomeScreenState extends State<OwnerHomeScreen> {
  final AuthService _auth = AuthService();
  final Completer<GoogleMapController> _controller = Completer();
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  Set<Marker> _tractorMarkers = {};
  String _currentAddress = "Fetching location...";

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) => _requestLocationPermission());
  }

  Future<void> _requestLocationPermission() async {
    final status = await Permission.location.request();
    if (status.isGranted) {
      _goToCurrentUserLocation();
    }
  }

  Future<void> _goToCurrentUserLocation() async {
    try {
      final position = await Geolocator.getCurrentPosition(desiredAccuracy: LocationAccuracy.high);
      final address = await _getAddressFromLatLng(position.latitude, position.longitude);
      if (!mounted) return;
      setState(() => _currentAddress = address ?? "Address not found");
      final controller = await _controller.future;
      controller.animateCamera(CameraUpdate.newCameraPosition(
        CameraPosition(target: LatLng(position.latitude, position.longitude), zoom: 14.0),
      ));
    } catch (_) {
      setState(() => _currentAddress = "Could not get location");
    }
  }

  Future<String?> _getAddressFromLatLng(double lat, double lng) async {
    try {
      final placemarks = await placemarkFromCoordinates(lat, lng);
      if (placemarks.isNotEmpty) {
        final p = placemarks.first;
        return [p.street, p.subLocality, p.locality].where((e) => e != null && e!.isNotEmpty).join(', ');
      }
    } catch (_) {}
    return null;
  }

  @override
  Widget build(BuildContext context) {
    final userId = FirebaseAuth.instance.currentUser?.uid;
    final user = Provider.of<CustomUser?>(context);
    final lang = Provider.of<LanguageService>(context).locale.languageCode;
    final screenHeight = MediaQuery.of(context).size.height;
    const sheetFraction = 0.55;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: Scaffold(
        key: _scaffoldKey,
        drawer: _buildDrawer(context, user),
        body: Stack(
          children: [
            StreamBuilder<QuerySnapshot>(
              stream: FirebaseFirestore.instance.collection('tractors').where('ownerId', isEqualTo: userId).snapshots(),
              builder: (context, snapshot) {
                if (snapshot.hasData) {
                  _tractorMarkers = snapshot.data!.docs.map((doc) {
                    final data = doc.data() as Map<String, dynamic>;
                    final location = data['location'] as GeoPoint;
                    return Marker(
                      markerId: MarkerId(doc.id),
                      position: LatLng(location.latitude, location.longitude),
                      icon: BitmapDescriptor.defaultMarkerWithHue(BitmapDescriptor.hueGreen),
                      infoWindow: InfoWindow(title: data['name'] as String?),
                    );
                  }).toSet();
                }

                return GoogleMap(
                  mapType: MapType.normal,
                  style: cleanMapStyle,
                  initialCameraPosition: const CameraPosition(target: LatLng(28.6139, 77.2090), zoom: 12),
                  onMapCreated: (controller) => _controller.complete(controller),
                  padding: EdgeInsets.only(bottom: screenHeight * sheetFraction),
                  myLocationEnabled: true,
                  myLocationButtonEnabled: false,
                  zoomControlsEnabled: false,
                  mapToolbarEnabled: false,
                  markers: _tractorMarkers,
                );
              },
            ),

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
              child: FloatingCircleButton(icon: Icons.my_location_rounded, onTap: _goToCurrentUserLocation),
            ),

            DraggableScrollableSheet(
              initialChildSize: sheetFraction,
              minChildSize: 0.3,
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
                          decoration: BoxDecoration(color: AppColors.outline, borderRadius: BorderRadius.circular(2)),
                        ),
                      ),
                      Text(
                        '${tr('hello', lang)}, ${(user?.name?.trim().isNotEmpty ?? false) ? user!.name!.trim().split(' ').first : tr('owner', lang)}',
                        style: Theme.of(context).textTheme.bodyMedium,
                      ),
                      const SizedBox(height: 2),
                      Text(tr('owner_dashboard', lang), style: Theme.of(context).textTheme.headlineSmall),
                      const SizedBox(height: 16),
                      if (userId != null) _buildStats(userId, lang),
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

  Widget _buildStats(String userId, String lang) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('tractors').where('ownerId', isEqualTo: userId).snapshots(),
      builder: (context, tractorSnapshot) {
        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('bookings').where('ownerId', isEqualTo: userId).snapshots(),
          builder: (context, bookingSnapshot) {
            final now = DateTime.now();
            final tractorCount = tractorSnapshot.data?.docs.length ?? 0;
            final bookings = (bookingSnapshot.data?.docs ?? []).map(Booking.fromFirestore).toList();
            final pendingCount = bookings.where((b) => b.displayStatusAt(now) == 'pending').length;
            final activeCount = bookings.where((b) => b.status == 'confirmed').length;
            final completed = bookings.where((b) => b.status == 'completed');
            final totalEarnings = completed.fold<double>(0, (sum, b) => sum + b.totalPrice);

            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Material(
                  color: AppColors.primaryDark,
                  borderRadius: BorderRadius.circular(AppRadius.xl),
                  child: InkWell(
                    borderRadius: BorderRadius.circular(AppRadius.xl),
                    onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EarningsScreen())),
                    child: Padding(
                      padding: const EdgeInsets.all(20),
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  tr('total_earnings', lang),
                                  style: const TextStyle(color: Colors.white70, fontWeight: FontWeight.w500),
                                ),
                                const SizedBox(height: 4),
                                Text(
                                  '₹${totalEarnings.toStringAsFixed(0)}',
                                  style: const TextStyle(color: Colors.white, fontSize: 32, fontWeight: FontWeight.w800),
                                ),
                                const SizedBox(height: 2),
                                Text(
                                  '${completed.length} ${tr('completed_bookings', lang)}',
                                  style: const TextStyle(color: Colors.white70, fontSize: 13),
                                ),
                              ],
                            ),
                          ),
                          const Icon(Icons.chevron_right_rounded, color: Colors.white, size: 28),
                        ],
                      ),
                    ),
                  ),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(child: _statTile(tr('new_requests', lang), pendingCount, Icons.inbox_rounded, highlight: pendingCount > 0)),
                    const SizedBox(width: 10),
                    Expanded(child: _statTile(tr('active_jobs', lang), activeCount, Icons.agriculture_rounded)),
                    const SizedBox(width: 10),
                    Expanded(child: _statTile(tr('tractors', lang), tractorCount, Icons.directions_car_filled_rounded)),
                  ],
                ),
                const SizedBox(height: 24),
                SectionHeader(title: tr('quick_actions', lang)),
                const SizedBox(height: 8),
                _actionTile(
                  icon: Icons.inbox_rounded,
                  label: tr('booking_requests', lang),
                  badge: pendingCount,
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BookingRequestsScreen())),
                ),
                _actionTile(
                  icon: Icons.agriculture_rounded,
                  label: tr('my_tractors', lang),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyTractorsScreen())),
                ),
                _actionTile(
                  icon: Icons.add_circle_outline_rounded,
                  label: tr('add_tractor', lang),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const AddTractorScreen())),
                ),
                _actionTile(
                  icon: Icons.payments_outlined,
                  label: tr('earnings', lang),
                  onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EarningsScreen())),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Widget _statTile(String label, int value, IconData icon, {bool highlight = false}) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: highlight ? AppColors.accentSoft : AppColors.background,
        borderRadius: BorderRadius.circular(AppRadius.lg),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 20, color: highlight ? AppColors.warning : AppColors.inkMuted),
          const SizedBox(height: 8),
          Text(
            '$value',
            style: TextStyle(
              fontSize: 22,
              fontWeight: FontWeight.w800,
              color: highlight ? AppColors.warning : AppColors.ink,
            ),
          ),
          Text(
            label,
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(fontSize: 12, color: AppColors.inkMuted, fontWeight: FontWeight.w500),
          ),
        ],
      ),
    );
  }

  Widget _actionTile({required IconData icon, required String label, required VoidCallback onTap, int badge = 0}) {
    return ListTile(
      contentPadding: const EdgeInsets.symmetric(horizontal: 4),
      leading: Container(
        padding: const EdgeInsets.all(10),
        decoration: BoxDecoration(color: AppColors.primarySoft, borderRadius: BorderRadius.circular(AppRadius.md)),
        child: Icon(icon, color: AppColors.primary),
      ),
      title: Text(label, style: const TextStyle(fontWeight: FontWeight.w600, color: AppColors.ink)),
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (badge > 0)
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
              decoration: BoxDecoration(color: AppColors.accent, borderRadius: BorderRadius.circular(AppRadius.xl)),
              child: Text('$badge', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 12)),
            ),
          const SizedBox(width: 4),
          const Icon(Icons.chevron_right_rounded, color: AppColors.inkFaint),
        ],
      ),
      onTap: onTap,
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
          icon: Icons.inbox_rounded,
          label: tr('booking_requests', langCode),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BookingRequestsScreen())),
        ),
        AppDrawerItem(
          icon: Icons.agriculture_rounded,
          label: tr('my_tractors', langCode),
          onTap: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyTractorsScreen())),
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
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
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
