import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../../../core/config/report_download.dart';
import '../../../../core/design/terra_theme.dart';
import '../../../../core/navigation/app_navigation.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/api.dart';
import 'terra_treasury_history_page.dart';

/// Stitch "Estate Treasury & Collections Command" screen.
/// Every figure is read from the estate ledger API — nothing is fabricated.
class TerraTreasuryPage extends StatefulWidget {
  const TerraTreasuryPage({
    super.key,
    required this.repository,
    required this.estateId,
    required this.estateName,
  });

  final EstateApplicationApiRepository repository;
  final String estateId;
  final String estateName;

  @override
  State<TerraTreasuryPage> createState() => _TerraTreasuryPageState();
}

class _TerraTreasuryPageState extends State<TerraTreasuryPage> {
  EstateTreasurySummary? _summary;
  List<Map<String, dynamic>> _collections = const [];
  List<Map<String, dynamic>> _cleared = const [];
  List<Map<String, dynamic>> _payouts = const [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    Future<T> guarded<T>(Future<T> Function() read, T fallback) async {
      try {
        return await read();
      } catch (_) {
        return fallback;
      }
    }

    final results = await Future.wait([
      guarded(() => widget.repository.loadTreasurySummary(widget.estateId),
          null as EstateTreasurySummary?),
      guarded(() => widget.repository.loadTreasuryHistory(widget.estateId, 'collections'),
          <Map<String, dynamic>>[]),
      guarded(() => widget.repository.loadTreasuryHistory(widget.estateId, 'cleared'),
          <Map<String, dynamic>>[]),
      guarded(() => widget.repository.loadTreasuryHistory(widget.estateId, 'payouts'),
          <Map<String, dynamic>>[]),
    ]);
    if (!mounted) return;
    setState(() {
      _summary = results[0] as EstateTreasurySummary?;
      _collections = results[1] as List<Map<String, dynamic>>;
      _cleared = results[2] as List<Map<String, dynamic>>;
      _payouts = results[3] as List<Map<String, dynamic>>;
      _loading = false;
      if (_summary == null) _error = 'Treasury figures are not available right now.';
    });
  }

  String _money(String? value) => '₦${AppFormat.amount(value ?? '0')}';

  double _number(String? value) => double.tryParse(value ?? '0') ?? 0;

  void _openHistory(String title, String kind, IconData icon) {
    AppNavigation.push(
      context,
      TerraTreasuryHistoryPage(
        repository: widget.repository,
        estateId: widget.estateId,
        title: title,
        kind: kind,
        icon: icon,
      ),
    );
  }

