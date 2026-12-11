import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:latlong2/latlong.dart';

import '../../../../core/design/service_page_scaffold.dart';
import '../../../../core/design/terra_theme.dart';
import '../../../../core/navigation/app_navigation.dart';
import '../../../../data/api.dart';
import '../../../services/presentation/resident_service_pages.dart';

/// Resident read-only rendered map of estate property pins (GPS verified).
class TerraRenderedMapPage extends StatefulWidget {
  const TerraRenderedMapPage({super.key, required this.serviceContext});
  final ServicePageContext serviceContext;

  @override
  State<TerraRenderedMapPage> createState() => _TerraRenderedMapPageState();
}

class _TerraRenderedMapPageState extends State<TerraRenderedMapPage> {
  List<PropertyLocationRecord> _locations = const [];
  bool _loading = true;
  bool _mineOnly = false;
  bool _verifiedOnly = false;
  String? _error;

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

  bool _isMine(PropertyLocationRecord l) =>
      widget.serviceContext.properties.any((p) => p.id == l.id) ||
      (widget.serviceContext.properties.isNotEmpty && widget.serviceContext.properties.first.id == l.id);

  @override
  Widget build(BuildContext context) {
    return ServicePageScaffold(
      title: 'Property map',
      description: '${widget.serviceContext.estateName} · Rendered estate map with verified property pins.',
      icon: Icons.map_outlined,
      onRefresh: _load,
      child: _loading
          ? const Center(child: CircularProgressIndicator(color: TerraColors.forest))
          : _error != null
              ? ServiceStateMessage(message: _error!, error: true, onRetry: _load)
              : Column(
                  children: [
                    Wrap(
                      spacing: 8,
                      children: [
                        FilterChip(
                          label: const Text('Verified only', style: TextStyle(fontSize: 12)),
                          selected: _verifiedOnly,
                          onSelected: (v) => setState(() => _verifiedOnly = v),
                        ),
                        if (widget.serviceContext.properties.isNotEmpty)
                          FilterChip(
                            label: const Text('My property', style: TextStyle(fontSize: 12)),
                            selected: _mineOnly,
                            onSelected: (v) => setState(() => _mineOnly = v),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    _map(),
                    const SizedBox(height: 14),
                    ...pinnedList(),
                  ],
                ),
    );
  }

  Widget _map() {
    final markers = <Marker>[];
    for (final location in _locations) {
      if (_verifiedOnly && location.verificationStatus != 'verified') continue;
      if (_mineOnly && !_isMine(location)) continue;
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
            child: Icon(Icons.location_on,
                color: location.verificationStatus == 'verified' ? TerraColors.forest : TerraColors.danger, size: 32),
          ),
        ),
      );
    }
    final center = markers.isEmpty ? const LatLng(6.5244, 3.3792) : markers.first.point;
    return ClipRRect(
      borderRadius: BorderRadius.circular(14),
      child: SizedBox(
        height: 360,
        child: FlutterMap(
          options: MapOptions(initialCenter: center, initialZoom: markers.isEmpty ? 11 : 15),
          children: [
            TileLayer(
              urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
              userAgentPackageName: 'lancon.estate',
            ),
            MarkerLayer(markers: markers),
          ],
        ),
      ),
    );
  }

  List<Widget> pinnedList() {
    final pinned = _locations.where((l) => l.latitude != null && l.longitude != null).toList();
    if (pinned.isEmpty) return const [ServiceStateMessage(message: 'No property pins have been captured yet.')];
    return pinned.take(8).map((location) => Card(
          child: ListTile(
            leading: const Icon(Icons.location_on_outlined, color: TerraColors.forest),
            title: Text(location.code, style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text('${location.latitude}, ${location.longitude} · ${location.verificationStatus}',
                style: const TextStyle(fontSize: 11)),
          ),
        )).toList();
  }
}

/// Convenience opener used by the services catalogue.
Future<void> openRenderedMap(BuildContext context, ServicePageContext serviceContext) =>
    AppNavigation.push<void>(context, TerraRenderedMapPage(serviceContext: serviceContext));
