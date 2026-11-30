import 'package:flutter/material.dart';

import '../../../../core/design/terra_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/api.dart';

/// Stitch "Estate Services / Utility Vending" screen.
/// Utility purchases are recorded as estate service requests through the
/// existing API. The returned fulfilment reference is shown — no meter token
/// or credited balance is invented.
class TerraUtilityVendingPage extends StatefulWidget {
  const TerraUtilityVendingPage({
    super.key,
    required this.repository,
    required this.estateId,
    required this.estateName,
  });

  final EstateApplicationApiRepository repository;
  final String estateId;
  final String estateName;

  @override
  State<TerraUtilityVendingPage> createState() =>
      _TerraUtilityVendingPageState();
}

class _TerraUtilityVendingPageState extends State<TerraUtilityVendingPage> {
  List<EstateWalletRecord> _wallets = const [];
  List<EstateServiceRecord> _services = const [];
  List<EstateServiceOrderRecord> _orders = const [];
  String _query = '';
  String _category = 'All services';
  EstateServiceOrderRecord? _lastOrder;
  bool _loading = true;
  String? _error;

  static const _categories = [
    'All services',
    'Utilities',
    'Levies & bills',
    'Passes & permits',
  ];

  static const _utilityWords = [
    'electric',
    'power',
    'water',
    'waste',
    'airtime',
    'internet',
    'utility',
    'gas',
  ];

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
      guarded(() => widget.repository.loadMyWallets(), <EstateWalletRecord>[]),
      guarded(() => widget.repository.loadEstateServices(widget.estateId),
          <EstateServiceRecord>[]),
      guarded(() => widget.repository.loadEstateServiceOrders(widget.estateId),
          <EstateServiceOrderRecord>[]),
    ]);
    if (!mounted) return;
    setState(() {
      _wallets = results[0] as List<EstateWalletRecord>;
      _services = results[1] as List<EstateServiceRecord>;
      _orders = results[2] as List<EstateServiceOrderRecord>;
      _loading = false;
    });
  }

  List<EstateServiceRecord> get _filtered {
    return _services.where((service) {
      final text = '${service.name} ${service.category} ${service.code}'.toLowerCase();
      final matchesQuery = _query.isEmpty || text.contains(_query.toLowerCase());
      final isUtility = _utilityWords.any(text.contains);
      final matchesCategory = switch (_category) {
        'Utilities' => isUtility,
        'Levies & bills' => text.contains('levy') || text.contains('bill'),
        'Passes & permits' => text.contains('pass') || text.contains('permit'),
        _ => true,
      };
      return matchesQuery && matchesCategory;
    }).toList();
  }

  Future<void> _request(EstateServiceRecord service) async {
    setState(() => _error = null);
    try {
      final order = await widget.repository.orderEstateService(
        estateId: widget.estateId,
        serviceId: service.id,
        idempotencyKey:
            'service-${service.id}-${DateTime.now().microsecondsSinceEpoch}',
      );
      if (!mounted) return;
      setState(() => _lastOrder = order);
      await _load();
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = '$error');
    }
  }

  String _money(String? value) => '₦${AppFormat.amount(value ?? '0')}';

  @override
  Widget build(BuildContext context) {
    final wallet = _wallets.firstOrNull;
    return Theme(
      data: Theme.of(context),
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          title: const Text('Utility vending'),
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
              constraints: const BoxConstraints(maxWidth: 720),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 40),
                children: [
                  TerraLabel('ESTATE SERVICES · ${widget.estateName.toUpperCase()}'),
                  const SizedBox(height: 6),
                  const Text('Utility Vending & Services',
                      style: TextStyle(
                          fontFamily: 'Georgia',
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: TerraColors.forest)),
                  const SizedBox(height: 14),
                  TerraCard(
                    color: TerraColors.surfaceMuted,
                    child: Row(
                      children: [
                        const Icon(Icons.account_balance_wallet_outlined,
                            color: TerraColors.forest),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text('Wallet balance',
                                  style: TextStyle(
                                      fontSize: 10, color: TerraColors.muted)),
                              Text(
                                wallet == null
                                    ? 'Not provisioned'
                                    : '₦${AppFormat.amount(wallet.balance)} ${wallet.currency}',
                                style: const TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800,
                                    color: TerraColors.forest),
                              ),
                            ],
                          ),
                        ),
                        if (wallet != null)
                          TerraBadge(
                              label: wallet.accountNumber ?? wallet.status,
                              tone: TerraBadgeTone.outline),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    onChanged: (value) => setState(() => _query = value),
                    decoration: const InputDecoration(
                      hintText: 'Search services, vending, permits…',
                      prefixIcon: Icon(Icons.search_outlined),
                    ),
                  ),
                  const SizedBox(height: 12),
                  SizedBox(
                    height: 34,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: [
                        for (final category in _categories)
                          Padding(
                            padding: const EdgeInsets.only(right: 8),
                            child: ChoiceChip(
                              label: Text(category,
                                  style: const TextStyle(fontSize: 11)),
                              selected: _category == category,
                              onSelected: (_) =>
                                  setState(() => _category = category),
                            ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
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
                  if (_lastOrder != null) _orderCard(_lastOrder!),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 50),
                      child: Center(
                        child: CircularProgressIndicator(color: TerraColors.forest),
                      ),
                    )
                  else ...[
                    TerraSectionTitle(
                      title: 'Available services',
                      trailing: TerraBadge(label: '${_filtered.length}'),
                    ),
                    const SizedBox(height: 8),
                    if (_filtered.isEmpty)
                      const TerraCard(
                        child: TerraEmpty(
                            message: 'No services are offered for this estate yet.'),
                      )
                    else
                      ..._filtered.map(
                        (service) => Padding(
                          padding: const EdgeInsets.only(bottom: 10),
                          child: TerraCard(
                            child: Row(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                CircleAvatar(
                                  backgroundColor: TerraColors.surfaceMuted,
                                  child: Icon(
                                    _utilityWords.any((word) => service.name
                                        .toLowerCase()
                                        .contains(word))
                                        ? Icons.bolt_outlined
                                        : Icons.storefront_outlined,
                                    color: TerraColors.forest,
                                    size: 18,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(service.name,
                                          style: const TextStyle(
                                              fontWeight: FontWeight.w700,
                                              fontSize: 13)),
                                      const SizedBox(height: 2),
                                      Text(
                                        '${service.provider} · ${service.category} · '
                                        '${service.code}',
                                        style: const TextStyle(
                                            fontSize: 10, color: TerraColors.muted),
                                      ),
                                      const SizedBox(height: 8),
                                      Row(
                                        children: [
                                          Text(_money(service.amount),
                                              style: const TextStyle(
                                                  fontSize: 14,
                                                  fontWeight: FontWeight.w800,
                                                  color: TerraColors.forest)),
                                          const Spacer(),
                                          FilledButton(
                                            onPressed: () => _request(service),
                                            style: FilledButton.styleFrom(
                                                minimumSize: const Size(0, 34)),
                                            child: const Text('Request',
                                                style: TextStyle(fontSize: 11)),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      ),
                    const SizedBox(height: 18),
                    TerraSectionTitle(
                      title: 'Recent requests',
                      trailing: TerraBadge(label: '${_orders.length}'),
                    ),
                    const SizedBox(height: 8),
                    if (_orders.isEmpty)
                      const TerraCard(
                        child: TerraEmpty(message: 'No service requests yet.'),
                      )
                    else
                      TerraCard(
                        child: Column(
                          children: _orders.take(6).map((order) {
                            final service = _services.firstWhere(
                              (item) => item.id == order.serviceId,
                              orElse: () => const EstateServiceRecord(
                                id: '',
                                code: '',
                                name: 'Service request',
                                category: '',
                                provider: '',
                                amount: '0',
                                currency: 'NGN',
                                demo: false,
                                status: '',
                              ),
                            );
                            return ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.receipt_long_outlined,
                                  color: TerraColors.forest, size: 18),
                              title: Text(service.name,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700, fontSize: 12)),
                              subtitle: Text(
                                '${order.provider} · ${AppFormat.date(order.createdAt)}'
                                '${order.fulfilmentCode != null ? ' · ${order.fulfilmentCode}' : ''}',
                                style: const TextStyle(fontSize: 10),
                              ),
                              trailing: TerraBadge(
                                  label: order.status, tone: TerraBadgeTone.outline),
                            );
                          }).toList(),
                        ),
                      ),
                    const SizedBox(height: 12),
                    const Text(
                      'Service requests are recorded by the estate and fulfilled by '
                      'the named provider. The reference above is your proof of request.',
                      style: TextStyle(
                          fontSize: 10, color: TerraColors.muted, height: 1.5),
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

  Widget _orderCard(EstateServiceOrderRecord order) => TerraCard(
        color: TerraColors.sage,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(Icons.task_alt_outlined, color: TerraColors.forest),
                const SizedBox(width: 8),
                const Text('Request recorded',
                    style: TextStyle(
                        fontWeight: FontWeight.w800, color: TerraColors.forest)),
              ],
            ),
            const SizedBox(height: 8),
            Text(
              '${order.provider} · ${_money(order.amount)} · ${order.status}',
              style: const TextStyle(fontSize: 12),
            ),
            if (order.fulfilmentCode != null) ...[
              const SizedBox(height: 8),
              SelectableText(
                order.fulfilmentCode!,
                style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: TerraColors.forest,
                    letterSpacing: 1.5),
              ),
            ],
          ],
        ),
      );
}
