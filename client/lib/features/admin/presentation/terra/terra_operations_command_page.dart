import 'package:flutter/material.dart';

import '../../../../core/design/terra_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/api.dart';

/// Stitch "Estate Overview / Operations Command" screen.
/// The workboards are populated from live estate endpoints; no placeholder
/// telemetry or invented financial figures are shown.
class TerraOperationsCommandPage extends StatefulWidget {
  const TerraOperationsCommandPage({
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
  State<TerraOperationsCommandPage> createState() =>
      _TerraOperationsCommandPageState();
}

class _TerraOperationsCommandPageState
    extends State<TerraOperationsCommandPage> {
  EstateManagerDashboardSummary? _summary;
  EstateTreasurySummary? _treasury;
  Map<String, dynamic> _report = const {};
  List<ResidentAccessRequest> _requests = const [];
  List<TenancyApprovalRecord> _tenancies = const [];
  List<RentScheduleRecord> _schedule = const [];
  List<EstateMaintenanceQueueItem> _maintenance = const [];
  List<EstateGateAccessEventRecord> _events = const [];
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
      guarded(() => widget.repository.loadManagerDashboard(widget.estateId),
          null as EstateManagerDashboardSummary?),
      guarded(() => widget.repository.loadTreasurySummary(widget.estateId),
          null as EstateTreasurySummary?),
      guarded(() => widget.repository.loadManagerReportSummary(widget.estateId),
          <String, dynamic>{}),
      guarded(() => widget.repository.loadResidentAccessRequests(widget.estateId),
          <ResidentAccessRequest>[]),
      guarded(() => widget.repository.loadPendingTenancyApprovals(widget.estateId),
          <TenancyApprovalRecord>[]),
      guarded(() => widget.repository.loadRentSchedule(widget.estateId),
          <RentScheduleRecord>[]),
      guarded(
          () => widget.repository.loadMaintenanceQueue(
              widget.estateId, pageSize: 10),
          null as EstateMaintenanceQueue?),
      guarded(
          () => widget.repository.loadGateAccessEvents(
              estateId: widget.estateId, pageSize: 10),
          <EstateGateAccessEventRecord>[]),
    ]);
    if (!mounted) return;
    setState(() {
      _summary = results[0] as EstateManagerDashboardSummary?;
      _treasury = results[1] as EstateTreasurySummary?;
      _report = results[2] as Map<String, dynamic>;
      _requests = results[3] as List<ResidentAccessRequest>;
      _tenancies = results[4] as List<TenancyApprovalRecord>;
      _schedule = results[5] as List<RentScheduleRecord>;
      _maintenance = (results[6] as EstateMaintenanceQueue?)?.items ?? const [];
      _events = results[7] as List<EstateGateAccessEventRecord>;
      _loading = false;
    });
  }

  String _money(String? value) => '₦${AppFormat.amount(value ?? '0')}';

  int _daysLeft(String iso) {
    final due = DateTime.tryParse(iso);
    if (due == null) return 0;
    return due.difference(DateTime.now()).inDays;
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    return Theme(
      data: Theme.of(context),
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          title: const Text('Operations Command'),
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
              constraints: const BoxConstraints(maxWidth: 1320),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
                children: [
                  TerraLabel('OPERATIONS EXECUTIVE SUITE · ${widget.estateName.toUpperCase()}'),
                  const SizedBox(height: 6),
                  Text(
                    'Good day, Estate Manager',
                    style: TextStyle(
                      fontFamily: 'Georgia',
                      fontSize: 25,
                      fontWeight: FontWeight.w700,
                      color: TerraColors.forest,
                    ),
                  ),
                  const SizedBox(height: 6),
                  Text(
                    summary == null
                        ? 'Operational overview of ${widget.estateName}.'
                        : '${summary.propertyTotal} units · ${summary.residentMemberships} residents · '
                            '${summary.activeTenancies} active tenancies',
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
                    _kpis(summary),
                    const SizedBox(height: 20),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final left = Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _reviewQueue(),
                            const SizedBox(height: 14),
                            _expiryWatchlist(),
                            const SizedBox(height: 14),
                            _maintenanceCard(),
                          ],
                        );
                        final right = Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _gateCard(),
                            const SizedBox(height: 14),
                            _shortcutsCard(),
                          ],
                        );
                        if (constraints.maxWidth < 1050) {
                          return Column(
                            children: [left, const SizedBox(height: 14), right],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 7, child: left),
                            const SizedBox(width: 14),
                            Expanded(flex: 5, child: right),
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

  Widget _kpis(EstateManagerDashboardSummary? summary) {
    final total = summary?.propertyTotal ?? 0;
    final occupied = summary?.occupiedProperties ?? 0;
    final rate = total == 0 ? 0.0 : occupied / total;
    return LayoutBuilder(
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
          childAspectRatio: 1.4,
          children: [
            TerraMetric(
              label: 'Portfolio units',
              value: '$total',
              icon: Icons.apartment_outlined,
            ),
            TerraMetric(
              label: 'Verified residents',
              value: '${summary?.residentMemberships ?? 0}',
              icon: Icons.people_outline,
            ),
            TerraMetric(
              label: 'Estate collections',
              value: _money(_treasury?.collections),
              icon: Icons.account_balance_wallet_outlined,
            ),
            TerraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      const Icon(Icons.meeting_room_outlined,
                          color: TerraColors.forest, size: 18),
                      const Spacer(),
                      TerraBadge(label: '${(rate * 100).round()}%'),
                    ],
                  ),
                  const Spacer(),
                  const Text('OCCUPANCY',
                      style: TextStyle(fontSize: 9, color: TerraColors.muted)),
                  const SizedBox(height: 2),
                  Text('$occupied / $total',
                      style: const TextStyle(
                          fontSize: 19,
                          fontWeight: FontWeight.w800,
                          color: TerraColors.forest)),
                  const SizedBox(height: 8),
                  LinearProgressIndicator(
                    value: rate,
                    backgroundColor: TerraColors.surfaceMuted,
                    color: TerraColors.forest,
                    minHeight: 4,
                  ),
                ],
              ),
            ),
          ],
        );
      },
    );
  }

  Widget _reviewQueue() => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TerraSectionTitle(
              title: 'Critical review queue',
              trailing: TerraBadge(
                label: '${_requests.length + _tenancies.length}',
                tone: TerraBadgeTone.amber,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Resident access requests and tenancies awaiting a decision.',
              style: TextStyle(color: TerraColors.muted, fontSize: 11),
            ),
            const SizedBox(height: 10),
            if (_requests.isEmpty && _tenancies.isEmpty)
              const TerraEmpty(message: 'Nothing is waiting for review.')
            else ...[
              ..._requests.take(4).map(
                    (request) => _queueRow(
                      initials: _initials(request.applicantName),
                      title: request.applicantName,
                      subtitle: '${request.propertyCode ?? 'Property'} · '
                          '${request.relationship ?? 'Resident'} · ${request.status}',
                      badge: 'Access request',
                      onTap: () => widget.onNavigate('approvals'),
                    ),
                  ),
              ..._tenancies.take(2).map(
                    (tenancy) => _queueRow(
                      initials: _initials(tenancy.tenantName),
                      title: tenancy.tenantName,
                      subtitle: '${tenancy.propertyCode} · ${tenancy.frequency} · '
                          '${_money(tenancy.amount)}',
                      badge: 'Tenancy approval',
                      onTap: () => widget.onNavigate('tenancies'),
                    ),
                  ),
            ],
          ],
        ),
      );

  Widget _queueRow({
    required String initials,
    required String title,
    required String subtitle,
    required String badge,
    required VoidCallback onTap,
  }) =>
      Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            CircleAvatar(
              backgroundColor: TerraColors.surfaceMuted,
              child: Text(initials,
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: TerraColors.forest)),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title,
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 12)),
                  Text(subtitle,
                      style: const TextStyle(
                          fontSize: 10, color: TerraColors.muted)),
                ],
              ),
            ),
            OutlinedButton(
              onPressed: onTap,
              style: OutlinedButton.styleFrom(
                  minimumSize: const Size(0, 30),
                  padding: const EdgeInsets.symmetric(horizontal: 10)),
              child: Text(badge, style: const TextStyle(fontSize: 10)),
            ),
          ],
        ),
      );

  Widget _expiryWatchlist() {
    final upcoming = [..._schedule]
      ..sort((a, b) => a.dueDate.compareTo(b.dueDate));
    final visible = upcoming.take(3).toList();
    return TerraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TerraSectionTitle(
            title: 'Rent due watchlist',
            trailing: TerraBadge(label: '${upcoming.length}'),
          ),
          const SizedBox(height: 4),
          const Text(
            'Upcoming rent installments from the current schedule.',
            style: TextStyle(color: TerraColors.muted, fontSize: 11),
          ),
          const SizedBox(height: 10),
          if (visible.isEmpty)
            const TerraEmpty(message: 'No rent installments scheduled.')
          else
            ...visible.map((item) {
              final days = _daysLeft(item.dueDate);
              final tone = days <= 14 ? TerraBadgeTone.danger : TerraBadgeTone.sage;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    TerraBadge(
                        label: days < 0 ? '${-days}d overdue' : '${days}d',
                        tone: tone),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            '${item.periodStart} → ${item.periodEnd}',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 11),
                          ),
                          Text(
                            'Due ${AppFormat.date(item.dueDate)} · '
                            '${_money(item.balance)} outstanding · ${item.status}',
                            style: const TextStyle(
                                fontSize: 10, color: TerraColors.muted),
                          ),
                        ],
                      ),
                    ),
                    IconButton(
                      tooltip: 'Open levies',
                      onPressed: () => widget.onNavigate('levies'),
                      icon: const Icon(Icons.chevron_right, size: 18),
                    ),
                  ],
                ),
              );
            }),
        ],
      ),
    );
  }

  Widget _maintenanceCard() => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TerraSectionTitle(
              title: 'Maintenance dispatch',
              trailing: TerraBadge(label: '${_maintenance.length}'),
            ),
            const SizedBox(height: 10),
            if (_maintenance.isEmpty)
              const TerraEmpty(message: 'No open work orders.')
            else
              ..._maintenance.take(3).map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Icon(
                            item.priority.toLowerCase() == 'critical'
                                ? Icons.priority_high
                                : Icons.build_outlined,
                            color: item.priority.toLowerCase() == 'critical'
                                ? TerraColors.danger
                                : TerraColors.amber,
                            size: 17,
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item.description,
                                    maxLines: 1,
                                    overflow: TextOverflow.ellipsis,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700, fontSize: 11)),
                                Text(
                                  '${item.reference} · ${item.propertyLabel} · '
                                  '${item.status}',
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
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => widget.onNavigate('security'),
                icon: const Icon(Icons.chevron_right, size: 15),
                label: const Text('Open operations desk'),
              ),
            ),
          ],
        ),
      );

  Widget _gateCard() => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TerraSectionTitle(
              title: 'Gate access stream',
              trailing: TerraBadge(
                  label: '${_events.length}', tone: TerraBadgeTone.sage),
            ),
            const SizedBox(height: 4),
            Text(
              'Most recent recorded gate events · '
              '${_report['auditEvents'] ?? 0} audit events on record.',
              style: const TextStyle(color: TerraColors.muted, fontSize: 11),
            ),
            const SizedBox(height: 10),
            if (_events.isEmpty)
              const TerraEmpty(message: 'No gate events recorded yet.')
            else
              ..._events.take(5).map(
                    (event) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        children: [
                          const Icon(Icons.sensors_outlined,
                              size: 16, color: TerraColors.forest),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(event.eventKind,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700, fontSize: 11)),
                                Text(
                                  '${event.propertyLabel ?? 'Gate'} · '
                                  '${AppFormat.date(event.occurredAt)}',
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
            Align(
              alignment: Alignment.centerLeft,
              child: TextButton.icon(
                onPressed: () => widget.onNavigate('personnel'),
                icon: const Icon(Icons.chevron_right, size: 15),
                label: const Text('Open security desk'),
              ),
            ),
          ],
        ),
      );

  Widget _shortcutsCard() => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TerraSectionTitle(title: 'Command shortcuts'),
            const SizedBox(height: 10),
            Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                _shortcut(Icons.account_balance_wallet_outlined, 'Treasury',
                    () => widget.onNavigate('treasury')),
                _shortcut(Icons.payments_outlined, 'Payouts',
                    () => widget.onNavigate('payouts')),
                _shortcut(Icons.summarize_outlined, 'Reports',
                    () => widget.onNavigate('reports')),
                _shortcut(Icons.shield_outlined, 'Security',
                    () => widget.onNavigate('security')),
              ],
            ),
          ],
        ),
      );

  Widget _shortcut(IconData icon, String label, VoidCallback onTap) =>
      SizedBox(
        width: 130,
        child: OutlinedButton.icon(
          onPressed: onTap,
          icon: Icon(icon, size: 16),
          label: Text(label, style: const TextStyle(fontSize: 11)),
        ),
      );

  String _initials(String name) => name
      .trim()
      .split(RegExp(r'\s+'))
      .take(2)
      .map((part) => part.isEmpty ? '' : part[0].toUpperCase())
      .join();
}
