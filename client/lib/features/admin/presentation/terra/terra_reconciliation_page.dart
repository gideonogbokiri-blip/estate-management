import 'package:flutter/material.dart';

import '../../../../core/config/report_download.dart';
import '../../../../core/design/terra_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/api.dart';
import 'terra_treasury_history_page.dart';

/// Stitch "Bank Reconciliation & Settlement Audits" screen. Presents the
/// internal wallet ledger beside settlement records and the exception queue.
class TerraReconciliationPage extends StatefulWidget {
  const TerraReconciliationPage({
    super.key,
    required this.repository,
    required this.estateId,
    required this.estateName,
  });

  final EstateApplicationApiRepository repository;
  final String estateId;
  final String estateName;

  @override
  State<TerraReconciliationPage> createState() =>
      _TerraReconciliationPageState();
}

class _TerraReconciliationPageState extends State<TerraReconciliationPage> {
  Map<String, dynamic> _statement = const {};
  List<Map<String, dynamic>> _settlements = const [];
  List<Map<String, dynamic>> _exceptions = const [];
  EstateTreasurySummary? _treasury;
  int _auditEvents = 0;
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
      guarded(() => widget.repository.loadWalletStatement(widget.estateId),
          <String, dynamic>{}),
      guarded(() => widget.repository.loadTreasuryHistory(widget.estateId, 'cleared'),
          <Map<String, dynamic>>[]),
      guarded(() => widget.repository.loadTreasuryHistory(widget.estateId, 'exceptions'),
          <Map<String, dynamic>>[]),
      guarded(() => widget.repository.loadTreasurySummary(widget.estateId),
          null as EstateTreasurySummary?),
      guarded(() => widget.repository.loadAuditLog(widget.estateId),
          <String, dynamic>{}),
    ]);
    if (!mounted) return;
    final audit = results[4] as Map<String, dynamic>;
    setState(() {
      _statement = results[0] as Map<String, dynamic>;
      _settlements = results[1] as List<Map<String, dynamic>>;
      _exceptions = results[2] as List<Map<String, dynamic>>;
      _treasury = results[3] as EstateTreasurySummary?;
      _auditEvents = (audit['items'] as List? ?? const []).length;
      _loading = false;
    });
  }

  Future<void> _export() async {
    try {
      final csv = await widget.repository.fetchReportCsv(widget.estateId, 'ledger');
      downloadReportCsv('${widget.estateName}-ledger-audit.csv', csv);
    } catch (_) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('The stamped report could not be exported.')),
      );
    }
  }

  List<Map<String, dynamic>> get _items =>
      (_statement['items'] as List? ?? const [])
          .whereType<Map<String, dynamic>>()
          .toList();

  Map<String, dynamic> get _summary =>
      (_statement['summary'] as Map<String, dynamic>?) ?? const {};

  String _money(dynamic value) =>
      '₦${AppFormat.amount(double.tryParse(value?.toString() ?? '0') ?? 0)}';

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context),
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          title: const Text('Reconciliation & audits'),
          actions: [
            IconButton(
              tooltip: 'Export ledger',
              onPressed: _export,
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
              constraints: const BoxConstraints(maxWidth: 1220),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
                children: [
                  TerraLabel('SETTLEMENT AUDIT · ${widget.estateName.toUpperCase()}'),
                  const SizedBox(height: 6),
                  const Text('Bank Reconciliation & Settlement Audits',
                      style: TextStyle(
                          fontFamily: 'Georgia',
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: TerraColors.forest)),
                  const SizedBox(height: 6),
                  const Text(
                    'Internal wallet entries compared with recorded settlements and exceptions.',
                    style: TextStyle(
                        fontSize: 12, color: TerraColors.muted, height: 1.5),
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
                          childAspectRatio: 1.4,
                          children: [
                            TerraMetric(
                                label: 'Closing wallet balance',
                                value: _money(_summary['closing']),
                                icon: Icons.account_balance_outlined),
                            TerraMetric(
                                label: 'Credits recorded',
                                value: _money(_summary['credits']),
                                icon: Icons.south_east_outlined),
                            TerraMetric(
                                label: 'Settlement records',
                                value: '${_settlements.length}',
                                icon: Icons.receipt_long_outlined),
                            TerraMetric(
                                label: 'Exceptions',
                                value: '${_exceptions.length}',
                                icon: Icons.error_outline),
                          ],
                        );
                      },
                    ),
                    const SizedBox(height: 20),
                    LayoutBuilder(
                      builder: (context, constraints) {
                        final left = Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [_ledgerCard()],
                        );
                        final right = Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            _settlementCard(),
                            const SizedBox(height: 14),
                            _exceptionCard(),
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

  Widget _ledgerCard() => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TerraSectionTitle(
              title: 'Internal wallet ledger',
              trailing: TerraBadge(label: '${_items.length}'),
            ),
            const SizedBox(height: 4),
            Text(
              'Opening ${_money(_summary['opening'])} · '
              'Debits ${_money(_summary['debits'])} · '
              'Closing ${_money(_summary['closing'])} · '
              '$_auditEvents audit events',
              style: const TextStyle(color: TerraColors.muted, fontSize: 11),
            ),
            const SizedBox(height: 12),
            if (_items.isEmpty)
              const TerraEmpty(message: 'No wallet entries for this period.')
            else
              ..._items.take(10).map((item) {
                final signed =
                    double.tryParse(item['signedAmount']?.toString() ?? '0') ?? 0;
                final credit = signed >= 0;
                return Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        credit ? Icons.south_east_outlined : Icons.north_east_outlined,
                        size: 16,
                        color: credit ? TerraColors.forest : TerraColors.amber,
                      ),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              item['description']?.toString() ?? 'Ledger entry',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 11),
                            ),
                            Text(
                              '${item['reference'] ?? ''} · '
                              '${item['sourceType'] ?? ''} · '
                              '${AppFormat.date(item['date']?.toString())}',
                              style: const TextStyle(
                                  fontSize: 10, color: TerraColors.muted),
                            ),
                          ],
                        ),
                      ),
                      Text(
                        '${credit ? '+' : '-'}${_money(item['amount'])}',
                        style: TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: credit ? TerraColors.forest : TerraColors.muted),
                      ),
                    ],
                  ),
                );
              }),
          ],
        ),
      );

  Widget _settlementCard() => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TerraSectionTitle(
              title: 'Settlement records',
              trailing: TerraBadge(label: '${_settlements.length}'),
            ),
            const SizedBox(height: 10),
            if (_settlements.isEmpty)
              const TerraEmpty(message: 'No cleared settlements recorded.')
            else
              ..._settlements.take(6).map((item) => Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.check_circle_outline,
                            size: 16, color: TerraColors.forest),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(item['detail']?.toString() ?? 'Settlement',
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700, fontSize: 11)),
                              Text(
                                '${item['reference'] ?? ''} · '
                                '${AppFormat.date(item['date']?.toString())}',
                                style: const TextStyle(
                                    fontSize: 10, color: TerraColors.muted),
                              ),
                            ],
                          ),
                        ),
                        Text(_money(item['amount']),
                            style: const TextStyle(
                                fontSize: 11, fontWeight: FontWeight.w700)),
                      ],
                    ),
                  )),
          ],
        ),
      );

  Widget _exceptionCard() => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TerraSectionTitle(
              title: 'Exception resolution drawer',
              trailing: TerraBadge(
                label: '${_exceptions.length}',
                tone: _exceptions.isEmpty
                    ? TerraBadgeTone.sage
                    : TerraBadgeTone.amber,
              ),
            ),
            const SizedBox(height: 10),
            if (_exceptions.isEmpty)
              const TerraEmpty(message: 'No reconciliation exceptions are open.')
            else ...[
              ..._exceptions.take(5).map(
                    (item) => Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.error_outline,
                              size: 16, color: TerraColors.amber),
                          const SizedBox(width: 8),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(item['detail']?.toString() ?? 'Exception',
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w700, fontSize: 11)),
                                Text(
                                  '${item['reference'] ?? ''} · '
                                  '${_money(item['amount'])}',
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
              TextButton.icon(
                onPressed: () {
                  Navigator.of(context).push(MaterialPageRoute(
                    builder: (_) => TerraTreasuryHistoryPage(
                      repository: widget.repository,
                      estateId: widget.estateId,
                      title: 'Exceptions',
                      kind: 'exceptions',
                      icon: Icons.error_outline,
                    ),
                  ));
                },
                icon: const Icon(Icons.open_in_new_outlined, size: 14),
                label: const Text('Open exception history'),
              ),
            ],
            const SizedBox(height: 6),
            Text(
              'Settlement queue: ${_treasury?.pendingSettlements ?? 0} · '
              'Reconciliation exceptions: ${_treasury?.reconciliationExceptions ?? 0}',
              style: const TextStyle(fontSize: 10, color: TerraColors.muted),
            ),
          ],
        ),
      );
}
