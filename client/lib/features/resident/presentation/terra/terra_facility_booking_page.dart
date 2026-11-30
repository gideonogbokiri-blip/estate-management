import 'package:flutter/material.dart';

import '../../../../core/design/terra_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/api.dart';
import '../../../services/presentation/resident_service_pages.dart';

/// Stitch "Facility Bookings & Services" screen backed by real facility,
/// availability and booking endpoints. No invented fees or QR codes.
class TerraFacilityBookingPage extends StatefulWidget {
  const TerraFacilityBookingPage({
    super.key,
    required this.context,
  });

  final ServicePageContext context;

  @override
  State<TerraFacilityBookingPage> createState() =>
      _TerraFacilityBookingPageState();
}

class _TerraFacilityBookingPageState extends State<TerraFacilityBookingPage> {
  List<EstateFacilityRecord> _facilities = const [];
  List<EstateFacilityBookingRecord> _bookings = const [];
  EstateFacilityRecord? _selected;
  DateTime _date = DateTime.now();
  List<EstateFacilitySlotRecord> _slots = const [];
  EstateFacilitySlotRecord? _slot;
  final _purpose = TextEditingController();
  final _attendees = TextEditingController(text: '2');
  bool _loading = true;
  bool _busy = false;
  String? _error;
  String? _success;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _purpose.dispose();
    _attendees.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    final repository = widget.context.repository;
    final estateId = widget.context.estateId;
    Future<T> guarded<T>(Future<T> Function() read, T fallback) async {
      try {
        return await read();
      } catch (_) {
        return fallback;
      }
    }

