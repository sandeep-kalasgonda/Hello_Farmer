import 'package:flutter/material.dart';
import 'package:google_maps_flutter/google_maps_flutter.dart';
import 'package:hello_farmer/models/booking.dart';
import 'package:hello_farmer/models/user.dart';
import 'package:hello_farmer/models/tractor.dart';
import 'package:hello_farmer/services/booking_service.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/services/notification_service.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/utils/booking_slots.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/ui.dart';
import 'package:provider/provider.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';

class TractorDetailScreen extends StatefulWidget {
  final Tractor tractor;
  final CustomUser user;
  final double? estimatedHours;
  final String? serviceName;
  final double? fieldArea;
  final LatLng? fieldLocation;

  const TractorDetailScreen({
    super.key,
    required this.tractor,
    required this.user,
    this.estimatedHours,
    this.serviceName,
    this.fieldArea,
    this.fieldLocation,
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

    if (!mounted) return;

    final DateTime? pickedDate = await showDatePicker(
      context: context,
      initialDate: DateTime.now(),
      firstDate: DateTime.now(),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );

    if (pickedDate == null || !mounted) return;

    final Set<DateTime> taken;
    try {
      taken = await BookingService().takenHours(widget.tractor.id, pickedDate);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not load availability: $e')),
        );
      }
      return;
    }
    if (!mounted) return;

    _showTimeSlotDialog(pickedDate, taken);
  }

  Future<void> _callOwner() async {
    final phone = widget.tractor.ownerPhone.replaceAll(RegExp(r'[^0-9+]'), '');
    final launched = await launchUrl(Uri(scheme: 'tel', path: phone));
    if (!launched && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(widget.tractor.ownerPhone)),
      );
    }
  }

  void _showTimeSlotDialog(DateTime selectedDate, Set<DateTime> taken) {
    final slots = buildTimeSlots(selectedDate, taken, now: DateTime.now());

    final bookedCount = slots.where((s) => s['isBooked'] || s['isPast']).length;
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
          fieldLocation: widget.fieldLocation,
        ),
      ),
    );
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
                          errorBuilder: (context, error, stackTrace) => Container(
                            width: 120,
                            height: 120,
                            color: Colors.white,
                            child: Icon(Icons.agriculture, size: 60, color: Colors.green[700]),
                          ),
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
                                  '₹${widget.tractor.priceFor(widget.serviceName).toStringAsFixed(0)}',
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
                                  onPressed: _callOwner,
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
  final LatLng? fieldLocation;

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
    this.fieldLocation,
  });

  @override
  State<_BookingSheet> createState() => _BookingSheetState();
}

class _BookingSheetState extends State<_BookingSheet> {
  int? _startHour;
  int? _endHour;
  bool _submitting = false;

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

  double get _pricePerHour => widget.tractor.priceFor(widget.serviceName);
  int get _selectedHours => _startHour != null && _endHour != null ? _endHour! - _startHour! : 0;
  double get _totalCost => _selectedHours * _pricePerHour;

  bool _isSlotAvailable(int hour) {
    final slot = widget.slots.firstWhere((s) => s['hour'] == hour);
    return !slot['isBooked'] && !slot['isPast'];
  }

  void _selectHour(int hour) {
    if (!_isSlotAvailable(hour)) return;

    setState(() {
      if (_startHour == null || (hour >= _startHour! && hour < _endHour!)) {
        _startHour = hour;
        _endHour = hour + 1;
        return;
      }

      final newStart = hour < _startHour! ? hour : _startHour!;
      final newEnd = hour >= _endHour! ? hour + 1 : _endHour!;
      final rangeIsFree = [for (var h = newStart; h < newEnd; h++) h].every(_isSlotAvailable);

      // A booked hour in between can't be skipped over, so start a fresh selection instead.
      if (rangeIsFree) {
        _startHour = newStart;
        _endHour = newEnd;
      } else {
        _startHour = hour;
        _endHour = hour + 1;
      }
    });
  }

  String _hourLabel(int hour) => DateFormat('h a').format(DateTime(2000, 1, 1, hour));