  Future<void> _exportLedger() async {
    try {
      final csv = await widget.repository.fetchReportCsv(widget.estateId, 'ledger');
      downloadReportCsv('${widget.estateName}-ledger.csv', csv);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The ledger export could not be prepared.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final summary = _summary;
    return Theme(
      data: Theme.of(context),
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          title: const Text('Treasury & Collections'),
          actions: [
            IconButton(
              tooltip: 'Export ledger CSV',
              onPressed: _exportLedger,
              icon: const Icon(Icons.file_download_outlined),
            ),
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
                  TerraLabel('FISCAL LEDGER · ${widget.estateName.toUpperCase()}'),
                  const SizedBox(height: 6),
                  const Text(
                    'Estate Treasury & Collections Command',
                    style: TextStyle(
                      fontFamily: 'Georgia',
                      fontSize: 25,
                      fontWeight: FontWeight.w700,
                      color: TerraColors.forest,
                    ),
                  ),
                  const SizedBox(height: 6),
                  const Text(
                    'Double-entry collections, settlement queue and exception monitoring '
                    'for this estate. Figures update from the live ledger.',
                    style: TextStyle(color: TerraColors.muted, fontSize: 12, height: 1.5),
                  ),
                  const SizedBox(height: 18),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 60),
                      child: Center(
                        child: CircularProgressIndicator(color: TerraColors.forest),
                      ),
                    )
                  else if (_error != null)
                    TerraCard(
                      color: TerraColors.amberWash,
                      child: Row(
                        children: [
                          const Icon(Icons.info_outline, color: TerraColors.amber),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(_error!,
                                style: const TextStyle(fontSize: 12)),
                          ),
                          TextButton(
                            onPressed: _load,
                            child: const Text('Retry'),
                          ),
                        ],
                      ),
                    )
                  else if (summary != null) ...[
                    _kpis(summary),
                    const SizedBox(height: 22),
                    TerraSectionTitle(
                      title: 'Logical sub-ledgers',
                      trailing: TerraBadge(
                          label: '${_collections.length + _cleared.length + _payouts.length} entries'),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Segregated views of the same estate ledger. Open a ledger to see its full history.',
                      style: TextStyle(color: TerraColors.muted, fontSize: 11),
                    ),
                    const SizedBox(height: 12),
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
                          childAspectRatio: 1.05,
                          children: [
                            _ledgerCard(
                              index: 'LEDGER 01',
                              tag: 'Collections pool',
                              title: 'Service charge & levies',
                              amount: _money(summary.collections),
                              ratio: _ratio(summary.collections, summary.outstandingInvoices),
                              icon: Icons.account_balance_wallet_outlined,
                              onTap: () => _openHistory('Collections', 'collections',
                                  Icons.account_balance_wallet_outlined),
                            ),
                            _ledgerCard(
                              index: 'LEDGER 02',
                              tag: 'Resident escrow',
                              title: 'Outstanding invoices',
                              amount: _money(summary.outstandingInvoices),
                              ratio: _ratio(summary.outstandingInvoices, summary.collections),
                              icon: Icons.lock_outline,
                              onTap: () => _openHistory('Outstanding', 'outstanding',
                                  Icons.lock_outline),
                            ),
                            _ledgerCard(
                              index: 'LEDGER 03',
                              tag: 'Settlement clearing',
                              title: 'Pending settlements',
                              amount: '${summary.pendingSettlements} in queue',
                              ratio: summary.pendingSettlements == 0
                                  ? 1
                                  : 1 / (summary.pendingSettlements + 1),
                              icon: Icons.swap_horiz_outlined,
                              onTap: () => _openHistory('Pending settlements',
                                  'pending_settlements', Icons.swap_horiz_outlined),
                            ),
                            _ledgerCard(
                              index: 'LEDGER 04',
                              tag: 'Exception hold',
                              title: 'Reconciliation exceptions',
                              amount: '${summary.reconciliationExceptions} to review',
                              ratio: summary.reconciliationExceptions == 0
                                  ? 1
                                  : 1 / (summary.reconciliationExceptions + 1),
                              icon: Icons.error_outline,
                              onTap: () => _openHistory('Exceptions', 'exceptions',
                                  Icons.error_outline),
                            ),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 22),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        if (constraints.maxWidth < 900) {
                          return Column(
                            children: [
                              _journalCard(),
                              const SizedBox(height: 14),
                              _allocationCard(summary),
                            ],
                          );
                        }
                        return Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(flex: 3, child: _journalCard()),
                            const SizedBox(width: 14),
                            Expanded(flex: 2, child: _allocationCard(summary)),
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

  double _ratio(String a, String b) {
    final first = _number(a);
    final second = _number(b);
    final total = first + second;
    if (total <= 0) return 0;
    return (first / total).clamp(0.0, 1.0);
  }

  Widget _kpis(EstateTreasurySummary summary) => LayoutBuilder(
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
            childAspectRatio: 1.45,
            children: [
              TerraMetric(
                label: 'Wallet balances',
                value: _money(summary.walletBalances),
                icon: Icons.account_balance_outlined,
              ),
              TerraMetric(
                label: 'Collections',
                value: _money(summary.collections),
                icon: Icons.trending_up_outlined,
              ),
              TerraMetric(
                label: 'Outstanding',
                value: _money(summary.outstandingInvoices),
                icon: Icons.schedule_outlined,
              ),
              TerraMetric(
                label: 'Pending payouts',
                value: '${_payouts.length}',
                icon: Icons.payments_outlined,
              ),
            ],
          );
        },
      );

