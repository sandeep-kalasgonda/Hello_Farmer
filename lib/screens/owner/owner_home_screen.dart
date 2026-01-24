import 'dart:async';
import 'package:flutter/material.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:provider/provider.dart';
import 'package:hello_farmer/models/user.dart';
import 'package:hello_farmer/services/auth_service.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/utils/translations.dart';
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

    return Scaffold(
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
                  );
                }).toSet();
              }

              return GoogleMap(
                mapType: MapType.normal,
                initialCameraPosition: const CameraPosition(target: LatLng(28.6139, 77.2090), zoom: 12),
                onMapCreated: (controller) => _controller.complete(controller),
                myLocationEnabled: true,
                myLocationButtonEnabled: false,
                zoomControlsEnabled: false,
                markers: _tractorMarkers,
              );
            },
          ),

          Positioned(
            top: 0,
            left: 0,
            right: 0,
            child: SafeArea(
              child: Container(
                margin: const EdgeInsets.all(16),
                padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(12),
                  boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.1), blurRadius: 10, offset: const Offset(0, 2))],
                ),
                child: Row(
                  children: [
                    IconButton(icon: const Icon(Icons.menu), onPressed: () => _scaffoldKey.currentState?.openDrawer()),
                    Expanded(
                      child: Text(_currentAddress, style: const TextStyle(fontSize: 16), maxLines: 1, overflow: TextOverflow.ellipsis),
                    ),
                    const SizedBox(width: 8),
                    const Icon(Icons.search, color: Colors.grey),
                  ],
                ),
              ),
            ),
          ),

          DraggableScrollableSheet(
            initialChildSize: 0.45,
            minChildSize: 0.45,
            maxChildSize: 0.85,
            builder: (context, scrollController) {
              return Container(
                decoration: const BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
                  boxShadow: [BoxShadow(color: Colors.black26, blurRadius: 10, offset: Offset(0, -2))],
                ),
                child: Column(
                  children: [
                    const SizedBox(height: 12),
                    Container(width: 40, height: 4, decoration: BoxDecoration(color: Colors.grey[300], borderRadius: BorderRadius.circular(2))),
                    const SizedBox(height: 16),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 20),
                      child: Consumer<LanguageService>(
                        builder: (context, lang, _) => Text(tr('owner_dashboard', lang.locale.languageCode), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Expanded(
                      child: ListView(
                        controller: scrollController,
                        padding: const EdgeInsets.symmetric(horizontal: 16),
                        children: [
                          _buildStatsRow(userId!),
                          const SizedBox(height: 16),
                          _buildQuickActions(),
                        ],
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          Positioned(
            bottom: MediaQuery.of(context).size.height * 0.5,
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

  Widget _buildStatsRow(String userId) {
    return StreamBuilder<QuerySnapshot>(
      stream: FirebaseFirestore.instance.collection('tractors').where('ownerId', isEqualTo: userId).snapshots(),
      builder: (context, tractorSnapshot) {
        return StreamBuilder<QuerySnapshot>(
          stream: FirebaseFirestore.instance.collection('bookings').where('ownerId', isEqualTo: userId).snapshots(),
          builder: (context, bookingSnapshot) {
            final tractorCount = tractorSnapshot.data?.docs.length ?? 0;
            final bookings = bookingSnapshot.data?.docs ?? [];
            final pendingCount = bookings.where((b) => b['status'] == 'pending').length;
            final totalEarnings = bookings.where((b) => b['status'] == 'completed').fold<double>(0, (sum, b) => sum + (b['totalPrice'] ?? 0));

            return Consumer<LanguageService>(
              builder: (context, lang, _) {
                final langCode = lang.locale.languageCode;
                return Column(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(20),
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: [Colors.green[700]!, Colors.green[500]!],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [
                          BoxShadow(
                            color: Colors.green.withOpacity(0.3),
                            blurRadius: 8,
                            offset: const Offset(0, 4),
                          ),
                        ],
                      ),
                      child: Column(
                        children: [
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              _buildMiniStat(tr('tractors', langCode), tractorCount.toString(), Icons.agriculture),
                              Container(width: 1, height: 40, color: Colors.white30),
                              _buildMiniStat(tr('requests', langCode), pendingCount.toString(), Icons.pending_actions),
                              Container(width: 1, height: 40, color: Colors.white30),
                              _buildMiniStat(tr('bookings', langCode), bookings.length.toString(), Icons.event_note),
                            ],
                          ),
                          const SizedBox(height: 16),
                          const Divider(color: Colors.white30, height: 1),
                          const SizedBox(height: 16),
                          Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(tr('total_earnings', langCode), style: const TextStyle(color: Colors.white70, fontSize: 12)),
                                  const SizedBox(height: 4),
                                  Text('₹${totalEarnings.toStringAsFixed(0)}', style: const TextStyle(color: Colors.white, fontSize: 28, fontWeight: FontWeight.bold)),
                                ],
                              ),
                              ElevatedButton.icon(
                                onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const EarningsScreen())),
                                icon: const Icon(Icons.arrow_forward, size: 16),
                                label: Text(tr('view', langCode)),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: Colors.white,
                                  foregroundColor: Colors.green[700],
                                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
                                  padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                  ],
                );
              },
            );
          },
        );
      },
    );
  }

  Widget _buildMiniStat(String label, String value, IconData icon) {
    return Expanded(
      child: Column(
        children: [
          Icon(icon, color: Colors.white, size: 24),
          const SizedBox(height: 8),
          Text(value, style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold)),
          const SizedBox(height: 2),
          Text(label, style: const TextStyle(color: Colors.white70, fontSize: 11), textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis),
        ],
      ),
    );
  }

  Widget _buildQuickActions() {
    return Consumer<LanguageService>(
      builder: (context, lang, _) {
        final langCode = lang.locale.languageCode;
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 12),
              child: Text(tr('quick_actions', langCode), style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold, color: Colors.grey[800])),
            ),
            Row(
              children: [
                Expanded(
                  child: _buildActionCard(
                    tr('my_tractors', langCode),
                    Icons.agriculture,
                    Colors.green,
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const MyTractorsScreen())),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: _buildActionCard(
                    tr('requests', langCode),
                    Icons.list_alt,
                    Colors.orange,
                    () => Navigator.push(context, MaterialPageRoute(builder: (_) => const BookingRequestsScreen())),
                  ),
                ),
              ],
            ),
          ],
        );
      },
    );
  }

  Widget _buildActionCard(String title, IconData icon, Color color, VoidCallback onTap) {
    return Card(
      elevation: 2,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: color.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Icon(icon, color: color, size: 32),
              ),
              const SizedBox(height: 12),
              Text(title, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13), textAlign: TextAlign.center),
            ],
          ),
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
                    displayName.substring(0, 1).toUpperCase(),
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