  Widget _legendItem(Color fill, Color? border, String label) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 14,
          height: 14,
          decoration: BoxDecoration(
            color: fill,
            borderRadius: BorderRadius.circular(4),
            border: border == null ? null : Border.all(color: border, width: 1.5),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 12, color: AppColors.inkMuted, fontWeight: FontWeight.w500)),
      ],
    );
  }

  Widget _slotChip(Map<String, dynamic> slot, String lang) {
    final hour = slot['hour'] as int;
    final isPast = slot['isPast'] as bool;
    final isBooked = slot['isBooked'] as bool;
    final unavailable = isPast || isBooked;
    final isSelected = _startHour != null && hour >= _startHour! && hour < _endHour!;

    final background = isSelected
        ? AppColors.primary
        : unavailable
            ? AppColors.outline
            : AppColors.surface;
    final foreground = isSelected
        ? Colors.white
        : unavailable
            ? AppColors.inkFaint
            : AppColors.ink;
    final radius = BorderRadius.circular(AppRadius.md);

    return Material(
      color: background,
      borderRadius: radius,
      child: InkWell(
        borderRadius: radius,
        onTap: unavailable ? null : () => _selectHour(hour),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: radius,
            border: isSelected || unavailable ? null : Border.all(color: AppColors.outline, width: 1.5),
          ),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                _hourLabel(hour),
                style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w700,
                  color: foreground,
                  decoration: unavailable ? TextDecoration.lineThrough : null,
                  decorationColor: foreground,
                ),
              ),
              const SizedBox(height: 2),
              Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (isBooked) ...[
                    Icon(Icons.lock_rounded, size: 12, color: foreground),
                    const SizedBox(width: 3),
                  ],
                  Text(
                    isBooked
                        ? tr('booked', lang)
                        : isPast
                            ? tr('passed', lang)
                            : '₹${_pricePerHour.toStringAsFixed(0)}',
                    style: TextStyle(fontSize: 12, fontWeight: FontWeight.w600, color: foreground),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;
    final scaler = MediaQuery.textScalerOf(context);
    final chipHeight = 26 + 1.4 * (scaler.scale(16) + scaler.scale(12));

    return Column(
      children: [
        Container(
          margin: const EdgeInsets.only(top: 12),
          width: 36,
          height: 4,
          decoration: BoxDecoration(
            color: AppColors.outline,
            borderRadius: BorderRadius.circular(2),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(20, 16, 20, 12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      DateFormat('EEEE, d MMM').format(widget.selectedDate),
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                  ),
                  if (widget.serviceName != null)
                    Pill(
                      label: tr(widget.serviceName!.toLowerCase(), lang),
                      color: AppColors.primaryDark,
                      background: AppColors.primarySoft,
                    ),
                ],
              ),
              if (widget.fieldArea != null && widget.estimatedHours != null) ...[
                const SizedBox(height: 4),
                Text(
                  '${widget.fieldArea!.toStringAsFixed(2)} ${tr('acres', lang)} · ~${widget.estimatedHours!.toStringAsFixed(1)} ${tr('hours', lang)}',
                  style: Theme.of(context).textTheme.bodyMedium,
                ),
              ],
              const SizedBox(height: 14),
              Wrap(
                spacing: 16,
                runSpacing: 6,
                children: [
                  _legendItem(AppColors.surface, AppColors.outline, '${tr('available', lang)} (${widget.availableCount})'),
                  _legendItem(AppColors.primary, null, tr('selected', lang)),
                  _legendItem(AppColors.outline, null, tr('booked', lang)),
                ],
              ),
              if (_selectedHours > 0) ...[
                const SizedBox(height: 14),
                Container(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  decoration: BoxDecoration(
                    color: AppColors.primarySoft,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.schedule_rounded, color: AppColors.primary),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              '${_hourLabel(_startHour!)} – ${_hourLabel(_endHour!)}',
                              style: const TextStyle(fontWeight: FontWeight.w700, color: AppColors.ink),
                            ),
                            Text(
                              '$_selectedHours ${tr(_selectedHours == 1 ? 'hour' : 'hours', lang)}',
                              style: const TextStyle(fontSize: 12, color: AppColors.inkMuted),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '₹${_totalCost.toStringAsFixed(0)}',
                        style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800, color: AppColors.primaryDark),
                      ),
                    ],
                  ),
                ),
              ],
            ],
          ),
        ),
        Expanded(
          child: GridView.builder(
            controller: widget.scrollController,
            padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: 3,
              mainAxisSpacing: 10,
              crossAxisSpacing: 10,
              mainAxisExtent: chipHeight,
            ),
            itemCount: widget.slots.length,
            itemBuilder: (context, index) => _slotChip(widget.slots[index], lang),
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
                  onPressed: _submitting ? null : _confirmBooking,
                  child: _submitting
                      ? const CircularProgressIndicator(color: Colors.white)
                      : Text(
                          'Book $_selectedHours ${_selectedHours == 1 ? 'hour' : 'hours'} for ₹${_totalCost.toStringAsFixed(0)}',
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
    if (_startHour == null || _endHour == null || _submitting) return;
    setState(() => _submitting = true);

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
      fieldLocation: widget.fieldLocation != null
          ? GeoPoint(widget.fieldLocation!.latitude, widget.fieldLocation!.longitude)
          : null,
      fieldSize: widget.fieldArea,
      serviceType: widget.serviceName?.toLowerCase(),
    );

    final messenger = ScaffoldMessenger.of(context);
    final navigator = Navigator.of(context);

    try {
      await BookingService().createBooking(newBooking);
    } catch (e) {
      if (mounted) {
        setState(() => _submitting = false);
        messenger.showSnackBar(SnackBar(content: Text(e is SlotTakenException ? e.toString() : 'Failed: $e')));
      }
      return;
    }

    // The booking is saved; a failed owner notification shouldn't report the booking as failed.
    try {
      await NotificationService().createNotification(
        userId: widget.tractor.ownerId,
        title: 'New Booking Request',
        message: 'You have a new booking request for ${widget.tractor.name}',
        type: 'booking_request',
      );
    } catch (_) {}

    navigator.popUntil((route) => route.isFirst);
    messenger.showSnackBar(
      const SnackBar(
        content: Text('Booking request sent! Check My Bookings.'),
        backgroundColor: Colors.green,
        duration: Duration(seconds: 3),
      ),
    );
  }
}
