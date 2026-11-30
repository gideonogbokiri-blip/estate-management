import 'package:flutter/material.dart';

import '../../../../core/design/terra_theme.dart';
import '../../../../core/utils/formatters.dart';
import '../../../../data/api.dart';

/// Stitch "Resident KYC Identity Verification" screen. Submits a real
/// verification request with explicit consent; the estate team decides it.
class TerraIdentityVerificationPage extends StatefulWidget {
  const TerraIdentityVerificationPage({
    super.key,
    required this.repository,
    required this.estateId,
    required this.estateName,
    required this.displayName,
  });

  final EstateApplicationApiRepository repository;
  final String estateId;
  final String estateName;
  final String displayName;

  @override
  State<TerraIdentityVerificationPage> createState() =>
      _TerraIdentityVerificationPageState();
}

class _TerraIdentityVerificationPageState
    extends State<TerraIdentityVerificationPage> {
  List<IdentityVerificationRecord> _records = const [];
  String _method = 'PROVIDER_TOKEN';
  final _provider = TextEditingController(text: 'NIMC');
  String _level = 'ENHANCED';
  final _reference = TextEditingController();
  bool _consent = false;
  bool _loading = true;
  bool _busy = false;
  String? _error;

  static const _methods = [
    ('PROVIDER_TOKEN', 'Identity provider token'),
    ('DOCUMENT_REVIEW', 'Document review'),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _reference.dispose();
    _provider.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      _records = await widget.repository
          .loadMyIdentityVerifications(widget.estateId);
    } catch (_) {
      _records = const [];
    }
    if (!mounted) return;
    setState(() => _loading = false);
  }

  Future<void> _submit() async {
    if (!_consent) {
      setState(() => _error = 'Consent is required before submitting.');
      return;
    }
    if (_method == 'PROVIDER_TOKEN' && _reference.text.trim().isEmpty) {
      setState(() =>
          _error = 'Enter the reference issued by your identity provider.');
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await widget.repository.submitIdentityVerification(
        estateId: widget.estateId,
        method: _method,
        provider: _provider.text.trim(),
        level: _level,
        providerReference: _reference.text.trim().isEmpty
            ? null
            : _reference.text.trim(),
        consentGiven: true,
      );
      if (!mounted) return;
      _reference.clear();
      setState(() => _busy = false);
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
    final latest = _records.firstOrNull;
    return Theme(
      data: Theme.of(context),
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          title: const Text('Identity verification'),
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
              constraints: const BoxConstraints(maxWidth: 680),
              child: ListView(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 40),
                children: [
                  TerraLabel('KYC · ${widget.estateName.toUpperCase()}'),
                  const SizedBox(height: 6),
                  const Text('Identity Verification',
                      style: TextStyle(
                          fontFamily: 'Georgia',
                          fontSize: 24,
                          fontWeight: FontWeight.w700,
                          color: TerraColors.forest)),
                  const SizedBox(height: 4),
                  Text('Account holder: ${widget.displayName}',
                      style: const TextStyle(
                          fontSize: 11, color: TerraColors.muted)),
                  const SizedBox(height: 16),
                  TerraCard(
                    color: TerraColors.surfaceMuted,
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Icon(Icons.privacy_tip_outlined,
                            color: TerraColors.forest),
                        const SizedBox(width: 10),
                        Expanded(
                          child: Text(
                            'Identity data is processed under the Nigeria Data Protection Act. '
                            'Your provider reference is stored against this estate only and '
                            'a verification decision is recorded in the audit trail.',
                            style: const TextStyle(
                                fontSize: 11,
                                color: TerraColors.muted,
                                height: 1.5),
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
                  TerraCard(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const TerraSectionTitle(title: 'Verification request'),
                        const SizedBox(height: 10),
                        const Text('Method',
                            style: TextStyle(
                                fontSize: 11, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 6),
                        ..._methods.map(
                          (option) => RadioListTile<String>(
                            contentPadding: EdgeInsets.zero,
                            value: option.$1,
                            groupValue: _method,
                            title: Text(option.$2,
                                style: const TextStyle(fontSize: 12)),
                            onChanged: (value) =>
                                setState(() => _method = value ?? _method),
                          ),
                        ),
                        const SizedBox(height: 6),
                        TextField(
                          controller: _provider,
                          decoration: const InputDecoration(
                            labelText: 'Identity provider',
                            prefixIcon: Icon(Icons.account_balance_outlined),
                            hintText: 'NIMC, BVN provider or document reviewer',
                          ),
                        ),
                        const SizedBox(height: 10),
                        TextField(
                          controller: _reference,
                          enabled: _method == 'PROVIDER_TOKEN',
                          decoration: InputDecoration(
                            labelText: _method == 'PROVIDER_TOKEN'
                                ? 'Provider verification reference'
                                : 'Reference (optional)',
                            prefixIcon: const Icon(Icons.confirmation_number_outlined),
                            hintText: _method == 'PROVIDER_TOKEN'
                                ? 'Reference issued by the provider'
                                : 'Leave blank for document review',
                          ),
                        ),
                        const SizedBox(height: 10),
                        InputDecorator(
                          decoration: const InputDecoration(
                            labelText: 'Verification level',
                            prefixIcon: Icon(Icons.verified_user_outlined),
                          ),
                          child: DropdownButtonHideUnderline(
                            child: DropdownButton<String>(
                              value: _level,
                              isExpanded: true,
                              items: const [
                                DropdownMenuItem(
                                    value: 'BASIC', child: Text('Basic')),
                                DropdownMenuItem(
                                    value: 'ENHANCED', child: Text('Enhanced')),
                              ],
                              onChanged: (value) =>
                                  setState(() => _level = value ?? _level),
                            ),
                          ),
                        ),
                        const SizedBox(height: 10),
                        CheckboxListTile(
                          contentPadding: EdgeInsets.zero,
                          value: _consent,
                          onChanged: (value) =>
                              setState(() => _consent = value ?? false),
                          title: const Text(
                            'I consent to the estate processing this identity information for verification.',
                            style: TextStyle(fontSize: 11),
                          ),
                        ),
                        const SizedBox(height: 8),
                        FilledButton.icon(
                          onPressed: _busy ? null : _submit,
                          icon: const Icon(Icons.send_outlined),
                          label: Text(_busy
                              ? 'Submitting…'
                              : 'Submit verification request'),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: 18),
                  TerraSectionTitle(
                    title: 'Verification history',
                    trailing: TerraBadge(label: '${_records.length}'),
                  ),
                  const SizedBox(height: 8),
                  if (_loading)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 40),
                      child: Center(
                        child: CircularProgressIndicator(color: TerraColors.forest),
                      ),
                    )
                  else if (_records.isEmpty)
                    const TerraCard(
                      child: TerraEmpty(
                          message: 'No verification requests submitted yet.'),
                    )
                  else
                    TerraCard(
                      child: Column(
                        children: _records.take(8).map((record) {
                          final pending = record.status.toLowerCase() == 'pending';
                          return ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: Icon(
                              record.status.toLowerCase() == 'verified'
                                  ? Icons.verified_outlined
                                  : Icons.hourglass_empty_outlined,
                              color: pending
                                  ? TerraColors.amber
                                  : TerraColors.forest,
                            ),
                            title: Text(
                              '${record.provider} · ${record.level}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w700, fontSize: 12),
                            ),
                            subtitle: Text(
                              '${record.method} · '
                              '${AppFormat.date(record.submittedAt)}'
                              '${record.decisionReason != null ? ' · ${record.decisionReason}' : ''}',
                              style: const TextStyle(fontSize: 10),
                            ),
                            trailing: TerraBadge(
                              label: record.status,
                              tone: pending
                                  ? TerraBadgeTone.amber
                                  : TerraBadgeTone.sage,
                            ),
                          );
                        }).toList(),
                      ),
                    ),
                  if (latest != null)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Text(
                        'Current status: ${latest.status}. '
                        '${latest.status.toLowerCase() == 'pending' ? 'Awaiting estate review.' : 'Decision recorded on ${AppFormat.date(latest.submittedAt)}.'}',
                        style: const TextStyle(
                            fontSize: 11, color: TerraColors.muted),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
