import 'dart:convert';

import 'package:geocoding/geocoding.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;

class PlaceResult {
  final String name;
  final String detail;
  final LatLng position;

  const PlaceResult({required this.name, required this.detail, required this.position});
}

/// Village/town search. Uses OpenStreetMap's Nominatim because Android's
/// built-in geocoder is missing or unreliable on many phones (e.g. Realme/ColorOS).
class PlaceSearchService {
  static final _endpoint = Uri.https('nominatim.openstreetmap.org', '/search');

  final http.Client _client;

  PlaceSearchService({http.Client? client}) : _client = client ?? http.Client();

  Future<List<PlaceResult>> search(String query, {String language = 'en'}) async {
    try {
      final results = await _searchOsm(query, language);
      if (results.isNotEmpty) return results;
    } catch (_) {
      // Fall through to the phone's geocoder.
    }
    return _searchDevice(query);
  }

  Future<List<PlaceResult>> _searchOsm(String query, String language) async {
    final response = await _client.get(
      _endpoint.replace(queryParameters: {
        'q': query,
        'format': 'jsonv2',
        'limit': '6',
        'countrycodes': 'in',
        'accept-language': '$language,en',
      }),
      // Nominatim's usage policy requires an identifying User-Agent.
      headers: {'User-Agent': 'HelloFarmer/1.0 (Android; tractor booking app)'},
    ).timeout(const Duration(seconds: 10));
    if (response.statusCode != 200) return [];

    final items = jsonDecode(response.body) as List<dynamic>;
    return [
      for (final item in items.cast<Map<String, dynamic>>()) _fromOsm(item),
    ];
  }

  static PlaceResult _fromOsm(Map<String, dynamic> item) {
    final displayName = item['display_name'] as String? ?? '';
    final parts = displayName.split(', ');
    final name = (item['name'] as String?)?.trim();
    return PlaceResult(
      name: name == null || name.isEmpty ? parts.first : name,
      detail: parts.skip(1).take(3).join(', '),
      position: LatLng(double.parse(item['lat'] as String), double.parse(item['lon'] as String)),
    );
  }

  Future<List<PlaceResult>> _searchDevice(String query) async {
    try {
      final locations = await locationFromAddress(query);
      return [
        for (final l in locations.take(3))
          PlaceResult(
            name: query,
            detail: '${l.latitude.toStringAsFixed(4)}, ${l.longitude.toStringAsFixed(4)}',
            position: LatLng(l.latitude, l.longitude),
          ),
      ];
    } catch (_) {
      return [];
    }
  }
}
