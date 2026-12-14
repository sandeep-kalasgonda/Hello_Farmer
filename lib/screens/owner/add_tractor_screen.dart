import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:geolocator/geolocator.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:hello_farmer/constants/app_constants.dart';
import 'package:hello_farmer/models/tractor.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/services/place_search_service.dart';
import 'package:hello_farmer/services/tractor_photo_service.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/theme/map_style.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/ui.dart';
import 'package:image_picker/image_picker.dart';
import 'package:provider/provider.dart';

/// Adds a new tractor, or edits [tractor] when one is passed in.
class AddTractorScreen extends StatefulWidget {
  final Tractor? tractor;

  const AddTractorScreen({super.key, this.tractor});

  @override
  State<AddTractorScreen> createState() => _AddTractorScreenState();
}

class _AddTractorScreenState extends State<AddTractorScreen> {
  static const _defaultPrices = {
    'plowing': 500,
    'cultivating': 400,
    'harvesting': 600,
    'leveling': 350,
    'seeding': 300,
    'spraying': 250,
  };

  final _formKey = GlobalKey<FormState>();
  final _nameController = TextEditingController();
  final _searchController = TextEditingController();
  final _phoneController = TextEditingController();
  final Completer<GoogleMapController> _mapController = Completer();
  final Map<String, TextEditingController> _priceControllers = {};
  final Set<String> _selectedServices = {};

  LatLng? _selectedLocation;
  bool _saving = false;
  bool _searching = false;
  List<PlaceResult> _placeResults = [];
  Uint8List? _newPhoto;

  bool get _isEditing => widget.tractor != null;
  String get _lang => Provider.of<LanguageService>(context, listen: false).locale.languageCode;

