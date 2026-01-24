import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:hello_farmer/models/tractor.dart';
import 'package:hello_farmer/models/user.dart';
import 'package:hello_farmer/services/database.dart';
import 'package:hello_farmer/screens/tractor_detail_screen.dart';
import 'package:provider/provider.dart';
import 'package:geolocator/geolocator.dart';

class TractorListScreen extends StatelessWidget {
  final String serviceName;
  final double fieldArea;
  final double estimatedHours;
  final LatLng fieldLocation;

  const TractorListScreen({
    super.key,
    required this.serviceName,
    required this.fieldArea,
    required this.estimatedHours,
    required this.fieldLocation,
  });

  @override
  Widget build(BuildContext context) {
    final user = Provider.of<CustomUser?>(context);
    final db = DatabaseService();

    return Scaffold(
      appBar: AppBar(
        title: const Text('Available Tractors'),
        backgroundColor: Colors.green[700],
        foregroundColor: Colors.white,
      ),
      body: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            color: Colors.green[50],
            child: Column(
              children: [
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          serviceName,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${fieldArea.toStringAsFixed(2)} acres',
                          style: TextStyle(color: Colors.grey[700]),
                        ),
                      ],
                    ),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
                      decoration: BoxDecoration(
                        color: Colors.green[700],
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        '~${estimatedHours.toStringAsFixed(1)} hours',
                        style: const TextStyle(
                          color: Colors.white,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
          Expanded(
            child: StreamBuilder<List<Tractor>>(
              stream: db.tractors,
              builder: (context, snapshot) {
                if (snapshot.connectionState == ConnectionState.waiting) {
                  return const Center(child: CircularProgressIndicator());
                }
                if (!snapshot.hasData || snapshot.data!.isEmpty) {
                  return const Center(child: Text('No tractors available'));
                }

                final tractors = snapshot.data!;
                
                // Sort by distance from field location
                tractors.sort((a, b) {
                  final distA = Geolocator.distanceBetween(
                    fieldLocation.latitude,
                    fieldLocation.longitude,
                    a.location.latitude,
                    a.location.longitude,
                  );
                  final distB = Geolocator.distanceBetween(
                    fieldLocation.latitude,
                    fieldLocation.longitude,
                    b.location.latitude,
                    b.location.longitude,
                  );
                  return distA.compareTo(distB);
                });
                return ListView.builder(
                  padding: const EdgeInsets.all(16),
                  itemCount: tractors.length,
                  itemBuilder: (context, index) {
                    final tractor = tractors[index];
                    final estimatedCost = estimatedHours * tractor.pricePerHour;
                    final distance = Geolocator.distanceBetween(
                      fieldLocation.latitude,
                      fieldLocation.longitude,
                      tractor.location.latitude,
                      tractor.location.longitude,
                    ) / 1000; // Convert to km

                    return GestureDetector(
                      onTap: () => Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => TractorDetailScreen(
                            tractor: tractor,
                            user: user!,
                            estimatedHours: estimatedHours,
                            serviceName: serviceName,
                            fieldArea: fieldArea,
                          ),
                        ),
                      ),
                      child: Container(
                        margin: const EdgeInsets.only(bottom: 16),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16),
                          border: Border.all(color: Colors.grey[200]!),
                          boxShadow: [
                            BoxShadow(
                              color: Colors.black.withOpacity(0.05),
                              blurRadius: 10,
                              offset: const Offset(0, 4),
                            ),
                          ],
                        ),
                        child: Column(
                          children: [
                            Padding(
                              padding: const EdgeInsets.all(12),
                              child: Row(
                                children: [
                                  ClipRRect(
                                    borderRadius: BorderRadius.circular(12),
                                    child: Image.network(
                                      tractor.imageUrl,
                                      width: 100,
                                      height: 100,
                                      fit: BoxFit.cover,
                                      errorBuilder: (context, error, stackTrace) => Container(
                                        width: 100,
                                        height: 100,
                                        color: Colors.grey[300],
                                        child: Icon(Icons.agriculture, color: Colors.grey[600], size: 40),
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 12),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          tractor.name,
                                          style: const TextStyle(
                                            fontSize: 16,
                                            fontWeight: FontWeight.bold,
                                          ),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 4),
                                        Row(
                                          children: [
                                            Icon(Icons.star, size: 14, color: Colors.amber[700]),
                                            const SizedBox(width: 4),
                                            Flexible(
                                              child: Text(
                                                '${tractor.rating.toStringAsFixed(1)} (${tractor.totalBookings})',
                                                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                              ),
                                            ),
                                          ],
                                        ),
                                        const SizedBox(height: 4),
                                        Text(
                                          tractor.type,
                                          style: TextStyle(color: Colors.grey[600], fontSize: 14),
                                          maxLines: 1,
                                          overflow: TextOverflow.ellipsis,
                                        ),
                                        const SizedBox(height: 8),
                                        Row(
                                          children: [
                                            Icon(Icons.location_on, size: 14, color: Colors.blue[700]),
                                            const SizedBox(width: 4),
                                            Text(
                                              '${distance.toStringAsFixed(1)} km away',
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.blue[700],
                                                fontWeight: FontWeight.w600,
                                              ),
                                            ),
                                          ],
                                        ),
                                        Text(
                                          '₹${tractor.pricePerHour.toStringAsFixed(0)}/hr',
                                          style: TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: Colors.grey[700],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                  const SizedBox(width: 8),
                                  Icon(Icons.arrow_forward_ios, size: 16, color: Colors.grey[400]),
                                ],
                              ),
                            ),
                            Container(
                              padding: const EdgeInsets.all(12),
                              decoration: BoxDecoration(
                                color: Colors.green[50],
                                borderRadius: const BorderRadius.only(
                                  bottomLeft: Radius.circular(16),
                                  bottomRight: Radius.circular(16),
                                ),
                              ),
                              child: Row(
                                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                                children: [
                                  Text(
                                    'Estimated for ${estimatedHours.toStringAsFixed(1)}h',
                                    style: TextStyle(color: Colors.grey[700], fontSize: 12),
                                  ),
                                  Text(
                                    '₹${estimatedCost.toStringAsFixed(0)}',
                                    style: TextStyle(
                                      fontSize: 18,
                                      fontWeight: FontWeight.bold,
                                      color: Colors.green[700],
                                    ),
                                  ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                    );
                  },
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
