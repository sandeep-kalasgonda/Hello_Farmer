import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/material.dart';
import 'package:hello_farmer/models/tractor.dart';
import 'package:hello_farmer/services/booking_service.dart';
import 'package:hello_farmer/services/language_service.dart';
import 'package:hello_farmer/theme/app_theme.dart';
import 'package:hello_farmer/utils/translations.dart';
import 'package:hello_farmer/widgets/ui.dart';
import 'package:intl/intl.dart';
import 'package:provider/provider.dart';

/// Owner taps days to stop farmers booking them (repairs, own fieldwork, festivals).
class AvailabilityScreen extends StatefulWidget {
  final Tractor tractor;

  const AvailabilityScreen({super.key, required this.tractor});

  @override
  State<AvailabilityScreen> createState() => _AvailabilityScreenState();
}

class _AvailabilityScreenState extends State<AvailabilityScreen> {
  /// Matches how far ahead farmers can book.
  static const _daysAhead = 30;

  final _service = BookingService();
  late final DateTime _today = DateUtils.dateOnly(DateTime.now());
  late final DateTime _lastDay = _today.add(const Duration(days: _daysAhead));
  late final Future<Set<String>> _bookedDays = _service.bookedDays(widget.tractor.id, _today, _lastDay);
  late final Stream<Set<String>> _blockedDays = FirebaseFirestore.instance
      .collection('tractors')
      .doc(widget.tractor.id)
      .snapshots()
      .map((doc) => Set<String>.from(doc.data()?['blockedDays'] ?? const []));
  final Set<String> _saving = {};

  Future<void> _toggle(DateTime day, bool blocked, bool booked, String lang) async {
    final key = BookingService.dayKey(day);
    if (booked && !blocked) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(tr('day_has_bookings', lang))));
      return;
    }
    setState(() => _saving.add(key));
    try {
      await _service.setDayBlocked(widget.tractor.id, day, !blocked);
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${tr('error', lang)}: $e'), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _saving.remove(key));
    }
  }

  @override
  Widget build(BuildContext context) {
    final lang = Provider.of<LanguageService>(context).locale.languageCode;
    final months = <DateTime>{
      for (var d = _today; !d.isAfter(_lastDay); d = d.add(const Duration(days: 1))) DateTime(d.year, d.month),
    }.toList();

    return Scaffold(
      appBar: AppBar(title: Text(tr('availability', lang))),
      body: FutureBuilder<Set<String>>(
        future: _bookedDays,
        builder: (context, bookedSnapshot) => StreamBuilder<Set<String>>(
          stream: _blockedDays,
          builder: (context, blockedSnapshot) {
            if (bookedSnapshot.hasError || blockedSnapshot.hasError) {
              return EmptyState(
                icon: Icons.cloud_off_rounded,
                title: tr('error', lang),
                message: '${bookedSnapshot.error ?? blockedSnapshot.error}',
              );
            }
            if (!bookedSnapshot.hasData || !blockedSnapshot.hasData) {
              return const Center(child: CircularProgressIndicator());
            }
            final booked = bookedSnapshot.data!;
            final blocked = blockedSnapshot.data!;

            return ListView(
              padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
              children: [
                Text(widget.tractor.name, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text(tr('availability_hint', lang), style: const TextStyle(color: AppColors.inkMuted)),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 16,
                  runSpacing: 8,
                  children: [
                    _Legend(color: AppColors.surface, border: AppColors.outline, label: tr('available', lang)),
                    _Legend(color: AppColors.dangerSoft, border: AppColors.danger, label: tr('blocked', lang)),
                    _Legend(color: AppColors.primarySoft, border: AppColors.primary, label: tr('has_bookings', lang)),
                  ],
                ),
                for (final month in months) ...[
                  const SizedBox(height: 20),
                  Text(
                    DateFormat('MMMM y').format(month),
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16),
                  ),
                  const SizedBox(height: 8),
                  _MonthGrid(
                    month: month,
                    firstDay: _today,
                    lastDay: _lastDay,
                    blocked: blocked,
                    booked: booked,
                    saving: _saving,
                    onTap: (day, isBlocked, isBooked) => _toggle(day, isBlocked, isBooked, lang),
                  ),
                ],
              ],
            );
          },
        ),
      ),
    );
  }
}

