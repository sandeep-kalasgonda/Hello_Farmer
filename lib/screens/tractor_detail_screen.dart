import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:hello_farmer/models/booking.dart';
import 'package:hello_farmer/models/user.dart';
import 'package:hello_farmer/models/tractor.dart';
import 'package:hello_farmer/services/database.dart';
import 'package:hello_farmer/services/notification_service.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';

class TractorDetailScreen extends StatefulWidget {
  final Tractor tractor;
  final CustomUser user;
  final double? estimatedHours;
  final String? serviceName;
  final double? fieldArea;

  const TractorDetailScreen({
    super.key,
    required this.tractor,
    required this.user,
    this.estimatedHours,
    this.serviceName,
    this.fieldArea,
  });

  @override
  State<TractorDetailScreen> createState() => _TractorDetailScreenState();
}

class _TractorDetailScreenState extends State<TractorDetailScreen> {
  late GoogleMapController _mapController;
  late Set<Marker> _markers;

  @override
  void initState() {
    super.initState();
    _markers = {
      Marker(
        markerId: MarkerId(widget.tractor.id),
        position: LatLng(widget.tractor.location.latitude, widget.tractor.location.longitude),
        infoWindow: InfoWindow(title: widget.tractor.name),
      )
    };
  }

  void _onMapCreated(GoogleMapController controller) {
    _mapController = controller;
  }

