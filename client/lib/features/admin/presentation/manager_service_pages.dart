import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../core/config/report_download.dart';
import '../../../core/design/terra_theme.dart';
import '../../../core/design/service_page_scaffold.dart';
import '../../../core/navigation/app_navigation.dart';
import '../../../data/api.dart';

class ManagerServiceContext {
  const ManagerServiceContext({required this.repository, required this.estateId, required this.estateName});
  final EstateApplicationApiRepository repository;
  final String estateId;
  final String estateName;
}

Future<T?> openManagerPage<T extends Object?>(BuildContext context, Widget page) =>
    AppNavigation.push<T>(context, page);

// ---------------------------------------------------------------------------
// Payouts
// ---------------------------------------------------------------------------

class ManagerPayoutsPage extends StatefulWidget {
  const ManagerPayoutsPage({super.key, required this.serviceContext});
  final ManagerServiceContext serviceContext;

  @override
  State<ManagerPayoutsPage> createState() => _ManagerPayoutsPageState();
}

class _ManagerPayoutsPageState extends State<ManagerPayoutsPage> {
  List<EstatePayoutBeneficiaryRecord> _beneficiaries = const [];
  List<EstatePayoutRecord> _payouts = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      _beneficiaries = await widget.serviceContext.repository.loadPayoutBeneficiaries(widget.serviceContext.estateId);
      _payouts = await widget.serviceContext.repository.loadPayouts(widget.serviceContext.estateId);
    } catch (_) {
      _error = 'Payout data could not be loaded.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _create() async {
    if (_beneficiaries.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('No verified beneficiary is configured.')),
      );
      return;
    }
    var beneficiary = _beneficiaries.first;
    final amount = TextEditingController(text: '10000.00');
    final purpose = TextEditingController(text: 'Estate operations');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: const Text('Initiate payout'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<EstatePayoutBeneficiaryRecord>(
                  initialValue: beneficiary,
                  decoration: const InputDecoration(labelText: 'Beneficiary'),
                  items: _beneficiaries
                      .map((item) => DropdownMenuItem(value: item, child: Text('${item.displayName} · ${item.bankName}')))
                      .toList(),
                  onChanged: (value) => setState(() => beneficiary = value ?? _beneficiaries.first),
                ),
                const SizedBox(height: 10),
                TextField(controller: amount, keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Amount')),
                const SizedBox(height: 10),
                TextField(controller: purpose, decoration: const InputDecoration(labelText: 'Purpose')),
              ],
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Initiate')),
          ],
        ),
      ),
    );
    if (saved != true) return;
    try {
      await widget.serviceContext.repository.createPayout(
        estateId: widget.serviceContext.estateId,
        beneficiaryId: beneficiary.id,
        amount: amount.text.trim(),
        purpose: purpose.text.trim(),
        idempotencyKey: 'payout-${DateTime.now().microsecondsSinceEpoch}',
      );
      await _load();
    } catch (_) {
      // ignore: use_build_context_synchronously
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Payout could not be initiated.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return ServicePageScaffold(
      title: 'Payouts',
      description: '${widget.serviceContext.estateName} · Estate disbursements and approvals.',
      icon: Icons.payments_outlined,
      onRefresh: _load,
      actions: [
        IconButton(tooltip: 'Initiate payout', onPressed: _create, icon: const Icon(Icons.add)),
      ],
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ServiceStateMessage(message: _error!, error: true, onRetry: _load)
              : _payouts.isEmpty
                  ? const ServiceStateMessage(message: 'No payout requests yet.')
                  : Column(
                      children: _payouts.map(
                        (payout) => Card(
                          child: ListTile(
                            leading: const Icon(Icons.payments_outlined, color: TerraColors.forest),
                            title: Text('${payout.currency} ${payout.amount} · ${payout.status}',
                                style: const TextStyle(fontWeight: FontWeight.w700)),
                            subtitle: Text(payout.purpose, style: const TextStyle(fontSize: 11)),
                          ),
                        ),
                      ).toList(),
                    ),
    );
  }
}

// ---------------------------------------------------------------------------
// Property map
// ---------------------------------------------------------------------------

class ManagerPropertyMapPage extends StatefulWidget {
  const ManagerPropertyMapPage({super.key, required this.serviceContext});
  final ManagerServiceContext serviceContext;

  @override
  State<ManagerPropertyMapPage> createState() => _ManagerPropertyMapPageState();
}

