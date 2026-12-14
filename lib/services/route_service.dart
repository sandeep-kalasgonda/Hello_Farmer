import 'dart:convert';

import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:http/http.dart' as http;
import 'package:url_launcher/url_launcher.dart';

class RoadRoute {
  final List<LatLng> points;
  final double distanceMeters;

  const RoadRoute({required this.points, required this.distanceMeters});
}

/// Road routes from OSRM (OpenStreetMap routing; free, no API key).
class RouteService {
  static const _host = 'router.project-osrm.org';

  final http.Client _client;

  RouteService({http.Client? client}) : _client = client ?? http.Client();

  /// Driving route from [from] to [to], or null if no route could be found.
  Future<RoadRoute?> drivingRoute(LatLng from, LatLng to) async {
    try {
      final uri = Uri.https(
        _host,
        '/route/v1/driving/${from.longitude},${from.latitude};${to.longitude},${to.latitude}',
        {'overview': 'full', 'geometries': 'geojson'},
      );
      final response = await _client.get(uri).timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return null;
      return parse(jsonDecode(response.body) as Map<String, dynamic>);
    } catch (_) {
      return null;
    }
  }

  static RoadRoute? parse(Map<String, dynamic> body) {
    final routes = body['routes'] as List<dynamic>?;
    if (body['code'] != 'Ok' || routes == null || routes.isEmpty) return null;
    final route = routes.first as Map<String, dynamic>;
    final coordinates = (route['geometry'] as Map<String, dynamic>)['coordinates'] as List<dynamic>;
    return RoadRoute(
      // GeoJSON is [longitude, latitude].
      points: [
        for (final c in coordinates.cast<List<dynamic>>()) LatLng((c[1] as num).toDouble(), (c[0] as num).toDouble()),
      ],
      distanceMeters: (route['distance'] as num).toDouble(),
    );
  }

  /// Opens turn-by-turn driving directions to [destination] in Google Maps.
  static Future<bool> openNavigation(LatLng destination) {
    return launchUrl(
      Uri.https('www.google.com', '/maps/dir/', {
        'api': '1',
        'destination': '${destination.latitude},${destination.longitude}',
        'travelmode': 'driving',
      }),
      mode: LaunchMode.externalApplication,
    );
  }
}
