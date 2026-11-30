import 'package:flutter/material.dart';

import '../../../../core/design/terra_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/api.dart';

/// Stitch "Create Visitor Pass" screen. Issues a real one-time gate
/// credential through the visitor-pass API and shows it exactly once.
class TerraVisitorPassPage extends StatefulWidget {
  const TerraVisitorPassPage({
    super.key,
    required this.repository,
    required this.estateId,
    required this.estateName,
    required this.hostName,
  });

  final EstateApplicationApiRepository repository;
  final String estateId;
  final String estateName;
  final String hostName;

  @override
  State<TerraVisitorPassPage> createState() => _TerraVisitorPassPageState();
}

class _TerraVisitorPassPageState extends State<TerraVisitorPassPage> {
  final _name = TextEditingController();
  final _vehicle = TextEditingController();
  List<ResidentVisitorPropertyRecord> _properties = const [];
  List<EstateGateRecord> _gates = const [];
  List<ResidentVisitorPassRecord> _passes = const [];
  String? _propertyId;
  DateTime _from = DateTime.now().add(const Duration(hours: 1));
  DateTime _until = DateTime.now().add(const Duration(hours: 5));
  Map<String, dynamic>? _issued;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _name.dispose();
    _vehicle.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    Future<T> guarded<T>(Future<T> Function() read, T fallback) async {
      try {
        return await read();
      } catch (_) {
        return fallback;
      }
    }