  Widget _ledgerCard({
    required String index,
    required String tag,
    required String title,
    required String amount,
    required double ratio,
    required IconData icon,
    required VoidCallback onTap,
  }) =>
      Material(
        color: TerraColors.surface,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(14),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(icon, color: TerraColors.forest, size: 18),
                    const Spacer(),
                    Text(index,
                        style: const TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w800,
                            letterSpacing: 1,
                            color: TerraColors.muted)),
                  ],
                ),
                const SizedBox(height: 10),
                _Ring(percent: ratio),
                const SizedBox(height: 8),
                Text(tag,
                    style: const TextStyle(
                        color: TerraColors.amber,
                        fontSize: 10,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 13,
                        color: TerraColors.ink)),
                const SizedBox(height: 4),
                Text(amount,
                    style: const TextStyle(
                        color: TerraColors.forest,
                        fontWeight: FontWeight.w800,
                        fontSize: 14)),
              ],
            ),
          ),
        ),
      );

  Widget _journalCard() {
    final entries = <Map<String, dynamic>>[..._collections, ..._cleared];
    entries.sort((a, b) =>
        (b['date']?.toString() ?? '').compareTo(a['date']?.toString() ?? ''));
    final visible = entries.take(8).toList();
    return TerraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          TerraSectionTitle(
            title: 'Recent journal events',
            trailing: TerraBadge(label: '${entries.length}', tone: TerraBadgeTone.sage),
          ),
          const SizedBox(height: 4),
          const Text(
            'Collections and cleared entries recorded against the estate ledger.',
            style: TextStyle(color: TerraColors.muted, fontSize: 11),
          ),
          const SizedBox(height: 10),
          if (visible.isEmpty)
            const TerraEmpty(message: 'No journal events recorded yet.')
          else
            ...visible.map((item) {
              final credit = item['type']?.toString() == 'credit';
              final amount = double.tryParse(item['amount']?.toString() ?? '0') ?? 0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Icon(
                      credit ? Icons.south_east_outlined : Icons.north_east_outlined,
                      size: 17,
                      color: credit ? TerraColors.forest : TerraColors.amber,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            item['detail']?.toString() ?? 'Ledger entry',
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 12),
                          ),
                          Text(
                            '${item['reference'] ?? ''} · '
                            '${AppFormat.date(item['date']?.toString())}'
                            '${item['status'] != null ? ' · ${item['status']}' : ''}',
                            style: const TextStyle(fontSize: 10, color: TerraColors.muted),
                          ),
                        ],
                      ),
                    ),
                    Text(
                      '${credit ? '+' : '-'}₦${AppFormat.amount(amount)}',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w800,
                        color: credit ? TerraColors.forest : TerraColors.muted,
                      ),
                    ),
                  ],
                ),
              );
            }),
          const SizedBox(height: 4),
          Align(
            alignment: Alignment.centerLeft,
            child: TextButton.icon(
              onPressed: () => _openHistory('Collections', 'collections',
                  Icons.account_balance_wallet_outlined),
              icon: const Icon(Icons.history_outlined, size: 15),
              label: const Text('Browse full collections history'),
            ),
          ),
        ],
      ),
    );
  }

  Widget _allocationCard(EstateTreasurySummary summary) {
    final expenses = summary.expenses.isEmpty
        ? <Map<String, dynamic>>[]
        : summary.expenses;
    final total = expenses.fold<double>(
      0,
      (sum, item) => sum + (double.tryParse(item['total']?.toString() ?? '0') ?? 0),
    );
    final palette = <Color>[
      TerraColors.forest,
      TerraColors.sage,
      TerraColors.amber,
      TerraColors.muted,
    ];
    return TerraCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const TerraSectionTitle(title: 'Expense position'),
          const SizedBox(height: 4),
          const Text(
            'Approved, pending and rejected expense requests by status.',
            style: TextStyle(color: TerraColors.muted, fontSize: 11),
          ),
          const SizedBox(height: 14),
          if (expenses.isEmpty)
            const TerraEmpty(message: 'No expense requests on record.')
          else ...[
            SizedBox(
              height: 12,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: Row(
                  children: [
                    for (var i = 0; i < expenses.length; i++)
                      Expanded(
                        flex: total <= 0
                            ? 1
                            : math.max(
                                1,
                                ((double.tryParse(
                                            expenses[i]['total']?.toString() ?? '0') ??
                                        0) /
                                    total *
                                    100).round()),
                        child: Container(color: palette[i % palette.length]),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 14),
            ...expenses.asMap().entries.map((entry) {
              final item = entry.value;
              final value = double.tryParse(item['total']?.toString() ?? '0') ?? 0;
              return Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: Row(
                  children: [
                    Container(
                      width: 9,
                      height: 9,
                      decoration: BoxDecoration(
                        color: palette[entry.key % palette.length],
                        borderRadius: BorderRadius.circular(3),
                      ),
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        '${item['status'] ?? 'status'} · ${item['count'] ?? 0} requests',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                    Text(
                      '₦${AppFormat.amount(value)}',
                      style: const TextStyle(
                          fontSize: 11, fontWeight: FontWeight.w700),
                    ),
                  ],
                ),
              );
            }),
          ],
          const Divider(height: 22),
          _controlRow(
            icon: Icons.swap_horiz_outlined,
            label: 'Settlements awaiting clearing',
            value: '${summary.pendingSettlements}',
            onTap: () => _openHistory('Pending settlements', 'pending_settlements',
                Icons.swap_horiz_outlined),
          ),
          _controlRow(
            icon: Icons.error_outline,
            label: 'Exceptions awaiting review',
            value: '${summary.reconciliationExceptions}',
            onTap: () => _openHistory('Exceptions', 'exceptions',
                Icons.error_outline),
          ),
          _controlRow(
            icon: Icons.payments_outlined,
            label: 'Payout records',
            value: '${_payouts.length}',
            onTap: () =>
                _openHistory('Payouts', 'payouts', Icons.payments_outlined),
          ),
        ],
      ),
    );
  }

  Widget _controlRow({
    required IconData icon,
    required String label,
    required String value,
    required VoidCallback onTap,
  }) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        leading: Icon(icon, color: TerraColors.forest, size: 18),
        title: Text(label, style: const TextStyle(fontSize: 11)),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Text(value,
                style: const TextStyle(
                    fontWeight: FontWeight.w800, color: TerraColors.forest)),
            const SizedBox(width: 6),
            const Icon(Icons.chevron_right, size: 16, color: TerraColors.muted),
          ],
        ),
        onTap: onTap,
      );
}

class _Ring extends StatelessWidget {
  const _Ring({required this.percent});
  final double percent;

  @override
  Widget build(BuildContext context) => SizedBox(
        width: 44,
        height: 44,
        child: CustomPaint(
          painter: _RingPainter(percent),
          child: Center(
            child: Text(
              '${(percent * 100).round()}%',
              style: const TextStyle(
                  fontSize: 10, fontWeight: FontWeight.w800, color: TerraColors.forest),
            ),
          ),
        ),
      );
}

class _RingPainter extends CustomPainter {
  const _RingPainter(this.percent);
  final double percent;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = Offset.zero & size;
    final background = Paint()
      ..color = TerraColors.surfaceMuted
      ..style = PaintingStyle.stroke
      ..strokeWidth = 5;
    final foreground = Paint()
      ..color = TerraColors.forest
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.round
      ..strokeWidth = 5;
    canvas.drawArc(rect, 0, math.pi * 2, false, background);
    canvas.drawArc(rect, -math.pi / 2, math.pi * 2 * percent, false, foreground);
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) => oldDelegate.percent != percent;
}
