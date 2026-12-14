/// Items sorted nearest-first. [outsideRadius] is true when nothing was within
/// the radius and the list falls back to the closest items further away.
class NearbyResult<T> {
  final List<T> items;
  final bool outsideRadius;

  const NearbyResult(this.items, {required this.outsideRadius});
}

NearbyResult<T> nearestWithFallback<T>(
  Iterable<T> items,
  double Function(T item) distanceMeters, {
  required double radiusMeters,
  int limit = 20,
  int fallbackLimit = 10,
}) {
  final sorted = items.toList()..sort((a, b) => distanceMeters(a).compareTo(distanceMeters(b)));
  final within = sorted.where((item) => distanceMeters(item) <= radiusMeters).take(limit).toList();
  if (within.isNotEmpty || sorted.isEmpty) return NearbyResult(within, outsideRadius: false);
  return NearbyResult(sorted.take(fallbackLimit).toList(), outsideRadius: true);
}
