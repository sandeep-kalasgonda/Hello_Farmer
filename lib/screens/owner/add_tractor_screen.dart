import 'package:flutter/material.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:geocoding/geocoding.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:provider/provider.dart';
import 'dart:async';

class AddTractorScreen extends StatefulWidget {
  const AddTractorScreen({super.key});

  @override
  State<AddTractorScreen> createState() => _AddTractorScreenState();
}

class _AddTractorScreenState extends State<AddTractorScreen> {
  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _imageController = TextEditingController();
  final _searchController = TextEditingController();
  final _phoneController = TextEditingController();
  final Completer<GoogleMapController> _mapController = Completer();
  
  final Map<String, int> _defaultPrices = {
    'plowing': 500,
    'cultivating': 400,
    'harvesting': 600,
    'leveling': 350,
    'seeding': 300,
    'spraying': 250,
  };
  
  final Map<String, bool> _selectedServices = {
    'plowing': false,
    'cultivating': false,
    'harvesting': false,
    'leveling': false,
    'seeding': false,
    'spraying': false,
  };
  
  final Map<String, TextEditingController> _priceControllers = {};
  LatLng? _selectedLocation;
  bool _loading = false;
  bool _useCurrentLocation = true;
  List<Location> _searchResults = [];

  @override
  void initState() {
    super.initState();
    _defaultPrices.forEach((service, price) {
      _priceControllers[service] = TextEditingController(text: price.toString());
    });
    _getCurrentLocation();
  }

  Future<void> _getCurrentLocation() async {
    try {
      final position = await Geolocator.getCurrentPosition();
      setState(() {
        _selectedLocation = LatLng(position.latitude, position.longitude);
      });
      final controller = await _mapController.future;
      controller.animateCamera(CameraUpdate.newLatLng(_selectedLocation!));
    } catch (_) {}
  }

