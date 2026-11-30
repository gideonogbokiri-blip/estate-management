import 'package:flutter/material.dart';

import '../../../core/design/terra_theme.dart';
import '../../../core/utils/formatters.dart';
import '../data/platform_application_repository.dart';

/// Stitch "Estate Onboarding Applications Approval Console".
/// Dossier review and statutory decisions use the existing platform API.
class TerraApprovalConsolePage extends StatefulWidget {
  const TerraApprovalConsolePage({
    super.key,
    required this.repository,
    required this.applications,
    required this.onChanged,
  });

  final PlatformApplicationApiRepository repository;
  final List<PlatformApplication> applications;
  final Future<void> Function() onChanged;

  @override
  State<TerraApprovalConsolePage> createState() =>
      _TerraApprovalConsolePageState();
}

class _TerraApprovalConsolePageState extends State<TerraApprovalConsolePage> {
  String _filter = 'All';
  int _index = 0;
  PlatformApplication? _detail;
  List<PlatformAdministratorChoice> _administrators = const [];
  bool _loadingDetail = false;
  bool _busy = false;
  String? _message;

  static const _filters = ['All', 'Submitted', 'In review', 'Approved', 'Rejected'];

  List<PlatformApplication> get _visible {
    if (_filter == 'All') return widget.applications;
    return widget.applications
        .where((item) => item.status.toLowerCase().contains(_filter.toLowerCase()))
        .toList();
  }

  Future<void> _open(PlatformApplication application) async {
    setState(() {
      _index = widget.applications.indexOf(application);
      _loadingDetail = true;
      _message = null;
    });
    try {
      final detail = await widget.repository.loadApplication(application.id);
      if (!mounted) return;
      setState(() {
        _detail = detail;
        _loadingDetail = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _detail = application;
        _loadingDetail = false;
        _message = 'The full dossier could not be loaded.';
      });
    }
  }

  Future<void> _loadAdministrators() async {
    if (_administrators.isNotEmpty) return;
    try {
      _administrators = await widget.repository.loadInitialAdministrators();
    } catch (_) {
      _administrators = const [];
    }
  }

