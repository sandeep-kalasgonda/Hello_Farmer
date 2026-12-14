import 'package:flutter_test/flutter_test.dart';
import 'package:hello_farmer/services/route_service.dart';

void main() {
  test('parses an OSRM route, flipping GeoJSON [lng, lat] to LatLng', () {
    final route = RouteService.parse({
      'code': 'Ok',
      'routes': [
        {
          'distance': 19904.3,
          'geometry': {
            'coordinates': [
              [75.137678, 15.351774],
              [75.0078, 15.4589],
            ],
          },
        },
      ],
    });

    expect(route, isNotNull);
    expect(route!.distanceMeters, 19904.3);
    expect(route.points.first.latitude, 15.351774);
    expect(route.points.first.longitude, 75.137678);
    expect(route.points, hasLength(2));
  });

  test('returns null when OSRM finds no route', () {
    expect(RouteService.parse({'code': 'NoRoute', 'routes': []}), isNull);
  });
}