  Future<void> _searchLocation(String query) async {
    if (query.isEmpty) {
      setState(() => _searchResults = []);
      return;
    }
    try {
      final locations = await locationFromAddress(query);
      setState(() => _searchResults = locations);
    } catch (_) {
      setState(() => _searchResults = []);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Location not found'), backgroundColor: Colors.red),
      );
    }
  }

  Future<void> _selectLocation(Location location) async {
    setState(() {
      _selectedLocation = LatLng(location.latitude, location.longitude);
      _searchResults = [];
      _searchController.clear();
    });
    final controller = await _mapController.future;
    controller.animateCamera(CameraUpdate.newCameraPosition(
      CameraPosition(target: _selectedLocation!, zoom: 14),
    ));
  }

  Future<void> _addTractor() async {
    if (!_formKey.currentState!.validate()) return;
    if (_selectedLocation == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select location'), backgroundColor: Colors.red),
      );
      return;
    }
    if (!_selectedServices.values.any((v) => v)) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select at least one service'), backgroundColor: Colors.red),
      );
      return;
    }

    setState(() => _loading = true);

    try {
      final user = FirebaseAuth.instance.currentUser!;
      final userDoc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final userData = userDoc.data()!;

      final services = _selectedServices.entries.where((e) => e.value).map((e) => e.key).toList();
      final servicePrices = Map.fromEntries(
        services.map((s) => MapEntry(s, int.parse(_priceControllers[s]!.text)))
      );
      final avgPrice = servicePrices.values.reduce((a, b) => a + b) / servicePrices.length;

      await FirebaseFirestore.instance.collection('tractors').add({
        'name': _nameController.text,
        'type': services.join(', '),
        'pricePerHour': avgPrice,
        'services': services,
        'servicePrices': servicePrices,
        'imageUrl': _imageController.text.isEmpty
            ? 'https://images.unsplash.com/photo-1625246333195-78d9c38ad449?w=400'
            : _imageController.text,
        'ownerId': user.uid,
        'ownerName': userData['name'] ?? '',
        'ownerPhone': _phoneController.text.isEmpty ? (userData['phone'] ?? '') : '+91 ${_phoneController.text}',
        'location': GeoPoint(_selectedLocation!.latitude, _selectedLocation!.longitude),
        'isAvailable': true,
        'rating': 0.0,
        'totalBookings': 0,
        'createdAt': FieldValue.serverTimestamp(),
        'updatedAt': FieldValue.serverTimestamp(),
      });

      if (mounted) {
        Navigator.pop(context);
        final lang = Provider.of<LanguageService>(context, listen: false).locale.languageCode;
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(tr('tractor_added', lang)), backgroundColor: Colors.green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Error: $e'), backgroundColor: Colors.red),
        );
      }
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;

    return Scaffold(
      backgroundColor: Colors.grey[50],
      appBar: AppBar(
        title: Text(tr('add_tractor', lang)),
        elevation: 0,
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildSection(
              title: 'Basic Information',
              children: [
                TextFormField(
                  controller: _nameController,
                  decoration: InputDecoration(
                    labelText: tr('tractor_name', lang),
                    hintText: 'e.g., John Deere 5050D',
                    prefixIcon: const Icon(Icons.agriculture),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  validator: (v) => v?.isEmpty ?? true ? tr('required', lang) : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneController,
                  decoration: InputDecoration(
                    labelText: tr('phone', lang),
                    hintText: '98765 43210',
                    prefixText: '+91 ',
                    prefixIcon: const Icon(Icons.phone),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  keyboardType: TextInputType.phone,
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildSection(
              title: tr('select_services', lang),
              children: [
                Container(
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(
                    children: _selectedServices.keys.map((service) {
                      final isSelected = _selectedServices[service]!;
                      return Column(
                        children: [
                          CheckboxListTile(
                            title: Text(tr(service, lang), style: const TextStyle(fontWeight: FontWeight.w500)),
                            subtitle: Text('₹${_priceControllers[service]!.text}/hr', style: TextStyle(color: Colors.green[700])),
                            value: isSelected,
                            activeColor: Colors.green[700],
                            onChanged: (val) => setState(() => _selectedServices[service] = val!),
                          ),
                          if (isSelected)
                            Padding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                              child: TextFormField(
                                controller: _priceControllers[service],
                                keyboardType: TextInputType.number,
                                decoration: InputDecoration(
                                  labelText: 'Adjust Price',
                                  prefixText: '₹',
                                  suffixText: '/hr',
                                  filled: true,
                                  fillColor: Colors.grey[50],
                                  border: OutlineInputBorder(borderRadius: BorderRadius.circular(8)),
                                  contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                                ),
                              ),
                            ),
                          if (service != _selectedServices.keys.last) const Divider(height: 1),
                        ],
                      );
                    }).toList(),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildSection(
              title: '${tr('location', lang)} *',
              children: [
                Row(
                  children: [
                    Expanded(
                      child: ChoiceChip(
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.my_location, size: 16),
                            SizedBox(width: 4),
                            Text('Current'),
                          ],
                        ),
                        selected: _useCurrentLocation,
                        selectedColor: Colors.green[100],
                        onSelected: (val) {
                          setState(() => _useCurrentLocation = val);
                          if (val) _getCurrentLocation();
                        },
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: ChoiceChip(
                        label: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: const [
                            Icon(Icons.map, size: 16),
                            SizedBox(width: 4),
                            Text('Pick on Map'),
                          ],
                        ),
                        selected: !_useCurrentLocation,
                        selectedColor: Colors.green[100],
                        onSelected: (val) => setState(() => _useCurrentLocation = !val),
                      ),
                    ),
                  ],
                ),
                if (!_useCurrentLocation) const SizedBox(height: 12),
                if (!_useCurrentLocation) TextField(
                  controller: _searchController,
                  decoration: InputDecoration(
                    hintText: 'Search location...',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: IconButton(
                      icon: const Icon(Icons.clear),
                      onPressed: () {
                        _searchController.clear();
                        setState(() => _searchResults = []);
                      },
                    ),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                  onChanged: _searchLocation,
                ),
                if (_searchResults.isNotEmpty) Container(
                  margin: const EdgeInsets.only(top: 8),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey[300]!),
                  ),
                  child: ListView.builder(
                    shrinkWrap: true,
                    physics: const NeverScrollableScrollPhysics(),
                    itemCount: _searchResults.length > 5 ? 5 : _searchResults.length,
                    itemBuilder: (context, index) {
                      final location = _searchResults[index];
                      return ListTile(
                        leading: const Icon(Icons.location_on, color: Colors.green),
                        title: Text('${location.latitude.toStringAsFixed(4)}, ${location.longitude.toStringAsFixed(4)}'),
                        onTap: () => _selectLocation(location),
                      );
                    },
                  ),
                ),
                const SizedBox(height: 12),
                Container(
                  height: 200,
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: Colors.grey[300]!),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(12),
                    child: GoogleMap(
                      initialCameraPosition: CameraPosition(
                        target: _selectedLocation ?? const LatLng(28.6139, 77.2090),
                        zoom: 14,
                      ),
                      onMapCreated: (controller) => _mapController.complete(controller),
                      onTap: _useCurrentLocation ? null : (pos) => setState(() => _selectedLocation = pos),
                      markers: _selectedLocation != null
                          ? {Marker(markerId: const MarkerId('selected'), position: _selectedLocation!)}
                          : {},
                      myLocationEnabled: true,
                      myLocationButtonEnabled: false,
                      zoomControlsEnabled: false,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 20),
            _buildSection(
              title: '${tr('image_url', lang)} (Optional)',
              children: [
                TextFormField(
                  controller: _imageController,
                  decoration: InputDecoration(
                    hintText: 'Leave empty for default image',
                    prefixIcon: const Icon(Icons.image),
                    filled: true,
                    fillColor: Colors.white,
                    border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 24),
            ElevatedButton(
              onPressed: _loading ? null : _addTractor,
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green[700],
                foregroundColor: Colors.white,
                padding: const EdgeInsets.symmetric(vertical: 16),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                elevation: 2,
              ),
              child: _loading
                  ? const SizedBox(height: 20, width: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : Text(tr('add_tractor', lang), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold)),
            ),
            const SizedBox(height: 16),
          ],
        ),
      ),
    );
  }

  Widget _buildSection({required String title, required List<Widget> children}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Padding(
          padding: const EdgeInsets.only(left: 4, bottom: 8),
          child: Text(
            title,
            style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.bold,
              color: Colors.grey[800],
            ),
          ),
        ),
        ...children,
      ],
    );
  }
}