  Future<void> _onBookNowTapped() async {
    if (!widget.tractor.isAvailable) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('This tractor is currently unavailable')),
      );
      return;
    }

    // Fetch existing bookings
    final bookingsSnapshot = await FirebaseFirestore.instance
        .collection('bookings')
        .where('tractorId', isEqualTo: widget.tractor.id)
        .where('status', whereIn: ['pending', 'confirmed'])
        .get();

    final bookings = bookingsSnapshot.docs
        .map((doc) => Booking.fromFirestore(doc))
        .toList();

    if (!mounted) return;

    // Show date picker first
    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );

    if (pickedDate == null || !mounted) return;

    // Calculate available time slots for selected date
    _showTimeSlotDialog(pickedDate, bookings);
  }

  void _showTimeSlotDialog(DateTime selectedDate, List<Booking> bookings) {
    // Filter bookings for selected date
    final dayBookings = bookings.where((b) =>
        b.startTime.year == selectedDate.year &&
        b.startTime.month == selectedDate.month &&
        b.startTime.day == selectedDate.day).toList();

    // Generate time slots (6 AM to 8 PM = 14 hours)
    final slots = <Map<String, dynamic>>[];
    for (int hour = 6; hour < 20; hour++) {
      final slotStart = DateTime(selectedDate.year, selectedDate.month, selectedDate.day, hour);
      final slotEnd = slotStart.add(const Duration(hours: 1));

      final isBooked = dayBookings.any((b) =>
          (slotStart.isBefore(b.endTime) && slotEnd.isAfter(b.startTime)));

      slots.add({
        'time': '${hour.toString().padLeft(2, '0')}:00',
        'hour': hour,
        'start': slotStart,
        'isBooked': isBooked,
      });
    }

    final bookedCount = slots.where((s) => s['isBooked']).length;
    final availableCount = slots.length - bookedCount;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(20)),
      ),
      builder: (context) => DraggableScrollableSheet(
        initialChildSize: 0.8,
        minChildSize: 0.5,
        maxChildSize: 0.95,
        expand: false,
        builder: (context, scrollController) => _BookingSheet(
          selectedDate: selectedDate,
          slots: slots,
          availableCount: availableCount,
          bookedCount: bookedCount,
          tractor: widget.tractor,
          user: widget.user,
          scrollController: scrollController,
          estimatedHours: widget.estimatedHours,
          serviceName: widget.serviceName,
          fieldArea: widget.fieldArea,
        ),
      ),
    );
  }

  Future<void> _confirmBooking(DateTime startTime) async {
    final endTime = startTime.add(const Duration(hours: 1));
    final totalPrice = widget.tractor.pricePerHour;

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Confirm Booking'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Date: ${DateFormat('MMM dd, yyyy').format(startTime)}'),
            Text('Time: ${DateFormat('hh:mm a').format(startTime)} - ${DateFormat('hh:mm a').format(endTime)}'),
            const SizedBox(height: 8),
            Text(
              'Total: ₹${totalPrice.toStringAsFixed(0)}',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold, color: Colors.green[700]),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;

    final newBooking = Booking(
      id: '',
      tractorId: widget.tractor.id,
      tractorName: widget.tractor.name,
      userId: widget.user.uid,
      ownerId: widget.tractor.ownerId,
      startTime: startTime,
      endTime: endTime,
      totalPrice: totalPrice,
      status: 'pending',
    );

    try {
      await DatabaseService(uid: widget.user.uid).createBooking(newBooking);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Booking requested successfully!')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            expandedHeight: 200,
            pinned: true,
            backgroundColor: Colors.green[700],
            flexibleSpace: FlexibleSpaceBar(
              background: Container(
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [Colors.green[700]!, Colors.green[500]!],
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                  ),
                ),
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Hero(
                      tag: widget.tractor.imageUrl,
                      child: ClipRRect(
                        borderRadius: BorderRadius.circular(12),
                        child: Image.network(
                          widget.tractor.imageUrl,
                          width: 120,
                          height: 120,
                          fit: BoxFit.cover,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              title: Text(widget.tractor.name),
            ),
          ),
          SliverToBoxAdapter(
            child: Container(
              color: Colors.white,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.all(20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          mainAxisAlignment: MainAxisAlignment.spaceBetween,
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    widget.tractor.name,
                                    style: const TextStyle(
                                      fontSize: 24,
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                  const SizedBox(height: 8),
                                  Row(
                                    children: [
                                      Icon(Icons.star, size: 18, color: Colors.amber[700]),
                                      const SizedBox(width: 4),
                                      Text(
                                        '${widget.tractor.rating.toStringAsFixed(1)}',
                                        style: const TextStyle(
                                          fontSize: 16,
                                          fontWeight: FontWeight.bold,
                                        ),
                                      ),
                                      Text(
                                        ' (${widget.tractor.totalBookings} trips)',
                                        style: TextStyle(color: Colors.grey[600]),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 8),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                                    decoration: BoxDecoration(
                                      color: Colors.orange[50],
                                      borderRadius: BorderRadius.circular(20),
                                    ),
                                    child: Text(
                                      widget.tractor.type,
                                      style: TextStyle(
                                        color: Colors.orange[700],
                                        fontWeight: FontWeight.w600,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Column(
                              crossAxisAlignment: CrossAxisAlignment.end,
                              children: [
                                Text(
                                  '₹${widget.tractor.pricePerHour.toStringAsFixed(0)}',
                                  style: TextStyle(
                                    fontSize: 28,
                                    fontWeight: FontWeight.bold,
                                    color: Colors.green[700],
                                  ),
                                ),
                                Text(
                                  'per hour',
                                  style: TextStyle(color: Colors.grey[600]),
                                ),
                              ],
                            ),
                          ],
                        ),
                        const SizedBox(height: 20),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.blue[50],
                            borderRadius: BorderRadius.circular(12),
                          ),
                          child: Row(
                            children: [
                              CircleAvatar(
                                backgroundColor: Colors.blue[700],
                                child: const Icon(Icons.person, color: Colors.white),
                              ),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    const Text(
                                      'Owner',
                                      style: TextStyle(fontSize: 12, color: Colors.grey),
                                    ),
                                    Text(
                                      widget.tractor.ownerName,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.bold,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (widget.tractor.ownerPhone.isNotEmpty)
                                IconButton(
                                  icon: Icon(Icons.phone, color: Colors.green[700]),
                                  onPressed: () {
                                    // TODO: Implement call functionality
                                  },
                                ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 20),
                        const Text(
                          'Description',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          widget.tractor.description,
                          style: TextStyle(fontSize: 15, color: Colors.grey[700], height: 1.5),
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'Location',
                          style: TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(12),
                          child: SizedBox(
                            height: 180,
                            child: GoogleMap(
                              onMapCreated: _onMapCreated,
                              initialCameraPosition: CameraPosition(
                                target: LatLng(widget.tractor.location.latitude, widget.tractor.location.longitude),
                                zoom: 15.0,
                              ),
                              markers: _markers,
                              mapType: MapType.normal,
                              zoomControlsEnabled: false,
                            ),
                          ),
                        ),
                        const SizedBox(height: 100),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomSheet: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: Colors.white,
          boxShadow: [
            BoxShadow(
              color: Colors.black.withOpacity(0.1),
              blurRadius: 10,
              offset: const Offset(0, -5),
            ),
          ],
        ),
        child: SafeArea(
          child: SizedBox(
            width: double.infinity,
            height: 56,
            child: ElevatedButton(
              style: ElevatedButton.styleFrom(
                backgroundColor: Colors.green[700],
                foregroundColor: Colors.white,
                elevation: 0,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
              onPressed: _onBookNowTapped,
              child: const Text(
                'Book Now',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _BookingSheet extends StatefulWidget {
  final DateTime selectedDate;
  final List<Map<String, dynamic>> slots;
  final int availableCount;
  final int bookedCount;
  final Tractor tractor;
  final CustomUser user;
  final ScrollController scrollController;
  final double? estimatedHours;
  final String? serviceName;
  final double? fieldArea;

  const _BookingSheet({
    required this.selectedDate,
    required this.slots,
    required this.availableCount,
    required this.bookedCount,
    required this.tractor,
    required this.user,
    required this.scrollController,
    this.estimatedHours,
    this.serviceName,
    this.fieldArea,
  });

  @override
  State<_BookingSheet> createState() => _BookingSheetState();
}

class _BookingSheetState extends State<_BookingSheet> {
  int? _startHour;
  int? _endHour;

  @override
  void initState() {
    super.initState();
    // Auto-select hours based on estimated time
    if (widget.estimatedHours != null) {
      final roundedHours = widget.estimatedHours!.ceil();
      _startHour = 8; // Default start at 8 AM
      _endHour = (_startHour! + roundedHours).clamp(6, 20);
      
      // Validate selection
      WidgetsBinding.instance.addPostFrameCallback((_) {
        for (int h = _startHour!; h < _endHour!; h++) {
          if (!_isSlotAvailable(h)) {
            setState(() {
              _startHour = null;
              _endHour = null;
            });
            break;
          }
        }
      });
    }
  }

  int get _selectedHours => _startHour != null && _endHour != null ? _endHour! - _startHour! : 0;
  double get _totalCost => _selectedHours * widget.tractor.pricePerHour;

  bool _isSlotAvailable(int hour) {
    final slot = widget.slots.firstWhere((s) => s['hour'] == hour);
    return !slot['isBooked'];
  }

  void _selectHour(int hour) {
    if (!_isSlotAvailable(hour)) return;

    setState(() {
      if (_startHour == null) {
        _startHour = hour;
        _endHour = hour + 1;
      } else if (hour < _startHour!) {
        _startHour = hour;
      } else if (hour >= _endHour!) {
        _endHour = hour + 1;
      } else {
        _startHour = hour;
        _endHour = hour + 1;
      }

      for (int h = _startHour!; h < _endHour!; h++) {
        if (!_isSlotAvailable(h)) {
          _startHour = null;
          _endHour = null;
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text('Some hours in range are already booked')),
          );
          break;
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    return Column(
      children: [
        const SizedBox(height: 12),
        Container(
          width: 40,
          height: 4,
          decoration: BoxDecoration(
            color: Colors.grey[300],
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                DateFormat('EEEE, MMM dd').format(widget.selectedDate),
                style: const TextStyle(fontSize: 20, fontWeight: FontWeight.bold),
              ),
              const SizedBox(height: 8),
              if (widget.serviceName != null) ...[
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.agriculture, color: Colors.blue[700]),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              widget.serviceName!,
                              style: const TextStyle(fontWeight: FontWeight.bold),
                            ),
                            if (widget.fieldArea != null)
                              Text(
                                '${widget.fieldArea!.toStringAsFixed(2)} acres • ~${widget.estimatedHours!.toStringAsFixed(1)} hours needed',
                                style: TextStyle(fontSize: 12, color: Colors.grey[600]),
                              ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
              ],
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.green[50],
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${widget.availableCount}h available',
                      style: TextStyle(color: Colors.green[700], fontWeight: FontWeight.bold),
                    ),
                  ),
                  const SizedBox(width: 8),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: Colors.red[50],
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${widget.bookedCount}h booked',
                      style: TextStyle(color: Colors.red[700], fontWeight: FontWeight.bold),
                    ),
                  ),
                ],
              ),
              if (_selectedHours > 0) ...[
                const SizedBox(height: 12),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: Colors.blue[50],
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '$_selectedHours hours selected',
                            style: const TextStyle(fontWeight: FontWeight.bold),
                          ),
                          Text(
                            '${_startHour!}:00 - ${_endHour!}:00',
                            style: TextStyle(color: Colors.grey[600], fontSize: 12),
                          ),
                        ],
                      ),
                      Text(
                        '₹${_totalCost.toStringAsFixed(0)}',
                        style: TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Colors.green[700],
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: ListView.builder(
            controller: widget.scrollController,
            padding: const EdgeInsets.symmetric(horizontal: 20),
            itemCount: widget.slots.length,
            itemBuilder: (context, index) {
              final slot = widget.slots[index];
              final hour = slot['hour'] as int;
              final isBooked = slot['isBooked'] as bool;
              final isSelected = _startHour != null && _endHour != null && hour >= _startHour! && hour < _endHour!;

              return GestureDetector(
                onTap: () => _selectHour(hour),
                child: Container(
                  margin: const EdgeInsets.only(bottom: 12),
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: isSelected
                        ? Colors.green[100]
                        : isBooked
                            ? Colors.grey[100]
                            : Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected
                          ? Colors.green[700]!
                          : isBooked
                              ? Colors.grey[300]!
                              : Colors.grey[200]!,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        isBooked ? Icons.cancel : isSelected ? Icons.check_circle : Icons.circle_outlined,
                        color: isBooked ? Colors.grey : isSelected ? Colors.green[700] : Colors.grey[400],
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${slot['time']} - ${hour + 1}:00',
                              style: TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.bold,
                                color: isBooked ? Colors.grey : Colors.black,
                              ),
                            ),
                            Text(
                              isBooked ? 'Already booked' : isSelected ? 'Selected' : 'Tap to select',
                              style: TextStyle(
                                fontSize: 12,
                                color: isBooked ? Colors.grey : isSelected ? Colors.green[700] : Colors.grey[600],
                              ),
                            ),
                          ],
                        ),
                      ),
                      if (!isBooked)
                        Text(
                          '₹${widget.tractor.pricePerHour.toStringAsFixed(0)}',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: isSelected ? Colors.green[700] : Colors.grey[700],
                          ),
                        ),
                    ],
                  ),
                ),
              );
            },
          ),
        ),
        if (_selectedHours > 0)
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: Colors.white,
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.1),
                  blurRadius: 10,
                  offset: const Offset(0, -5),
                ),
              ],
            ),
            child: SafeArea(
              child: SizedBox(
                width: double.infinity,
                height: 56,
                child: ElevatedButton(
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.green[700],
                    foregroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _confirmBooking,
                  child: Text(
                    'Book $_selectedHours hours for ₹${_totalCost.toStringAsFixed(0)}',
                    style: const TextStyle(fontSize: 16, fontWeight: FontWeight.bold),
                  ),
                ),
              ),
            ),
          ),
      ],
    );
  }

  Future<void> _confirmBooking() async {
    if (_startHour == null || _endHour == null) return;

    final startTime = DateTime(
      widget.selectedDate.year,
      widget.selectedDate.month,
      widget.selectedDate.day,
      _startHour!,
    );
    final endTime = DateTime(
      widget.selectedDate.year,
      widget.selectedDate.month,
      widget.selectedDate.day,
      _endHour!,
    );

    final newBooking = Booking(
      id: '',
      tractorId: widget.tractor.id,
      tractorName: widget.tractor.name,
      userId: widget.user.uid,
      ownerId: widget.tractor.ownerId,
      startTime: startTime,
      endTime: endTime,
      totalPrice: _totalCost,
      status: 'pending',
    );

    try {
      await DatabaseService(uid: widget.user.uid).createBooking(newBooking);
      
      await NotificationService().createNotification(
        userId: widget.tractor.ownerId,
        title: 'New Booking Request',
        message: 'You have a new booking request for ${widget.tractor.name}',
        type: 'booking_request',
      );
      
      if (mounted) {
        Navigator.pop(context);
        Navigator.pop(context);
        Navigator.pop(context);
        Navigator.pop(context);
        Navigator.pop(context);
        
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Booking request sent! Check My Bookings.'),
            backgroundColor: Colors.green,
            duration: Duration(seconds: 3),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed: $e')),
        );
      }
    }
  }
}