    final results = await Future.wait([
      guarded(() => repository.loadResidentEstateFacilities(estateId),
          <EstateFacilityRecord>[]),
      guarded(() => repository.loadMyFacilityBookings(estateId),
          <EstateFacilityBookingRecord>[]),
    ]);
    if (!mounted) return;
    setState(() {
      _facilities = results[0] as List<EstateFacilityRecord>;
      _bookings = results[1] as List<EstateFacilityBookingRecord>;
      _selected ??= _facilities.firstOrNull;
      _loading = false;
    });
    await _loadSlots();
  }

  Future<void> _loadSlots() async {
    final facility = _selected;
    if (facility == null) {
      setState(() => _slots = const []);
      return;
    }
    final date = '${_date.year.toString().padLeft(4, '0')}-'
        '${_date.month.toString().padLeft(2, '0')}-'
        '${_date.day.toString().padLeft(2, '0')}';
    try {
      final slots = await widget.context.repository.loadFacilityAvailability(
        estateId: widget.context.estateId,
        facilityId: facility.id,
        date: date,
      );
      if (!mounted) return;
      setState(() {
        _slots = slots;
        _slot = null;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _slots = const [];
        _slot = null;
      });
    }
  }

  Future<void> _book() async {
    final facility = _selected;
    final slot = _slot;
    if (facility == null || slot == null) {
      setState(() => _error = 'Choose a facility and an available time slot.');
      return;
    }
    if (widget.context.properties.isEmpty) {
      setState(() => _error = 'No property is linked to your account.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _success = null;
    });
    try {
      await widget.context.repository.createResidentFacilityBooking(
        estateId: widget.context.estateId,
        facilityId: facility.id,
        idempotencyKey:
            'booking-${facility.id}-${DateTime.now().microsecondsSinceEpoch}',
        fields: {
          'propertyId': widget.context.properties.first.id,
          'startsAt': slot.startsAt,
          'endsAt': slot.endsAt,
          'attendeeCount': int.tryParse(_attendees.text.trim()) ?? 1,
          'purpose': _purpose.text.trim(),
          'acceptedPolicyVersion': facility.policyVersion,
        },
      );
      if (!mounted) return;
      setState(() {
        _success = 'Reservation submitted to the facility desk.';
        _busy = false;
      });
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _busy = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final active = _bookings.firstOrNull;
    return Theme(
      data: Theme.of(context),
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          title: const Text('Facility bookings'),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 760),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 40),
                children: [
                  TerraLabel('ESTATE PRIVILEGES · VERIFIED RESIDENT'),
                  const SizedBox(height: 6),
                  const Text('Facility Bookings & Services',
                      style: TextStyle(
                          fontFamily: 'Georgia',
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: TerraColors.forest)),
                  const SizedBox(height: 4),
                  const Text(
                    'Reserve shared amenities. Every request is reviewed under the estate facility policy.',
                    style: TextStyle(
                        fontSize: 11, color: TerraColors.muted, height: 1.5),
                  ),
                  const SizedBox(height: 16),
                  if (_success != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TerraCard(
                        color: TerraColors.sage,
                        child: Row(
                          children: [
                            const Icon(Icons.task_alt_outlined,
                                color: TerraColors.forest),
                            const SizedBox(width: 8),
                            Expanded(child: Text(_success!,
                                style: const TextStyle(fontSize: 12))),
                          ],
                        ),
                      ),
                    ),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TerraCard(
                        color: TerraColors.amberWash,
                        child: Text(_error!,
                            style: const TextStyle(
                                fontSize: 12, color: TerraColors.amber)),
                      ),
                    ),
                  if (active != null)
                    TerraCard(
                      color: TerraColors.surfaceMuted,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          TerraSectionTitle(
                            title: 'My active reservation',
                            trailing: TerraBadge(label: active.status),
                          ),
                          const SizedBox(height: 8),
                          Text(active.facilityName,
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, fontSize: 14)),
                          const SizedBox(height: 4),
                          Text(
                            '${AppFormat.date(active.startsAt)} → '
                            '${AppFormat.date(active.endsAt)} · '
                            '${active.attendeeCount} guests',
                            style: const TextStyle(
                                fontSize: 11, color: TerraColors.muted),
                          ),
                          const SizedBox(height: 8),
                          SelectableText(
                            'REF: ${active.reference}',
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: TerraColors.forest),
                          ),
                        ],
                      ),
                    ),
                  const SizedBox(height: 16),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 50),
                      child: Center(
                        child: CircularProgressIndicator(color: TerraColors.forest),
                      ),
                    )
                  else ...[
                    TerraSectionTitle(
                      title: 'Estate amenities',
                      trailing: TerraBadge(label: '${_facilities.length}'),
                    ),
                    const SizedBox(height: 8),
                    if (_facilities.isEmpty)
                      const TerraCard(
                        child: TerraEmpty(
                            message: 'No facilities are available for booking.'),
                      )
                    else
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: _facilities.map((facility) {
                          final selected = facility.id == _selected?.id;
                          return ChoiceChip(
                            label: Text(facility.name,
                                style: const TextStyle(fontSize: 11)),
                            selected: selected,
                            onSelected: (_) {
                              setState(() => _selected = facility);
                              _loadSlots();
                            },
                          );
                        }).toList(),
                      ),
                    const SizedBox(height: 14),
                    if (_selected != null) _bookingCard(_selected!),
                    const SizedBox(height: 18),
                    TerraSectionTitle(
                      title: 'My booking requests',
                      trailing: TerraBadge(label: '${_bookings.length}'),
                    ),
                    const SizedBox(height: 8),
                    if (_bookings.isEmpty)
                      const TerraCard(
                        child: TerraEmpty(message: 'No booking requests yet.'),
                      )
                    else
                      TerraCard(
                        child: Column(
                          children: _bookings.take(6).map((booking) {
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.event_available_outlined,
                                  color: TerraColors.forest, size: 18),
                              title: Text(booking.facilityName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700, fontSize: 12)),
                              subtitle: Text(
                                '${AppFormat.date(booking.startsAt)} · '
                                '${booking.reference} · ${booking.status}',
                                style: const TextStyle(fontSize: 10),
                              ),
                            );
                          }).toList(),
                        ),
                      ),
                  ],
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _bookingCard(EstateFacilityRecord facility) => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TerraSectionTitle(
              title: facility.name,
              trailing: TerraBadge(label: facility.code),
            ),
            const SizedBox(height: 4),
            Text(facility.description,
                style: const TextStyle(
                    fontSize: 11, color: TerraColors.muted, height: 1.5)),
            const SizedBox(height: 12),
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: [
                TerraLabel('Cap: ${facility.capacity} guests'),
                TerraLabel('${facility.durationMinutes} min session'),
                TerraLabel('${facility.openingTime} – ${facility.closingTime}'),
                TerraLabel('${facility.approvalMode} approval'),
                TerraLabel('Policy v${facility.policyVersion}'),
              ],
            ),
            const SizedBox(height: 14),
            TerraSectionTitle(
              title: 'Choose a date',
              trailing: TextButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                    context: context,
                    initialDate: _date,
                    firstDate: DateTime.now(),
                    lastDate: DateTime.now().add(const Duration(days: 60)),
                  );
                  if (picked == null) return;
                  setState(() => _date = picked);
                  await _loadSlots();
                },
                icon: const Icon(Icons.calendar_today_outlined, size: 14),
                label: Text(AppFormat.date(_date.toIso8601String()),
                    style: const TextStyle(fontSize: 10)),
              ),
            ),
            const SizedBox(height: 10),
            if (_slots.isEmpty)
              const TerraEmpty(message: 'No slots are available on this date.')
            else
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _slots.map((slot) {
                  final selected = slot == _slot;
                  final full = slot.remainingCapacity <= 0;
                  return ChoiceChip(
                    label: Text(
                      '${_time(slot.startsAt)} – ${_time(slot.endsAt)}',
                      style: const TextStyle(fontSize: 11),
                    ),
                    selected: selected,
                    disabledColor: TerraColors.surfaceMuted,
                    onSelected: full
                        ? null
                        : (_) => setState(() => _slot = slot),
                  );
                }).toList(),
              ),
            const SizedBox(height: 14),
            TextField(
              controller: _attendees,
              keyboardType: TextInputType.number,
              decoration: const InputDecoration(
                labelText: 'Number of guests',
                prefixIcon: Icon(Icons.groups_outlined),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: _purpose,
              maxLines: 2,
              decoration: const InputDecoration(
                labelText: 'Purpose of booking (optional)',
                prefixIcon: Icon(Icons.notes_outlined),
              ),
            ),
            const SizedBox(height: 14),
            FilledButton.icon(
              onPressed: _busy ? null : _book,
              icon: const Icon(Icons.event_available_outlined),
              label: Text(_busy
                  ? 'Submitting request…'
                  : 'Reserve slot & await approval'),
            ),
            const SizedBox(height: 10),
            const Text(
              'Reservations are subject to facility desk approval. The policy version '
              'you accept is recorded with the request.',
              style: TextStyle(fontSize: 10, color: TerraColors.muted, height: 1.5),
            ),
          ],
        ),
      );

  String _time(String iso) {
    final date = DateTime.tryParse(iso);
    if (date == null) return iso;
    return '${date.hour.toString().padLeft(2, '0')}:'
        '${date.minute.toString().padLeft(2, '0')}';
  }
}
