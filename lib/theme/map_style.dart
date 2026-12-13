/// Calm Google Maps style: hides businesses and transit so tractor markers
/// are the only points of interest competing for attention.
const String cleanMapStyle = '''
[
  {"featureType": "poi", "stylers": [{"visibility": "off"}]},
  {"featureType": "poi.park", "stylers": [{"visibility": "simplified"}]},
  {"featureType": "poi.park", "elementType": "labels", "stylers": [{"visibility": "off"}]},
  {"featureType": "transit", "stylers": [{"visibility": "off"}]},
  {"featureType": "road", "elementType": "labels.icon", "stylers": [{"visibility": "off"}]},
  {"featureType": "landscape", "elementType": "geometry", "stylers": [{"color": "#f2f4ef"}]},
  {"featureType": "poi.park", "elementType": "geometry", "stylers": [{"color": "#dcebd5"}]},
  {"featureType": "road", "elementType": "geometry", "stylers": [{"color": "#ffffff"}]},
  {"featureType": "road.highway", "elementType": "geometry", "stylers": [{"color": "#e9ecef"}]},
  {"featureType": "road", "elementType": "labels.text.fill", "stylers": [{"color": "#7a857c"}]},
  {"featureType": "water", "elementType": "geometry", "stylers": [{"color": "#cfe3ef"}]},
  {"featureType": "administrative", "elementType": "labels.text.fill", "stylers": [{"color": "#5e6b61"}]}
]
''';
