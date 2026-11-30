import 'package:flutter/material.dart';

import '../../../../core/design/terra_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/api.dart';

/// Add-money page. Creates a real, idempotent funding intent and displays the
/// dedicated account details returned by the estate service. The test
/// settlement action is explicitly labelled so simulated money is never
/// presented as a real bank payment.
class TerraFundingPage extends StatefulWidget {
  const TerraFundingPage({
    super.key,
    required this.repository,
    required this.estateId,
    required this.estateName,
    required this.walletLabel,
    required this.balance,
  });

  final EstateApplicationApiRepository repository;
  final String estateId;
  final String estateName;
  final String walletLabel;
  final String balance;

  @override
  State<TerraFundingPage> createState() => _TerraFundingPageState();
}

class _TerraFundingPageState extends State<TerraFundingPage> {
  final _amount = TextEditingController(text: '50000.00');
  Map<String, dynamic>? _intent;
  bool _busy = false;
  bool _settling = false;
  String? _error;
  String? _notice;

  @override
  void dispose() {
    _amount.dispose();
    super.dispose();
  }

  Future<void> _requestIntent() async {
    final raw = _amount.text.trim();
    final amount = double.tryParse(raw);
    if (amount == null || amount <= 0) {
      setState(() => _error = 'Enter an amount greater than zero.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
      _notice = null;
    });
    try {
      final intent = await widget.repository.createWalletFundingIntent(
        estateId: widget.estateId,
        amount: amount.toStringAsFixed(2),
        idempotencyKey: 'fund-${DateTime.now().microsecondsSinceEpoch}',
      );
      if (!mounted) return;
      setState(() {
        _intent = intent;
        _busy = false;
        _notice = 'Funding request created. Pay into the account below using the reference.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _busy = false;
      });
    }
  }

  Future<void> _testSettlement() async {
    final intent = _intent;
    if (intent == null) return;
    setState(() {
      _settling = true;
      _error = null;
    });
    try {
      await widget.repository
          .creditDemoWallet(intent['id']?.toString() ?? '');
      if (!mounted) return;
      setState(() {
        _settling = false;
        _notice = 'Test settlement recorded. Wallet balance updated.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _settling = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Theme(
      data: Theme.of(context),
      child: Scaffold(
        backgroundColor: scheme.surface,
        appBar: AppBar(title: const Text('Add money')),
        body: SafeArea(
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 640),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
                children: [
                  TerraLabel('WALLET · ${widget.estateName.toUpperCase()}'),
                  const SizedBox(height: 6),
                  Text(
                    'Add Money',
                    style: TextStyle(
                        fontFamily: 'Georgia',
                        fontSize: 24,
                        fontWeight: FontWeight.w700,
                        color: scheme.onSurface),
                  ),
                  const SizedBox(height: 4),
                  Text('${widget.walletLabel} · Current balance ${widget.balance}',
                      style: TextStyle(
                          fontSize: 11,
                          color: scheme.onSurface.withValues(alpha: .6))),
                  const SizedBox(height: 18),
                  TerraCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const TerraSectionTitle(title: 'Amount to add'),
                        const SizedBox(height: 12),
                        TextField(
                          controller: _amount,
                          keyboardType:
                              const TextInputType.numberWithOptions(decimal: true),
                          decoration: const InputDecoration(
                            labelText: 'Amount (NGN)',
                            prefixIcon: Icon(Icons.currency_exchange_outlined),
                            prefixText: '₦ ',
                          ),
                        ),
                        const SizedBox(height: 12),
                        Wrap(
                          spacing: 8,
                          children: [
                            for (final value in ['10000.00', '50000.00', '100000.00'])
                              ActionChip(
                                label: Text('₦${AppFormat.amount(value)}',
                                    style: const TextStyle(fontSize: 11)),
                                onPressed: () => setState(() => _amount.text = value),
                              ),
                          ],
                        ),
                        const SizedBox(height: 16),
                        FilledButton.icon(
                          onPressed: _busy ? null : _requestIntent,
                          icon: const Icon(Icons.request_quote_outlined),
                          label: Text(_busy
                              ? 'Creating request…'
                              : 'Create funding request'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 14),
                  if (_error != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TerraCard(
                        color: scheme.errorContainer,
                        child: Text(_error!,
                            style: TextStyle(color: scheme.onErrorContainer, fontSize: 12)),
                      ),
                    ),
                  if (_notice != null)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: TerraCard(
                        color: scheme.primaryContainer,
                        child: Text(_notice!,
                            style:
                                TextStyle(color: scheme.onPrimaryContainer, fontSize: 12)),
                      ),
                    ),
                  if (_intent != null) ...[
                    TerraCard(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const TerraSectionTitle(title: 'Payment details'),
                          const SizedBox(height: 10),
                          _detail('Amount',
                              '₦${AppFormat.amount(_intent!['amount']?.toString())}'),
                          _detail('Account number',
                              _intent!['accountNumber']?.toString() ?? '—'),
                          _detail('Bank',
                              _intent!['bankName']?.toString() ?? '—'),
                          _detail('Account name',
                              _intent!['accountName']?.toString() ?? '—'),
                          _detail('Reference',
                              _intent!['providerReference']?.toString() ?? '—'),
                          const SizedBox(height: 8),
                          SelectableText(
                            _intent!['providerReference']?.toString() ?? '',
                            style: TextStyle(
                                fontWeight: FontWeight.w800,
                                color: scheme.primary),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),
                    TerraCard(
                      color: scheme.surfaceContainerHighest,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const TerraSectionTitle(title: 'Before Paystack is live'),
                          const SizedBox(height: 6),
                          Text(
                            'Payments sent to the account above are reconciled automatically. '
                            'Until the payment provider is connected, use the test settlement '
                            'below to simulate arrival of funds. This is not a real bank payment.',
                            style: TextStyle(
                                fontSize: 11,
                                color: scheme.onSurface.withValues(alpha: .7),
                                height: 1.5),
                          ),
                          const SizedBox(height: 12),
                          OutlinedButton.icon(
                            onPressed: _settling ? null : _testSettlement,
                            icon: const Icon(Icons.science_outlined),
                            label: Text(_settling
                                ? 'Recording test settlement…'
                                : 'Record test settlement'),
                          ),
                        ],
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

  Widget _detail(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
                width: 110,
                child: Text(label,
                    style: TextStyle(
                        fontSize: 11,
                        color: Theme.of(context).colorScheme.onSurface.withValues(alpha: .6)))),
            Expanded(
                child: Text(value,
                    style: const TextStyle(
                        fontSize: 12, fontWeight: FontWeight.w700))),
          ],
        ),
      );
}