    final results = await Future.wait([
      guarded(() => widget.repository.loadMyVisitorProperties(widget.estateId),
          <ResidentVisitorPropertyRecord>[]),
      guarded(() => widget.repository.loadMyGates(widget.estateId),
          <EstateGateRecord>[]),
      guarded(() => widget.repository.loadMyVisitorPasses(widget.estateId),
          <ResidentVisitorPassRecord>[]),
    ]);
    if (!mounted) return;
    setState(() {
      _properties = results[0] as List<ResidentVisitorPropertyRecord>;
      _gates = results[1] as List<EstateGateRecord>;
      _passes = results[2] as List<ResidentVisitorPassRecord>;
      _propertyId ??= _properties.firstOrNull?.id;
      _loading = false;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _from,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 30)),
    );
    if (picked == null) return;
    setState(() {
      _from = DateTime(picked.year, picked.month, picked.day, _from.hour, _from.minute);
      _until = DateTime(
          picked.year, picked.month, picked.day, _until.hour, _until.minute);
    });
  }

  Future<void> _pickTime(bool start) async {
    final initial = start ? _from : _until;
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(hour: initial.hour, minute: initial.minute),
    );
    if (picked == null) return;
    setState(() {
      if (start) {
        _from = DateTime(_from.year, _from.month, _from.day, picked.hour, picked.minute);
      } else {
        _until = DateTime(
            _until.year, _until.month, _until.day, picked.hour, picked.minute);
      }
    });
  }

  Future<void> _issue() async {
    final name = _name.text.trim();
    if (name.isEmpty) {
      setState(() => _error = 'Enter the visitor’s full name.');
      return;
    }
    if (_propertyId == null) {
      setState(() => _error = 'Choose the property being visited.');
      return;
    }
    if (!_until.isAfter(_from)) {
      setState(() => _error = 'The access window must end after it starts.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      final pass = await widget.repository.createVisitorPass(
        estateId: widget.estateId,
        propertyId: _propertyId!,
        visitorName: name,
        validFrom: _from,
        validUntil: _until,
        vehicleSummary: _vehicle.text.trim(),
        idempotencyKey:
            'pass-${DateTime.now().microsecondsSinceEpoch}-${name.hashCode}',
      );
      if (!mounted) return;
      setState(() {
        _issued = pass;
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
    return Theme(
      data: Theme.of(context),
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          title: const Text('Create visitor pass'),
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
              constraints: const BoxConstraints(maxWidth: 620),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 40),
                children: [
                  TerraLabel('TERRA CREST · ${widget.estateName.toUpperCase()}'),
                  const SizedBox(height: 6),
                  const Text('Create Visitor Pass',
                      style: TextStyle(
                          fontFamily: 'Georgia',
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: TerraColors.forest)),
                  const SizedBox(height: 4),
                  Text('Host: ${widget.hostName} · Authorized pass issuer',
                      style: const TextStyle(
                          fontSize: 11, color: TerraColors.muted)),
                  const SizedBox(height: 16),
                  if (_issued != null) _issuedCard(_issued!),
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
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 50),
                      child: Center(
                        child: CircularProgressIndicator(color: TerraColors.forest),
                      ),
                    )
                  else ...[
                    TerraCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const TerraSectionTitle(title: 'Guest details'),
                          const SizedBox(height: 10),
                          TextField(
                            controller: _name,
                            decoration: const InputDecoration(
                              labelText: 'Visitor full name',
                              prefixIcon: Icon(Icons.badge_outlined),
                              hintText: 'Enter the visitor’s name',
                            ),
                          ),
                          const SizedBox(height: 12),
                          TextField(
                            controller: _vehicle,
                            decoration: const InputDecoration(
                              labelText: 'Vehicle details (optional)',
                              prefixIcon: Icon(Icons.directions_car_outlined),
                              hintText: 'Plate number and vehicle description',
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TerraCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const TerraSectionTitle(title: 'Property & entry window'),
                          const SizedBox(height: 10),
                          if (_properties.isEmpty)
                            const TerraEmpty(
                                message: 'No property is linked to your account yet.')
                          else
                            InputDecorator(
                              decoration: const InputDecoration(
                                labelText: 'Visiting property',
                                prefixIcon: Icon(Icons.domain_outlined),
                              ),
                              child: DropdownButtonHideUnderline(
                                child: DropdownButton<String>(
                                  value: _propertyId,
                                  isExpanded: true,
                                  items: [
                                    for (final property in _properties)
                                      DropdownMenuItem(
                                        value: property.id,
                                        child: Text(property.label,
                                            style: const TextStyle(fontSize: 13)),
                                      ),
                                  ],
                                  onChanged: (value) =>
                                      setState(() => _propertyId = value),
                                ),
                              ),
                            ),
                          const SizedBox(height: 12),
                          _windowTile(
                            icon: Icons.calendar_today_outlined,
                            label: 'Effective date',
                            value: AppFormat.date(_from.toIso8601String()),
                            onTap: _pickDate,
                          ),
                          _windowTile(
                            icon: Icons.schedule_outlined,
                            label: 'Access from',
                            value: _time(_from),
                            onTap: () => _pickTime(true),
                          ),
                          _windowTile(
                            icon: Icons.event_available_outlined,
                            label: 'Access until',
                            value: _time(_until),
                            onTap: () => _pickTime(false),
                          ),
                          if (_gates.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 12),
                              child: Row(
                                children: [
                                  const Icon(Icons.sensors_outlined,
                                      size: 16, color: TerraColors.forest),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      'Gate routing: ${_gates.first.name} · '
                                      '${_gates.first.code}',
                                      style: const TextStyle(fontSize: 11),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TerraCard(
                      color: TerraColors.surfaceMuted,
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.lock_outline,
                              size: 18, color: TerraColors.forest),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'A one-time gate credential is generated by the estate '
                              'security service. It is shown once and verified at the '
                              'gate terminal against the visitor pass record.',
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: TerraColors.muted,
                                  height: 1.5),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 16),
                    FilledButton.icon(
                      onPressed: _busy ? null : _issue,
                      icon: const Icon(Icons.qr_code_2_outlined),
                      label: Text(_busy
                          ? 'Issuing pass…'
                          : 'Generate pass & show gate credential'),
                    ),
                    const SizedBox(height: 18),
                    TerraSectionTitle(
                      title: 'Previously issued passes',
                      trailing: TerraBadge(label: '${_passes.length}'),
                    ),
                    const SizedBox(height: 8),
                    if (_passes.isEmpty)
                      const TerraCard(
                        child: TerraEmpty(message: 'No visitor passes issued yet.'),
                      )
                    else
                      TerraCard(
                        child: Column(
                          children: _passes.take(5).map((pass) {
                            final active =
                                pass.status.toLowerCase() == 'active' ||
                                    pass.status.toLowerCase() == 'issued';
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: Icon(Icons.qr_code_outlined,
                                  color: active
                                      ? TerraColors.forest
                                      : TerraColors.muted),
                              title: Text(pass.visitorName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700, fontSize: 12)),
                              subtitle: Text(
                                '${pass.propertyLabel} · '
                                '${AppFormat.date(pass.validUntil.toIso8601String())}',
                                style: const TextStyle(fontSize: 10),
                              ),
                              trailing: TerraBadge(
                                label: pass.status,
                                tone: active
                                    ? TerraBadgeTone.sage
                                    : TerraBadgeTone.outline,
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

  String _time(DateTime value) =>
      '${value.hour.toString().padLeft(2, '0')}:'
      '${value.minute.toString().padLeft(2, '0')} WAT';

  Widget _windowTile({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon, color: TerraColors.forest, size: 18),
        title: Text(label,
            style: const TextStyle(fontSize: 10, color: TerraColors.muted)),
        subtitle: Text(value,
            style: const TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: TerraColors.ink)),
        trailing: const Icon(Icons.edit_outlined,
            size: 16, color: TerraColors.muted),
        onTap: onTap,
      );

  Widget _issuedCard(Map<String, dynamic> pass) => TerraCard(
        color: TerraColors.sage,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.task_alt_outlined, color: TerraColors.forest),
                const SizedBox(width: 8),
                const Text('Pass authorized',
                    style: TextStyle(
                        fontWeight: FontWeight.w800, color: TerraColors.forest)),
                const Spacer(),
                const TerraBadge(label: 'VALID', tone: TerraBadgeTone.sage),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              '${pass['visitorDisplayName'] ?? 'Visitor'} · '
              '${pass['propertyId']?.toString().substring(0, 8) ?? ''}',
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
            ),
            const SizedBox(height: 10),
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: TerraColors.white,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  const Text('GATE CREDENTIAL',
                      style: TextStyle(
                          fontSize: 9,
                          letterSpacing: 1.4,
                          fontWeight: FontWeight.w800,
                          color: TerraColors.muted)),
                  const SizedBox(height: 8),
                  SelectableText(
                    '${pass['credential'] ?? ''}',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: TerraColors.forest,
                        letterSpacing: 2),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            Text(
              'Valid ${AppFormat.date(pass['validFrom']?.toString())} – '
              '${AppFormat.date(pass['validUntil']?.toString())} · '
              '${pass['allowedUses'] ?? 1} use(s)',
              style: const TextStyle(fontSize: 11, color: TerraColors.muted),
            ),
          ],
        ),
      );
}