class _MonthGrid extends StatelessWidget {
  final DateTime month;
  final DateTime firstDay;
  final DateTime lastDay;
  final Set<String> blocked;
  final Set<String> booked;
  final Set<String> saving;
  final void Function(DateTime day, bool blocked, bool booked) onTap;

  const _MonthGrid({
    required this.month,
    required this.firstDay,
    required this.lastDay,
    required this.blocked,
    required this.booked,
    required this.saving,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final daysInMonth = DateUtils.getDaysInMonth(month.year, month.month);
    // Monday-first grid; DateTime.weekday is 1 (Mon) .. 7 (Sun).
    final leadingBlanks = DateTime(month.year, month.month).weekday - 1;
    final weekdayLabels = [for (var i = 0; i < 7; i++) DateFormat.E().format(DateTime(2024, 1, 1 + i)).substring(0, 2)];

    return Column(
      children: [
        Row(
          children: [
            for (final label in weekdayLabels)
              Expanded(
                child: Center(
                  child: Text(label, style: const TextStyle(fontSize: 12, color: AppColors.inkFaint, fontWeight: FontWeight.w600)),
                ),
              ),
          ],
        ),
        const SizedBox(height: 6),
        GridView.count(
          crossAxisCount: 7,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          mainAxisSpacing: 6,
          crossAxisSpacing: 6,
          children: [
            for (var i = 0; i < leadingBlanks; i++) const SizedBox.shrink(),
            for (var d = 1; d <= daysInMonth; d++) _dayCell(DateTime(month.year, month.month, d)),
          ],
        ),
      ],
    );
  }

  Widget _dayCell(DateTime day) {
    final key = BookingService.dayKey(day);
    final inRange = !day.isBefore(firstDay) && !day.isAfter(lastDay);
    final isBlocked = blocked.contains(key);
    final isBooked = booked.contains(key);
    final isSaving = saving.contains(key);

    final (background, border, text) = !inRange
        ? (Colors.transparent, Colors.transparent, AppColors.inkFaint.withValues(alpha: 0.5))
        : isBlocked
            ? (AppColors.dangerSoft, AppColors.danger, AppColors.danger)
            : isBooked
                ? (AppColors.primarySoft, AppColors.primary, AppColors.primaryDark)
                : (AppColors.surface, AppColors.outline, AppColors.ink);

    return Material(
      color: background,
      borderRadius: BorderRadius.circular(AppRadius.sm),
      child: InkWell(
        borderRadius: BorderRadius.circular(AppRadius.sm),
        onTap: !inRange || isSaving ? null : () => onTap(day, isBlocked, isBooked),
        child: Ink(
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.sm),
            border: Border.all(color: border),
          ),
          child: Center(
            child: isSaving
                ? const SizedBox(width: 14, height: 14, child: CircularProgressIndicator(strokeWidth: 2))
                : Text(
                    '${day.day}',
                    style: TextStyle(
                      color: text,
                      fontWeight: FontWeight.w600,
                      decoration: isBlocked ? TextDecoration.lineThrough : null,
                    ),
                  ),
          ),
        ),
      ),
    );
  }
}

class _Legend extends StatelessWidget {
  final Color color;
  final Color border;
  final String label;

  const _Legend({required this.color, required this.border, required this.label});

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Container(
          width: 16,
          height: 16,
          decoration: BoxDecoration(
            color: color,
            borderRadius: BorderRadius.circular(4),
            border: Border.all(color: border),
          ),
        ),
        const SizedBox(width: 6),
        Text(label, style: const TextStyle(fontSize: 13, color: AppColors.inkMuted)),
      ],
    );
  }
}