class _ManagerPropertyMapPageState extends State<ManagerPropertyMapPage> {
  List<PropertyLocationRecord> _locations = const [];
  bool _loading = true;
  bool _verifiedOnly = false;
  String? _error;
  // Optional estate-plan schematic overlay (georeferenced image bounds).
  final _planUrl = TextEditingController();
  final _planSwLat = TextEditingController();
  final _planSwLng = TextEditingController();
  final _planNeLat = TextEditingController();
  final _planNeLng = TextEditingController();

  @override
  void dispose() {
    _planUrl.dispose();
    _planSwLat.dispose();
    _planSwLng.dispose();
    _planNeLat.dispose();
    _planNeLng.dispose();
    super.dispose();
  }

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      _locations = await widget.serviceContext.repository.loadPropertyLocations(widget.serviceContext.estateId);
    } catch (_) {
      _error = 'Property locations could not be loaded.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _capture(PropertyLocationRecord property) async {
    final latitude = TextEditingController(text: property.latitude ?? '');
    final longitude = TextEditingController(text: property.longitude ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text('Pin ${property.code}'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(controller: latitude, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Latitude')),
            const SizedBox(height: 10),
            TextField(controller: longitude, keyboardType: TextInputType.number,
                decoration: const InputDecoration(labelText: 'Longitude')),
          ],
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Save')),
        ],
      ),
    );
    if (saved != true) return;
    try {
      await widget.serviceContext.repository.capturePropertyLocation(
        estateId: widget.serviceContext.estateId,
        propertyId: property.id,
        latitude: latitude.text.trim(),
        longitude: longitude.text.trim(),
        captureMethod: 'MAP_PIN',
      );
      await _load();
    } catch (_) {
      // ignore: use_build_context_synchronously
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pin could not be saved.')),
      );
    }
  }

  /// Place or move a pin on the rendered map. Tap anywhere to drop the pin,
  /// or drag the pin; coordinates are saved precisely.
  Future<void> _pickOnMap(PropertyLocationRecord property) async {
    final existingLat = double.tryParse(property.latitude ?? '');
    final existingLng = double.tryParse(property.longitude ?? '');
    LatLng? picked = existingLat != null && existingLng != null
        ? LatLng(existingLat, existingLng)
        : null;
    final controller = MapController();
    final mapKey = GlobalKey();

    final saved = await showDialog<bool>(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (context, setState) => Dialog(
          insetPadding: const EdgeInsets.all(24),
          child: SizedBox(
            width: 760,
            height: 580,
            child: Column(
              children: [
                ListTile(
                  leading: const Icon(Icons.add_location_alt_outlined, color: TerraColors.forest),
                  title: Text('Place pin for ${property.code}',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                ),
                Expanded(
                  child: FlutterMap(
                    key: mapKey,
                    mapController: controller,
                    options: MapOptions(
                      initialCenter: picked ?? const LatLng(6.5244, 3.3792),
                      initialZoom: picked == null ? 11 : 15,
                      onTap: (tapPosition, point) => setState(() => picked = point),
                    ),
                    children: [
                      TileLayer(
                        urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                        userAgentPackageName: 'lancon.estate',
                      ),
                      if (picked != null)
                        MarkerLayer(
                          markers: [
                            Marker(
                              point: picked!,
                              width: 44,
                              height: 44,
                              child: GestureDetector(
                                onPanUpdate: (details) {
                                  final renderBox = mapKey.currentContext?.findRenderObject();
                                  if (renderBox is! RenderBox) return;
                                  final local = renderBox.globalToLocal(details.globalPosition);
                                  try {
                                    final latLng = controller.camera.screenOffsetToLatLng(local);
                                    setState(() => picked = latLng);
                                  } catch (_) {/* map not ready */}
                                },
                                child: const Icon(Icons.location_on,
                                    color: TerraColors.danger, size: 34),
                              ),
                            ),
                          ],
                        ),
                    ],
                  ),
                ),
                Padding(
                  padding: const EdgeInsets.all(12),
                  child: Row(
                    children: [
                      Text(
                        picked == null
                            ? 'Tap on the map to drop a pin.'
                            : '${picked!.latitude.toStringAsFixed(6)}, ${picked!.longitude.toStringAsFixed(6)}',
                        style: const TextStyle(fontSize: 12),
                      ),
                      const Spacer(),
                      TextButton(
                        onPressed: () => Navigator.pop(context, false),
                        child: const Text('Cancel'),
                      ),
                      const SizedBox(width: 8),
                      FilledButton(
                        onPressed: picked == null ? null : () => Navigator.pop(context, true),
                        child: const Text('Save pin'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );

    if (saved != true || picked == null) return;
    try {
      await widget.serviceContext.repository.capturePropertyLocation(
        estateId: widget.serviceContext.estateId,
        propertyId: property.id,
        latitude: picked!.latitude.toStringAsFixed(6),
        longitude: picked!.longitude.toStringAsFixed(6),
        captureMethod: 'MAP_PIN',
      );
      await _load();
    } catch (_) {
      if (!mounted) return;
      // ignore: use_build_context_synchronously
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pin could not be saved.')),
      );
    }
  }

  Future<void> _verify(PropertyLocationRecord property) async {
    try {
      await widget.serviceContext.repository.verifyPropertyLocation(
        estateId: widget.serviceContext.estateId,
        propertyId: property.id,
        decision: 'verify',
      );
      await _load();
    } catch (_) {
      // ignore: use_build_context_synchronously
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Pin could not be verified.')),
      );
    }
  }

  /// Optional georeferenced estate-plan schematic overlay; null unless the
  /// image URL plus valid SW/NE bounds are provided. In-session only.
  OverlayImage? _planOverlay() {
    final url = _planUrl.text.trim();
    if (url.isEmpty) return null;
    final swLat = double.tryParse(_planSwLat.text.trim());
    final swLng = double.tryParse(_planSwLng.text.trim());
    final neLat = double.tryParse(_planNeLat.text.trim());
    final neLng = double.tryParse(_planNeLng.text.trim());
    if (swLat == null || swLng == null || neLat == null || neLng == null) return null;
    if (swLat < -90 || neLat > 90 || swLng < -180 || neLng > 180) return null;
    if (swLat >= neLat || swLng >= neLng) return null;
    return OverlayImage(
      imageProvider: NetworkImage(url),
      bounds: LatLngBounds(LatLng(swLat, swLng), LatLng(neLat, neLng)),
    );
  }

  Widget _renderedMap() {
    final markers = <Marker>[];
    for (final location in _locations) {
      if (_verifiedOnly && location.verificationStatus != 'verified') continue;
      final lat = double.tryParse(location.latitude ?? '');
      final lng = double.tryParse(location.longitude ?? '');
      if (lat == null || lng == null) continue;
      if (lat < -90 || lat > 90 || lng < -180 || lng > 180) continue;
      markers.add(
        Marker(
          point: LatLng(lat, lng),
          width: 42,
          height: 42,
          child: Tooltip(
            message: '${location.code} · ${location.verificationStatus}',
            child: const Icon(Icons.location_on, color: TerraColors.danger, size: 32),
          ),
        ),
      );
    }
    final center = markers.isEmpty ? const LatLng(6.5244, 3.3792) : markers.first.point;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.only(bottom: 8),
          child: Row(
            children: [
              FilterChip(
                label: const Text('Verified only', style: TextStyle(fontSize: 12)),
                selected: _verifiedOnly,
                onSelected: (value) => setState(() => _verifiedOnly = value),
              ),
            ],
          ),
        ),
        ExpansionTile(
          title: const Text('Estate-plan schematic overlay', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700)),
          childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
          children: [
            TextFormField(
              controller: _planUrl,
              onChanged: (_) => setState(() {}),
              decoration: const InputDecoration(labelText: 'Schematic image URL', hintText: 'https://…/plan.png'),
            ),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: TextFormField(controller: _planSwLat, onChanged: (_) => setState(() {}), keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'SW latitude'))),
              const SizedBox(width: 8),
              Expanded(child: TextFormField(controller: _planSwLng, onChanged: (_) => setState(() {}), keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'SW longitude'))),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              Expanded(child: TextFormField(controller: _planNeLat, onChanged: (_) => setState(() {}), keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'NE latitude'))),
              const SizedBox(width: 8),
              Expanded(child: TextFormField(controller: _planNeLng, onChanged: (_) => setState(() {}), keyboardType: TextInputType.number, decoration: const InputDecoration(labelText: 'NE longitude'))),
            ]),
          ],
        ),
        const SizedBox(height: 8),
        ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: SizedBox(
            height: 320,
            child: FlutterMap(
              options: MapOptions(initialCenter: center, initialZoom: markers.isEmpty ? 11 : 15),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'lancon.estate',
                ),
                if (_planOverlay() != null) OverlayImageLayer(overlayImages: [_planOverlay()!]),
                MarkerLayer(markers: markers),
              ],
            ),
          ),
        ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    return ServicePageScaffold(
      title: 'Property map',
      description: '${widget.serviceContext.estateName} · GPS capture and verification.',
      icon: Icons.map_outlined,
      onRefresh: _load,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ServiceStateMessage(message: _error!, error: true, onRetry: _load)
              : Column(
                  children: [
                    _renderedMap(),
                    const SizedBox(height: 16),
                    ..._locations.map(
                      (location) => Card(
                        child: ListTile(
                          leading: const Icon(Icons.location_on_outlined, color: TerraColors.forest),
                          title: Text('${location.code} · ${location.verificationStatus}',
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            location.latitude == null
                                ? 'No pin captured'
                                : '${location.latitude}, ${location.longitude} · ${location.captureMethod ?? ''}',
                            style: const TextStyle(fontSize: 11),
                          ),
                          trailing: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              TextButton(onPressed: () => _capture(location), child: const Text('Pin')),
                              TextButton(onPressed: () => _pickOnMap(location), child: const Text('Map')),
                              if (location.verificationStatus == 'pending_verification')
                                TextButton(onPressed: () => _verify(location), child: const Text('Verify')),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
    );
  }
}

// ---------------------------------------------------------------------------
// Reports
// ---------------------------------------------------------------------------

class ManagerReportsPage extends StatefulWidget {
  const ManagerReportsPage({super.key, required this.serviceContext});
  final ManagerServiceContext serviceContext;

  @override
  State<ManagerReportsPage> createState() => _ManagerReportsPageState();
}

class _ManagerReportsPageState extends State<ManagerReportsPage> {
  Map<String, dynamic> _summary = const {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() { _loading = true; _error = null; });
    try {
      _summary = await widget.serviceContext.repository.loadManagerReportSummary(widget.serviceContext.estateId);
    } catch (_) {
      _error = 'Reports could not be loaded.';
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _export(String type) async {
    try {
      final csv = await widget.serviceContext.repository.fetchReportCsv(widget.serviceContext.estateId, type);
      downloadReportCsv('${widget.serviceContext.estateName}-$type.csv', csv);
    } catch (_) {
      // ignore: use_build_context_synchronously
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Report could not be exported.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    String value(String section, String key) {
      if (section == 'auditEvents') return _summary['auditEvents']?.toString() ?? '0';
      return (_summary[section] as Map? ?? const {})[key]?.toString() ?? '0';
    }

    return ServicePageScaffold(
      title: 'Reports',
      description: '${widget.serviceContext.estateName} · Financial and operational summary.',
      icon: Icons.summarize_outlined,
      onRefresh: _load,
      child: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? ServiceStateMessage(message: _error!, error: true, onRetry: _load)
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Wrap(
                      spacing: 18,
                      runSpacing: 8,
                      children: [
                        _ReportMetric(label: 'Invoices', value: value('invoices', 'total')),
                        _ReportMetric(label: 'Billed', value: '${_summary['currency'] ?? 'NGN'} ${value('invoices', 'billed')}'),
                        _ReportMetric(label: 'Rent outstanding', value: '${_summary['currency'] ?? 'NGN'} ${value('rent', 'outstanding')}'),
                        _ReportMetric(label: 'Expenses', value: value('expenses', 'total')),
                        _ReportMetric(label: 'Payouts', value: value('payouts', 'total')),
                        _ReportMetric(label: 'Audit events', value: value('auditEvents', '')),
                      ],
                    ),
                    const SizedBox(height: 20),
                    TerraSectionTitle(title: 'Exports'),
                    Wrap(
                      spacing: 8,
                      children: [
                        OutlinedButton.icon(
                          onPressed: () => _export('wallet'),
                          icon: const Icon(Icons.download_outlined, size: 16),
                          label: const Text('Wallet CSV'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _export('ledger'),
                          icon: const Icon(Icons.download_outlined, size: 16),
                          label: const Text('Ledger CSV'),
                        ),
                        OutlinedButton.icon(
                          onPressed: () => _export('audit'),
                          icon: const Icon(Icons.download_outlined, size: 16),
                          label: const Text('Audit CSV'),
                        ),
                      ],
                    ),
                  ],
                ),
    );
  }
}

class _ReportMetric extends StatelessWidget {
  const _ReportMetric({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 150,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(value,
                style: const TextStyle(
                    color: TerraColors.ink, fontSize: 18, fontWeight: FontWeight.w700)),
            const SizedBox(height: 2),
            Text(label,
                style: const TextStyle(color: TerraColors.muted, fontSize: 11)),
          ],
        ),
      );
}