  @override
  void initState() {
    super.initState();
    final tractor = widget.tractor;
    _defaultPrices.forEach((service, price) {
      final existing = tractor?.servicePrices[service];
      _priceControllers[service] = TextEditingController(text: (existing ?? price).toStringAsFixed(0));
    });

    if (tractor != null) {
      _nameController.text = tractor.name;
      _phoneController.text = tractor.ownerPhone.replaceAll(RegExp(r'\D'), '').replaceFirst(RegExp(r'^91(?=\d{10}$)'), '');
      _selectedServices.addAll(tractor.services.where(_defaultPrices.containsKey));
      _selectedLocation = LatLng(tractor.location.latitude, tractor.location.longitude);
    } else {
      _prefillPhone();
      _useCurrentLocation();
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _searchController.dispose();
    _phoneController.dispose();
    for (final c in _priceControllers.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _prefillPhone() async {
    final uid = FirebaseAuth.instance.currentUser?.uid;
    if (uid == null) return;
    final doc = await FirebaseFirestore.instance.collection(AppConstants.usersCollection).doc(uid).get();
    final phone = (doc.data()?[AppConstants.userPhoneField] as String? ?? '').replaceFirst('+91', '').trim();
    if (mounted && _phoneController.text.isEmpty) _phoneController.text = phone;
  }

  Future<void> _moveTo(LatLng target) async {
    setState(() => _selectedLocation = target);
    final controller = await _mapController.future;
    controller.animateCamera(CameraUpdate.newCameraPosition(CameraPosition(target: target, zoom: 15)));
  }

  Future<void> _useCurrentLocation() async {
    try {
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) permission = await Geolocator.requestPermission();
      if (permission == LocationPermission.denied || permission == LocationPermission.deniedForever) {
        throw Exception('Location permission denied');
      }
      final position = await Geolocator.getCurrentPosition();
      if (mounted) await _moveTo(LatLng(position.latitude, position.longitude));
    } catch (_) {
      if (mounted) _showError(tr('location_unavailable', _lang));
    }
  }

  Future<void> _searchLocation() async {
    final query = _searchController.text.trim();
    if (query.isEmpty) return;
    FocusScope.of(context).unfocus();
    setState(() {
      _searching = true;
      _placeResults = [];
    });
    final results = await PlaceSearchService().search(query, language: _lang);
    if (!mounted) return;
    setState(() {
      _searching = false;
      _placeResults = results;
    });
    if (results.isEmpty) _showError(tr('location_not_found', _lang));
  }

  Future<void> _selectPlace(PlaceResult place) async {
    setState(() {
      _placeResults = [];
      _searchController.text = place.name;
    });
    await _moveTo(place.position);
  }

  Future<void> _pickPhoto() async {
    final lang = _lang;
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      builder: (sheetContext) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              ListTile(
                leading: const Icon(Icons.photo_camera_outlined, color: AppColors.primary),
                title: Text(tr('take_photo', lang)),
                onTap: () => Navigator.pop(sheetContext, ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(Icons.photo_library_outlined, color: AppColors.primary),
                title: Text(tr('choose_from_gallery', lang)),
                onTap: () => Navigator.pop(sheetContext, ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null) return;

    try {
      final file = await ImagePicker().pickImage(source: source, maxWidth: 1280, maxHeight: 1280, imageQuality: 70);
      if (file == null) return;
      final bytes = await file.readAsBytes();
      if (bytes.length > TractorPhotoService.maxBytes) {
        _showError(tr('photo_too_large', lang));
        return;
      }
      if (mounted) setState(() => _newPhoto = bytes);
    } catch (e) {
      _showError('${tr('error', lang)}: $e');
    }
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message), backgroundColor: AppColors.danger));
  }

  Future<void> _save() async {
    final lang = _lang;
    if (!_formKey.currentState!.validate()) return;
    if (_selectedServices.isEmpty) {
      _showError(tr('select_one_service', lang));
      return;
    }
    if (_selectedLocation == null) {
      _showError(tr('select_location', lang));
      return;
    }

    setState(() => _saving = true);
    final navigator = Navigator.of(context);
    final messenger = ScaffoldMessenger.of(context);

    try {
      final user = FirebaseAuth.instance.currentUser!;
      final userDoc = await FirebaseFirestore.instance.collection(AppConstants.usersCollection).doc(user.uid).get();
      final userData = userDoc.data() ?? const {};

      final services = _defaultPrices.keys.where(_selectedServices.contains).toList();
      final servicePrices = {for (final s in services) s: int.parse(_priceControllers[s]!.text)};
      final avgPrice = servicePrices.values.reduce((a, b) => a + b) / servicePrices.length;
      final phone = _phoneController.text.trim();
      final oldImage = widget.tractor?.imageUrl ?? '';
      final imageUrl = _newPhoto != null ? await TractorPhotoService().upload(_newPhoto!, user.uid) : oldImage;

      final fields = <String, dynamic>{
        'name': _nameController.text.trim(),
        'type': services.map((s) => s[0].toUpperCase() + s.substring(1)).join(', '),
        'pricePerHour': avgPrice,
        'services': services,
        'servicePrices': servicePrices,
        'imageUrl': imageUrl,
        'ownerName': userData[AppConstants.userNameField] ?? '',
        'ownerPhone': phone.isEmpty ? (userData[AppConstants.userPhoneField] ?? '') : '+91$phone',
        'location': GeoPoint(_selectedLocation!.latitude, _selectedLocation!.longitude),
        'updatedAt': FieldValue.serverTimestamp(),
      };

      final tractors = FirebaseFirestore.instance.collection('tractors');
      if (_isEditing) {
        await tractors.doc(widget.tractor!.id).update(fields);
        if (imageUrl != oldImage) await TractorPhotoService().delete(oldImage).catchError((_) {});
      } else {
        await tractors.add({
          ...fields,
          'ownerId': user.uid,
          'isAvailable': true,
          'totalBookings': 0,
          'createdAt': FieldValue.serverTimestamp(),
        });
      }

      navigator.pop();
      messenger.showSnackBar(SnackBar(content: Text(tr(_isEditing ? 'tractor_updated' : 'tractor_added', lang))));
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        _showError('${tr('error', lang)}: $e');
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;

    return Scaffold(
      appBar: AppBar(title: Text(tr(_isEditing ? 'edit_tractor' : 'add_tractor', lang))),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 12),
          child: ElevatedButton(
            onPressed: _saving ? null : _save,
            child: _saving
                ? const SizedBox(width: 22, height: 22, child: CircularProgressIndicator(strokeWidth: 2.5, color: Colors.white))
                : Text(tr(_isEditing ? 'save' : 'add_tractor', lang)),
          ),
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            _Section(
              title: tr('tractor_photo', lang),
              subtitle: tr('tractor_photo_hint', lang),
              child: InkWell(
                onTap: _pickPhoto,
                borderRadius: BorderRadius.circular(AppRadius.md),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(AppRadius.md),
                  child: AspectRatio(
                    aspectRatio: 16 / 9,
                    child: Stack(
                      fit: StackFit.expand,
                      children: [
                        if (_newPhoto != null)
                          Image.memory(_newPhoto!, fit: BoxFit.cover)
                        else if ((widget.tractor?.imageUrl ?? '').isNotEmpty)
                          TractorImage(imageUrl: widget.tractor!.imageUrl, iconSize: 56)
                        else
                          Container(
                            color: AppColors.primarySoft,
                            child: Column(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                const Icon(Icons.add_a_photo_outlined, size: 40, color: AppColors.primary),
                                const SizedBox(height: 8),
                                Text(
                                  tr('add_photo', lang),
                                  style: const TextStyle(color: AppColors.primary, fontWeight: FontWeight.w700),
                                ),
                              ],
                            ),
                          ),
                        if (_newPhoto != null || (widget.tractor?.imageUrl ?? '').isNotEmpty)
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: Pill(
                              label: tr('change_photo', lang),
                              icon: Icons.photo_camera_outlined,
                              color: Colors.white,
                              background: Colors.black.withValues(alpha: 0.55),
                            ),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            _Section(
              title: tr('tractor_details', lang),
              child: Column(
                children: [
                  TextFormField(
                    controller: _nameController,
                    textCapitalization: TextCapitalization.words,
                    decoration: InputDecoration(
                      labelText: tr('tractor_name', lang),
                      hintText: 'Mahindra 575 DI',
                      prefixIcon: const Icon(Icons.agriculture_rounded),
                    ),
                    validator: (v) => (v ?? '').trim().isEmpty ? tr('required', lang) : null,
                  ),
                  const SizedBox(height: 12),
                  TextFormField(
                    controller: _phoneController,
                    keyboardType: TextInputType.phone,
                    inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(10)],
                    decoration: InputDecoration(
                      labelText: tr('contact_number', lang),
                      prefixText: '+91 ',
                      prefixIcon: const Icon(Icons.phone_outlined),
                    ),
                    validator: (v) => (v ?? '').isEmpty || v!.length == 10 ? null : tr('enter_mobile', lang),
                  ),
                ],
              ),
            ),
            _Section(
              title: tr('services_and_prices', lang),
              subtitle: tr('services_and_prices_hint', lang),
              child: Column(
                children: [
                  for (final service in _defaultPrices.keys)
                    _ServicePriceRow(
                      label: tr(service, lang),
                      selected: _selectedServices.contains(service),
                      controller: _priceControllers[service]!,
                      perHour: tr('per_hour', lang),
                      requiredLabel: tr('required', lang),
                      onChanged: (selected) => setState(() {
                        selected ? _selectedServices.add(service) : _selectedServices.remove(service);
                      }),
                    ),
                ],
              ),
            ),
            _Section(
              title: tr('location', lang),
              subtitle: tr('tractor_location_hint', lang),
              child: Column(
                children: [
                  TextField(
                    controller: _searchController,
                    textInputAction: TextInputAction.search,
                    onSubmitted: (_) => _searchLocation(),
                    decoration: InputDecoration(
                      hintText: tr('search_village', lang),
                      prefixIcon: const Icon(Icons.search_rounded),
                      suffixIcon: _searching
                          ? const Padding(
                              padding: EdgeInsets.all(14),
                              child: SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2)),
                            )
                          : IconButton(icon: const Icon(Icons.arrow_forward_rounded), onPressed: _searchLocation),
                    ),
                  ),
                  if (_placeResults.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(top: 8),
                      decoration: BoxDecoration(
                        color: AppColors.surface,
                        borderRadius: BorderRadius.circular(AppRadius.md),
                        border: Border.all(color: AppColors.outline),
                      ),
                      child: Column(
                        children: [
                          for (final place in _placeResults)
                            ListTile(
                              dense: true,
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
                  ClipRRect(
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    child: SizedBox(
                      height: 220,
                      child: Stack(
                        children: [
                          GoogleMap(
                            initialCameraPosition: CameraPosition(
                              target: _selectedLocation ?? const LatLng(20.5937, 78.9629),
                              zoom: _selectedLocation == null ? 4.5 : 15,
                            ),
                            style: cleanMapStyle,
                            onMapCreated: (controller) {
                              if (!_mapController.isCompleted) _mapController.complete(controller);
                            },
                            onTap: (pos) => setState(() => _selectedLocation = pos),
                            markers: {
                              if (_selectedLocation != null)
                                Marker(
                                  markerId: const MarkerId('selected'),
                                  position: _selectedLocation!,
                                  draggable: true,
                                  onDragEnd: (pos) => setState(() => _selectedLocation = pos),
                                ),
                            },
                            gestureRecognizers: {Factory<OneSequenceGestureRecognizer>(() => EagerGestureRecognizer())},
                            myLocationEnabled: true,
                            myLocationButtonEnabled: false,
                            zoomControlsEnabled: false,
                            mapToolbarEnabled: false,
                          ),
                          Positioned(
                            right: 10,
                            bottom: 10,
                            child: FloatingActionButton.small(
                              heroTag: 'tractor_location',
                              backgroundColor: AppColors.surface,
                              foregroundColor: AppColors.primary,
                              onPressed: _useCurrentLocation,
                              child: const Icon(Icons.my_location_rounded),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Section extends StatelessWidget {
  final String title;
  final String? subtitle;
  final Widget child;

  const _Section({required this.title, this.subtitle, required this.child});

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(top: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(AppRadius.lg),
        border: Border.all(color: AppColors.outline),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          if (subtitle != null) ...[
            const SizedBox(height: 2),
            Text(subtitle!, style: const TextStyle(color: AppColors.inkMuted, fontSize: 13)),
          ],
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }
}

class _ServicePriceRow extends StatelessWidget {
  final String label;
  final bool selected;
  final TextEditingController controller;
  final String perHour;
  final String requiredLabel;
  final ValueChanged<bool> onChanged;

  const _ServicePriceRow({
    required this.label,
    required this.selected,
    required this.controller,
    required this.perHour,
    required this.requiredLabel,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.sm),
              onTap: () => onChanged(!selected),
              child: Row(
                children: [
                  Checkbox(value: selected, onChanged: (v) => onChanged(v ?? false)),
                  Flexible(
                    child: Text(
                      label,
                      style: TextStyle(
                        fontWeight: FontWeight.w600,
                        color: selected ? AppColors.ink : AppColors.inkMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),
          SizedBox(
            width: 128,
            child: TextFormField(
              controller: controller,
              enabled: selected,
              keyboardType: TextInputType.number,
              inputFormatters: [FilteringTextInputFormatter.digitsOnly, LengthLimitingTextInputFormatter(5)],
              textAlign: TextAlign.end,
              decoration: InputDecoration(
                isDense: true,
                prefixText: '₹ ',
                helperText: perHour,
                helperStyle: const TextStyle(fontSize: 11),
              ),
              validator: (v) => selected && (int.tryParse(v ?? '') ?? 0) <= 0 ? requiredLabel : null,
            ),
          ),
        ],
      ),
    );
  }
}