  Future<String?> _askReason(String title, String label) => showDialog<String>(
        context: context,
        builder: (context) {
          final controller = TextEditingController();
          return AlertDialog(
            title: Text(title),
            content: TextField(
              controller: controller,
              maxLines: 3,
              decoration: InputDecoration(labelText: label),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel'),
              ),
              FilledButton(
                onPressed: () => Navigator.pop(context, controller.text.trim()),
                child: const Text('Confirm'),
              ),
            ],
          );
        },
      );

  Future<void> _decide(String action) async {
    final application = _detail;
    if (application == null) return;
    String? payload;
    if (action == 'information' || action == 'reject') {
      payload = await _askReason(
        action == 'information' ? 'Request information' : 'Reject application',
        action == 'information' ? 'What is required?' : 'Statutory ground for refusal',
      );
      if (payload == null || payload.isEmpty) return;
    }
    setState(() => _busy = true);
    try {
      switch (action) {
        case 'review':
          await widget.repository.startReview(application.id);
          break;
        case 'information':
          await widget.repository.requestInformation(application.id, payload!);
          break;
        case 'reject':
          await widget.repository.reject(application.id, payload!);
          break;
        case 'approve':
          await _loadAdministrators();
          final administratorId = await showDialog<String?>(
                context: context,
                builder: (context) => SimpleDialog(
                  title: const Text('Who should chair this estate?'),
                  children: [
                    SimpleDialogOption(
                      onPressed: () => Navigator.pop(context, null),
                      child: Text(
                        'Applicant (${application.applicantName}) — recommended',
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                    ),
                    const Divider(height: 1),
                    for (final admin in _administrators)
                      SimpleDialogOption(
                        onPressed: () => Navigator.pop(context, admin.id),
                        child: Text('${admin.displayName} · ${admin.email}'),
                      ),
                  ],
                ),
              );
          await widget.repository.approve(application.id, administratorId);
          break;
      }
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = 'Decision recorded. The audit trail has been updated.';
      });
      await widget.onChanged();
      await _open(application);
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _busy = false;
        _message = '$error';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final visible = _visible;
    final application = _detail;
    return Theme(
      data: Theme.of(context),
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          title: const Text('Approval console'),
          actions: [
            IconButton(
              tooltip: 'Refresh',
              onPressed: () async {
                await widget.onChanged();
                if (_detail != null) await _open(_detail!);
              },
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: LayoutBuilder(
            builder: (context, constraints) {
              final list = Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height: 34,
                    child: ListView(
                      scrollDirection: Axis.horizontal,
                      children: _filters
                          .map(
                            (filter) => Padding(
                              padding: const EdgeInsets.only(right: 8),
                              child: ChoiceChip(
                                label: Text(filter,
                                    style: const TextStyle(fontSize: 11)),
                                selected: _filter == filter,
                                onSelected: (_) =>
                                    setState(() => _filter = filter),
                              ),
                            ),
                          )
                          .toList(),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (visible.isEmpty)
                    const TerraCard(
                      child: TerraEmpty(message: 'No applications in this queue.'),
                    )
                  else
                    ...visible.asMap().entries.map(
                          (entry) => Padding(
                            padding: const EdgeInsets.only(bottom: 8),
                            child: Material(
                              color: entry.key == _index
                                  ? TerraColors.sage
                                  : TerraColors.surface,
                              borderRadius: BorderRadius.circular(12),
                              child: InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => _open(entry.value),
                                child: Padding(
                                  padding: const EdgeInsets.all(12),
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Row(
                                        children: [
                                          Expanded(
                                            child: Text(entry.value.estateName,
                                                style: const TextStyle(
                                                    fontWeight: FontWeight.w800,
                                                    fontSize: 13)),
                                          ),
                                          TerraBadge(
                                              label: entry.value.status,
                                              tone: TerraBadgeTone.outline),
                                        ],
                                      ),
                                      const SizedBox(height: 4),
                                      Text(
                                        '${entry.value.code} · ${entry.value.location}',
                                        style: const TextStyle(
                                            fontSize: 10,
                                            color: TerraColors.muted),
                                      ),
                                      const SizedBox(height: 8),
                                      Text(
                                        '${entry.value.documentCount} documents · '
                                        '${entry.value.pendingDocumentCount} pending · '
                                        '${AppFormat.date(entry.value.submittedAt.toIso8601String())}',
                                        style: const TextStyle(
                                            fontSize: 10,
                                            color: TerraColors.muted),
                                      ),
                                    ],
                                  ),
                                ),
                              ),
                            ),
                          ),
                        ),
                ],
              );
              final detail = application == null
                  ? const TerraCard(
                      child: TerraEmpty(
                          message: 'Select an application to review its dossier.'),
                    )
                  : _dossier(application);
              return Padding(
                padding: const EdgeInsets.fromLTRB(18, 18, 18, 36),
                child: constraints.maxWidth < 1050
                    ? ListView(
                        children: [
                          list,
                          const SizedBox(height: 14),
                          detail,
                        ],
                      )
                    : Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          SizedBox(width: 320, child: SingleChildScrollView(child: list)),
                          const SizedBox(width: 16),
                          Expanded(
                              child: SingleChildScrollView(child: detail)),
                        ],
                      ),
              );
            },
          ),
        ),
      ),
    );
  }

  Widget _dossier(PlatformApplication application) => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (_message != null)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: TerraCard(
                color: TerraColors.sage,
                child: Text(_message!,
                    style: const TextStyle(fontSize: 12)),
              ),
            ),
          if (_loadingDetail)
            const TerraCard(
              child: Padding(
                padding: EdgeInsets.symmetric(vertical: 40),
                child: Center(
                  child: CircularProgressIndicator(color: TerraColors.forest),
                ),
              ),
            )
          else ...[
            TerraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TerraSectionTitle(
                    title: application.estateName,
                    trailing: TerraBadge(
                        label: application.code, tone: TerraBadgeTone.outline),
                  ),
                  const SizedBox(height: 4),
                  Text(application.location,
                      style: const TextStyle(
                          fontSize: 11, color: TerraColors.muted)),
                  const SizedBox(height: 14),
                  Wrap(
                    spacing: 16,
                    runSpacing: 8,
                    children: [
                      TerraMetric(
                          label: 'Planned homes',
                          value: '${application.homeCount ?? 0}'),
                      TerraMetric(
                          label: 'Phases',
                          value: '${application.phaseCount ?? 0}'),
                      TerraMetric(
                          label: 'Documents',
                          value: '${application.documentCount}'),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TerraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const TerraSectionTitle(title: 'Applicant & entity'),
                  const SizedBox(height: 8),
                  _row('Applicant', application.applicantName),
                  _row('Email', application.applicantEmail),
                  _row('Relationship', application.applicantRelationship ?? '—'),
                  _row('Entity', application.managementEntityName ?? '—'),
                  _row('Registration', application.registrationNumber ?? '—'),
                  if (application.reviewMessage != null)
                    _row('Review note', application.reviewMessage!),
                ],
              ),
            ),
            const SizedBox(height: 14),
            TerraCard(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  TerraSectionTitle(
                    title: 'Statutory documentation',
                    trailing: TerraBadge(
                      label: '${application.documentCount}',
                      tone: application.pendingDocumentCount > 0
                          ? TerraBadgeTone.amber
                          : TerraBadgeTone.sage,
                    ),
                  ),
                  const SizedBox(height: 8),
                  if (application.documents.isEmpty)
                    const TerraEmpty(message: 'No documents in this dossier.')
                  else
                    ...application.documents.map(
                      (document) => ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.description_outlined,
                            color: TerraColors.forest, size: 18),
                        title: Text(document.label,
                            style: const TextStyle(
                                fontWeight: FontWeight.w700, fontSize: 12)),
                        subtitle: Text(
                          '${document.category} · ${AppFormat.date(document.uploadedAt.toIso8601String())}',
                          style: const TextStyle(fontSize: 10),
                        ),
                        trailing: TerraBadge(label: document.reviewStatus),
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
                  const TerraSectionTitle(title: 'Administrative decision'),
                  const SizedBox(height: 4),
                  const Text(
                    'Decisions are written to the immutable platform audit trail.',
                    style: TextStyle(fontSize: 11, color: TerraColors.muted),
                  ),
                  const SizedBox(height: 12),
                  Wrap(
                    spacing: 8,
                    runSpacing: 8,
                    children: [
                      FilledButton.icon(
                        onPressed: _busy ? null : () => _decide('approve'),
                        icon: const Icon(Icons.check_circle_outline),
                        label: const Text('Approve & assign chairman'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : () => _decide('review'),
                        icon: const Icon(Icons.fact_check_outlined),
                        label: const Text('Start review'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : () => _decide('information'),
                        icon: const Icon(Icons.help_outline),
                        label: const Text('Request information'),
                      ),
                      OutlinedButton.icon(
                        onPressed: _busy ? null : () => _decide('reject'),
                        icon: const Icon(Icons.block_outlined),
                        label: const Text('Reject'),
                      ),
                    ],
                  ),
                ],
              ),
            ),
          ],
        ],
      );

  Widget _row(String label, String value) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            SizedBox(
              width: 110,
              child: Text(label,
                  style: const TextStyle(
                      fontSize: 11, color: TerraColors.muted)),
            ),
            Expanded(
              child: Text(value, style: const TextStyle(fontSize: 11)),
            ),
          ],
        ),
      );
}
