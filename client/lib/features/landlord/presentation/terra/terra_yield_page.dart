import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/design/terra_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/api.dart';

/// Stitch "Landlord Portfolio Overview / Yield" screen built entirely from
/// the owner's verified portfolio, rent summary and rent schedule.
class TerraYieldPage extends StatefulWidget {
  const TerraYieldPage({
    super.key,
    required this.repository,
    required this.estateId,
    required this.estateName,
    required this.onNavigate,
  });

  final EstateApplicationApiRepository repository;
  final String estateId;
  final String estateName;
  final void Function(String section) onNavigate;

  @override
  State<TerraYieldPage> createState() => _TerraYieldPageState();
}

class _TerraYieldPageState extends State<TerraYieldPage> {
  List<LandlordPortfolioRecord> _portfolio = const [];
  List<LandlordRentSummaryRecord> _rent = const [];
  List<RentScheduleRecord> _schedule = const [];
  List<LandlordMaintenanceRecord> _maintenance = const [];
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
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
      guarded(() => widget.repository.loadLandlordPortfolio(widget.estateId),
          <LandlordPortfolioRecord>[]),
      guarded(() => widget.repository.loadLandlordRentSummary(widget.estateId),
          <LandlordRentSummaryRecord>[]),
      guarded(() => widget.repository.loadRentSchedule(widget.estateId),
          <RentScheduleRecord>[]),
      guarded(() => widget.repository.loadMyLandlordPropertyMaintenance(pageSize: 20),
          <LandlordMaintenanceRecord>[]),
    ]);
    if (!mounted) return;
    setState(() {
      _portfolio = results[0] as List<LandlordPortfolioRecord>;
      _rent = results[1] as List<LandlordRentSummaryRecord>;
      _schedule = results[2] as List<RentScheduleRecord>;
      _maintenance = results[3] as List<LandlordMaintenanceRecord>;
      _loading = false;
    });
  }

  String _money(String? value) => '₦${AppFormat.amount(value ?? '0')}';

  double _num(String? value) => double.tryParse(value ?? '0') ?? 0;

  double get _entitlement =>
      _rent.fold(0, (sum, item) => sum + _num(item.entitlement));
  double get _collected => _rent.fold(0, (sum, item) => sum + _num(item.collected));
  double get _outstanding =>
      _rent.fold(0, (sum, item) => sum + _num(item.outstanding));
  int get _occupied =>
      _portfolio.where((item) => item.occupancyCount > 0).length;
  double get _occupancyRate =>
      _portfolio.isEmpty ? 0 : _occupied / _portfolio.length;
  double get _contractedRent => _portfolio.fold(0, (sum, item) {
        final tenancy = item.currentTenancy;
        final rent = tenancy?['rent'] as Map<String, dynamic>?;
        return sum + _num(rent?['amount']?.toString());
      });

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context),
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          title: const Text('Yield & Portfolio'),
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
              constraints: const BoxConstraints(maxWidth: 1180),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
                children: [
                  TerraLabel('OWNER PORTAL · ${widget.estateName.toUpperCase()}'),
                  const SizedBox(height: 6),
                  const Text(
                    'Portfolio Yield & Settlements',
                    style: TextStyle(
                      fontFamily: 'Georgia',
                      fontSize: 25,
                      fontWeight: FontWeight.w700,
                      color: TerraColors.forest,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    '${_portfolio.length} verified properties · '
                    '$_occupied occupied · ${_schedule.length} rent installments',
                    style: const TextStyle(color: TerraColors.muted, fontSize: 12),
                  ),
                  const SizedBox(height: 18),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 60),
                      child: Center(
                        child: CircularProgressIndicator(color: TerraColors.forest),
                      ),
                    )
                  else ...[
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final cross = constraints.maxWidth >= 900
                            ? 4
                            : constraints.maxWidth >= 520
                                ? 2
                                : 1;
                        return GridView.count(
                          crossAxisCount: cross,
                          shrinkWrap: true,
                          physics: const NeverScrollableScrollPhysics(),
                          mainAxisSpacing: 10,
                          crossAxisSpacing: 10,
                          childAspectRatio: 1.35,
                          children: [
                            TerraMetric(
                                label: 'Contracted rent',
                                value: _money('$_contractedRent'),
                                icon: Icons.description_outlined),
                            TerraMetric(
                                label: 'Rent entitlement',
                                value: _money('$_entitlement'),
                                icon: Icons.account_balance_wallet_outlined),
                            TerraMetric(
                                label: 'Collected',
                                value: _money('$_collected'),
                                icon: Icons.check_circle_outline),
                            TerraMetric(
                                label: 'Outstanding',
                                value: _money('$_outstanding'),
                                icon: Icons.schedule_outlined),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final left = Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _collectionChart(),
                            const SizedBox(height: 14),
                            _unitsCard(),
                          ],
                        );
                        final right = Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _occupancyCard(),
                            const SizedBox(height: 14),
                            _actionCenter(),
                          ],
                        );
                        if (constraints.maxWidth < 1000) {
                          return Column(
                            children: [left, const SizedBox(height: 14), right],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 3, child: left),
                            const SizedBox(width: 14),
                            Expanded(flex: 2, child: right),
                          ],
                        );
                      },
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

  Widget _collectionChart() => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TerraSectionTitle(title: 'Rent collection vs entitlement'),
            const SizedBox(height: 4),
            const Text(
              'Each bar is one scheduled installment. Filled = collected, outline = balance.',
              style: TextStyle(color: TerraColors.muted, fontSize: 11),
            ),
            const SizedBox(height: 14),
            if (_schedule.isEmpty)
              const TerraEmpty(message: 'No rent installments scheduled yet.')
            else
              ..._schedule.take(8).map((item) {
                final total = _num(item.amount);
                final paid = _num(item.paid);
                final ratio = total <= 0 ? 0.0 : (paid / total).clamp(0.0, 1.0);
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              'Due ${AppFormat.date(item.dueDate)}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 11),
                            ),
                          ),
                          Text(
                            '${_money(item.paid)} / ${_money(item.amount)}',
                            style: const TextStyle(
                                fontSize: 10, color: TerraColors.muted),
                          ),
                        ],
                      ),
                      const SizedBox(height: 6),
                      Stack(
                        children: [
                          Container(
                            height: 8,
                            decoration: BoxDecoration(
                              color: TerraColors.surfaceMuted,
                              borderRadius: BorderRadius.circular(4),
                            ),
                          ),
                          FractionallySizedBox(
                            widthFactor: ratio,
                            child: Container(
                              height: 8,
                              decoration: BoxDecoration(
                                color: ratio >= 1
                                    ? TerraColors.forest
                                    : TerraColors.sage,
                                borderRadius: BorderRadius.circular(4),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                );
              }),
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => widget.onNavigate('rent-schedule'),
                icon: const Icon(Icons.chevron_right, size: 15),
                label: const Text('Open rent schedule'),
              ),
            ),
          ],
        ),
      );

  Widget _occupancyCard() => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TerraSectionTitle(title: 'Asset resilience'),
            const SizedBox(height: 12),
            Center(
              child: SizedBox(
                width: 130,
                height: 130,
                child: CustomPaint(
                  painter: _DonutPainter(_occupancyRate),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                          '$_occupied/${_portfolio.length}',
                          style: const TextStyle(
                              fontSize: 22,
                              fontWeight: FontWeight.w800,
                              color: TerraColors.forest),
                        ),
                        const Text('occupied',
                            style: TextStyle(
                                fontSize: 10, color: TerraColors.muted)),
                      ],
                    ),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 12),
            _detailRow(Icons.numbers_outlined, 'Verified properties',
                '${_portfolio.length}'),
            _detailRow(Icons.event_available_outlined, 'Rent installments',
                '${_schedule.length}'),
            _detailRow(Icons.build_outlined, 'Open maintenance',
                '${_maintenance.length}'),
          ],
        ),
      );

  Widget _detailRow(IconData icon, String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Icon(icon, size: 16, color: TerraColors.forest),
            const SizedBox(width: 8),
            Expanded(
                child: Text(label,
                    style: const TextStyle(
                        fontSize: 11, color: TerraColors.muted))),
            Text(value,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: TerraColors.forest)),
          ],
        ),
      );

  Widget _unitsCard() => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TerraSectionTitle(
              title: 'Physical assets',
              trailing: TerraBadge(label: '${_portfolio.length}'),
            ),
            const SizedBox(height: 10),
            if (_portfolio.isEmpty)
              const TerraEmpty(message: 'No verified properties on record.')
            else
              ..._portfolio.map((item) {
                final tenancy = item.currentTenancy;
                final rent = tenancy?['rent'] as Map<String, dynamic>?;
                final tenant = tenancy?['tenantDisplayName']?.toString() ?? '';
                final occupied = item.occupancyCount > 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Container(
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                      color: TerraColors.surfaceMuted,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                item.propertyCode.isEmpty
                                    ? (item.unitNumber ?? 'Property')
                                    : item.propertyCode,
                                style: const TextStyle(
                                    fontWeight: FontWeight.w800, fontSize: 13),
                              ),
                            ),
                            TerraBadge(
                              label: occupied ? 'Occupied' : 'Vacant',
                              tone: occupied
                                  ? TerraBadgeTone.sage
                                  : TerraBadgeTone.amber,
                            ),
                          ],
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${item.propertyType} · ${item.address ?? 'Terra Crest'}',
                          style: const TextStyle(
                              fontSize: 10, color: TerraColors.muted),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            Expanded(
                              child: Text(
                                tenant.isEmpty ? 'No active tenancy' : tenant,
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                            if (rent != null)
                              Text(
                                '${_money(rent['amount']?.toString())} / '
                                '${rent['frequency'] ?? 'period'}',
                                style: const TextStyle(
                                    fontSize: 11,
                                    fontWeight: FontWeight.w700,
                                    color: TerraColors.forest),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                );
              }),
          ],
        ),
      );

  Widget _actionCenter() => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TerraSectionTitle(
              title: 'Action center',
              trailing: TerraBadge(
                label: '${_schedule.where((s) => _num(s.balance) > 0).length}',
                tone: TerraBadgeTone.amber,
              ),
            ),
            const SizedBox(height: 10),
            if (_schedule.isEmpty && _maintenance.isEmpty)
              const TerraEmpty(message: 'No actions require your attention.')
            else ...[
              ..._schedule
                  .where((item) => _num(item.balance) > 0)
                  .take(3)
                  .map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.schedule_outlined,
                              size: 16, color: TerraColors.amber),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text('Outstanding rent',
                                    style: TextStyle(
                                        fontWeight: FontWeight.w700, fontSize: 11)),
                                Text(
                                  'Due ${AppFormat.date(item.dueDate)} · '
                                  '${_money(item.balance)} balance',
                                  style: const TextStyle(
                                      fontSize: 10, color: TerraColors.muted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
              ..._maintenance.take(2).map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.build_outlined,
                              size: 16, color: TerraColors.amber),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.propertyLabel,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700, fontSize: 11)),
                                Text(
                                  '${item.status} · ${item.category}',
                                  style: const TextStyle(
                                      fontSize: 10, color: TerraColors.muted),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
            ],
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => widget.onNavigate('service-charges'),
                icon: const Icon(Icons.chevron_right, size: 15),
                label: const Text('Open service charges'),
              ),
            ),
          ],
        ),
      );
}

class _DonutPainter extends CustomPainter {
  const _DonutPainter(this.ratio);
  final double ratio;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final background = Paint()
      ..color = TerraColors.surfaceMuted
      ..style = PaintingStyle.stroke
      ..strokeWidth = 12;
    final foreground = Paint()
      ..color = TerraColors.forest
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 12;
    canvas.drawCircle(rect.center, size.width / 2 - 8, background);
    canvas.drawArc(
      Rect.fromCircle(center: rect.center, radius: size.width / 2 - 8),
      -math.pi / 2,
      math.pi * 2 * ratio,
      false,
      foreground,
    );
  }

  @override
  bool shouldRepaint(covariant _DonutPainter oldDelegate) =>
      oldDelegate.ratio != ratio;
}
