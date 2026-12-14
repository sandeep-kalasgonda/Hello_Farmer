import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:hello_farmer/services/place_search_service.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';

void main() {
  test('parses OpenStreetMap results into named places', () async {
    final client = MockClient((request) async {
      expect(request.url.host, 'nominatim.openstreetmap.org');
      expect(request.url.queryParameters['countrycodes'], 'in');
      expect(request.headers['User-Agent'], contains('HelloFarmer'));
      return http.Response(
        jsonEncode([
          {
            'name': 'Hubballi',
            'display_name': 'Hubballi, Hubballi Urban Taluku, Dharwad, Karnataka, 580020, India',
            'lat': '15.3518378',
            'lon': '75.1379848',
          },
        ]),
        200,
      );
    });

    final results = await PlaceSearchService(client: client).search('Hubli');

    expect(results, hasLength(1));
    expect(results.single.name, 'Hubballi');
    expect(results.single.detail, 'Hubballi Urban Taluku, Dharwad, Karnataka');
    expect(results.single.position.latitude, closeTo(15.3518, 0.0001));
    expect(results.single.position.longitude, closeTo(75.1380, 0.0001));
  });
}
