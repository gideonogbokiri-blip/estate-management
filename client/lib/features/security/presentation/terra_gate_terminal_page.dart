import 'package:flutter/material.dart';

import '../../../core/design/app_theme.dart';
import '../../../core/design/terra_theme.dart';
import '../../../core/utils/formatters.dart';
import '../data/security_repository.dart';

/// Terra-style security gate terminal with four panels:
/// Terminal, Manifest, Override and Patrol Log.
class TerraGateTerminalPage extends StatefulWidget {
  const TerraGateTerminalPage({super.key, required this.repository});
  final SecurityRepository repository;

  @override
  State<TerraGateTerminalPage> createState() => _TerraGateTerminalPageState();
}

class _TerraGateTerminalPageState extends State<TerraGateTerminalPage> {
  int _tab = 0;
  late Future<SecurityGateContext?> _gate;
  late Future<List<SecurityExpectedVisitor>> _expected;
  late Future<List<SecurityCurrentVisitor>> _current;
  late Future<List<SecurityAccessEvent>> _events;
  late Future<List<SecurityIncidentReport>> _reports;
  final _pin = <String>[];
  SecurityCheckedInVisitor? _lastAdmission;
  String? _message;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  void _refresh() {
    _gate = widget.repository.loadAssignedGate();
    _expected = _gate.then((gate) async {
      if (gate == null) return const <SecurityExpectedVisitor>[];
      try {
        return await widget.repository.loadExpectedVisitors();
      } catch (_) {
        return const <SecurityExpectedVisitor>[];
      }
    });
    _current = _gate.then((gate) async {
      if (gate == null) return const <SecurityCurrentVisitor>[];
      try {
        return await widget.repository.loadCurrentVisitors();
      } catch (_) {
        return const <SecurityCurrentVisitor>[];
      }
    });
    _events = _gate.then((gate) async {
      if (gate == null) return const <SecurityAccessEvent>[];
      try {
        return await widget.repository.loadAccessEvents();
      } catch (_) {
        return const <SecurityAccessEvent>[];
      }
    });
    _reports = _gate.then((gate) async {
      if (gate == null) return const <SecurityIncidentReport>[];
      try {
        return await widget.repository.loadMyIncidentReports();
      } catch (_) {
        return const <SecurityIncidentReport>[];
      }
    });
    if (mounted) setState(() {});
  }

  void _pinPress(String key) {
    if (key == 'CLR') {
      setState(() => _pin.clear());
      return;
    }
    if (key == 'OK') {
      if (_pin.length != 6) {
        setState(() => _message = 'Enter all 6 digits.');
        return;
      }
      _checkIn(_pin.join());
      return;
    }
    if (_pin.length >= 6) return;
    setState(() {
      _pin.add(key);
      _message = null;
    });
  }

  Future<void> _checkIn(String credential) async {
    try {
      final visitor = await widget.repository.checkInVisitor(credential);
      if (!mounted) return;
      setState(() {
        _lastAdmission = visitor;
        _pin.clear();
        _message = 'Access granted · barrier cycle ready.';
      });
      _refresh();
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'Passcode could not be verified.');
    }
  }

  Future<void> _manualAdmission() async {
    final name = TextEditingController();
    final property = TextEditingController();
    final reason = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Manual admission'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: name, decoration: const InputDecoration(labelText: 'Visitor name')),
              const SizedBox(height: 10),
              TextField(controller: property, decoration: const InputDecoration(labelText: 'Property reference')),
              const SizedBox(height: 10),
              TextField(controller: reason, decoration: const InputDecoration(labelText: 'Reason')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Admit')),
        ],
      ),
    );
    if (saved != true) return;
    try {
      await widget.repository.createManualAdmission(
        visitorName: name.text.trim(),
        propertyReference: property.text.trim(),
        reason: reason.text.trim(),
      );
      if (!mounted) return;
      setState(() => _message = 'Manual admission recorded.');
      _refresh();
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'Manual admission could not be recorded.');
    }
  }

  Future<void> _reportIncident() async {
    final category = TextEditingController(text: 'security');
    final description = TextEditingController();
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Log incident'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(controller: category, decoration: const InputDecoration(labelText: 'Category')),
              const SizedBox(height: 10),
              TextField(controller: description, maxLines: 3,
                  decoration: const InputDecoration(labelText: 'Description')),
            ],
          ),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(context, false), child: const Text('Cancel')),
          FilledButton(onPressed: () => Navigator.pop(context, true), child: const Text('Submit')),
        ],
      ),
    );
    if (saved != true) return;
    try {
      await widget.repository.createIncidentReport(
        category: category.text.trim(),
        description: description.text.trim(),
        priority: 'normal',
        location: 'Gate 01',
        observedAt: DateTime.now(),
      );
      if (!mounted) return;
      setState(() => _message = 'Incident logged.');
      _refresh();
    } catch (_) {
      if (!mounted) return;
      setState(() => _message = 'Incident could not be logged.');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Theme(
      data: Theme.of(context),
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          title: const Text('Security Gate 01'),
          actions: [
            const ThemeToggleButton(),
            IconButton(
              tooltip: 'Refresh',
              onPressed: _refresh,
              icon: const Icon(Icons.refresh_rounded),
            ),
          ],
        ),
        body: SafeArea(
          child: Column(
            children: [
              Expanded(
                child: FutureBuilder<SecurityGateContext?>(
                  future: _gate,
                  builder: (context, snapshot) {
                    final gate = snapshot.data;
                    return ListView(
                      padding: const EdgeInsets.fromLTRB(20, 20, 20, 24),
                      children: [
                        TerraSectionTitle(
                          title: _tabTitles[_tab],
                          trailing: TerraBadge(
                            label: gate == null ? 'NO GATE' : 'GATE ACTIVE',
                            tone: gate == null ? TerraBadgeTone.danger : TerraBadgeTone.sage,
                          ),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          gate == null
                              ? 'No active gate assignment.'
                              : '${gate.estateName} · ${gate.gateName} · ${gate.shiftLabel}',
                          style: const TextStyle(
                              color: TerraColors.muted, fontSize: 12),
                        ),
                        const SizedBox(height: 16),
                        if (_message != null)
                          Padding(
                            padding: const EdgeInsets.only(bottom: 12),
                            child: TerraCard(
                              color: TerraColors.sage,
                              child: Text(
                                _message!,
                                style: const TextStyle(
                                    color: TerraColors.forest, fontSize: 12),
                              ),
                            ),
                          ),
                        switch (_tab) {
                          0 => _terminal(),
                          1 => _manifest(),
                          2 => _override(),
                          _ => _patrolLog(),
                        },
                      ],
                    );
                  },
                ),
              ),
              _bottomNav(),
            ],
          ),
        ),
      ),
    );
  }

  static const _tabTitles = ['Terminal', 'Manifest', 'Override', 'Patrol Log'];

  Widget _bottomNav() => BottomNavigationBar(
        currentIndex: _tab,
        onTap: (index) => setState(() => _tab = index),
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.qr_code_scanner_outlined), label: 'Terminal'),
          BottomNavigationBarItem(icon: Icon(Icons.people_outline), label: 'Manifest'),
          BottomNavigationBarItem(icon: Icon(Icons.lock_outline), label: 'Override'),
          BottomNavigationBarItem(icon: Icon(Icons.description_outlined), label: 'Patrol Log'),
        ],
      );

  Widget _terminal() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TerraCard(
            child: Column(
              children: [
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 26),
                  decoration: BoxDecoration(
                    color: TerraColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: const Column(
                    children: [
                      Icon(Icons.qr_code_scanner_outlined,
                          size: 52, color: TerraColors.forest),
                      SizedBox(height: 12),
                      Text('Align Visitor QR',
                          style: TextStyle(
                              fontWeight: FontWeight.w700, fontSize: 15)),
                      Text('or tap resident NFC tag',
                          style: TextStyle(
                              color: TerraColors.muted, fontSize: 11)),
                      SizedBox(height: 10),
                      TerraBadge(label: 'Sensor beam armed · Ready'),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),
          FutureBuilder<List<SecurityExpectedVisitor>>(
            future: _expected,
            builder: (context, snapshot) {
              final expected = snapshot.data ?? const <SecurityExpectedVisitor>[];
              final current = _lastAdmission;
              return TerraCard(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const TerraSectionTitle(title: 'Access decision'),
                    const SizedBox(height: 8),
                    if (current != null) ...[
                      ListTile(
                        contentPadding: EdgeInsets.zero,
                        leading: const CircleAvatar(
                          backgroundColor: TerraColors.sage,
                          child: Icon(Icons.check, color: TerraColors.forest),
                        ),
                        title: Text(current.visitorName,
                            style: const TextStyle(fontWeight: FontWeight.w700)),
                        subtitle: Text(
                          '${current.propertyLabel} · Host: ${current.hostName}',
                          style: const TextStyle(fontSize: 11),
                        ),
                      ),
                      const SizedBox(height: 8),
                      FilledButton.icon(
                        onPressed: () => setState(() =>
                            _message = 'Barrier cycle triggered (demo).'),
                        icon: const Icon(Icons.lock_open_outlined),
                        label: const Text('Trigger barrier cycle'),
                      ),
                    ] else if (expected.isEmpty)
                      const TerraEmpty(
                          message: 'No expected visitors for this gate yet.')
                    else
                      ...expected.take(3).map(
                            (visitor) => ListTile(
                              contentPadding: EdgeInsets.zero,
                              leading: const Icon(Icons.person_outline,
                                  color: TerraColors.forest),
                              title: Text(visitor.visitorName,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w700)),
                              subtitle: Text(
                                '${visitor.propertyLabel} · ${visitor.validUntilLabel}',
                                style: const TextStyle(fontSize: 11),
                              ),
                            ),
                          ),
                  ],
                ),
              );
            },
          ),
          const SizedBox(height: 14),
          Wrap(
            spacing: 8,
            children: [
              OutlinedButton.icon(
                onPressed: () => setState(() => _tab = 2),
                icon: const Icon(Icons.dialpad_outlined, size: 16),
                label: const Text('PIN override'),
              ),
              OutlinedButton.icon(
                onPressed: _manualAdmission,
                icon: const Icon(Icons.how_to_reg_outlined, size: 16),
                label: const Text('Manual admission'),
              ),
              OutlinedButton.icon(
                onPressed: _reportIncident,
                icon: const Icon(Icons.report_problem_outlined, size: 16),
                label: const Text('Emergency hold'),
              ),
            ],
          ),
        ],
      );

  Widget _manifest() => FutureBuilder<List<SecurityCurrentVisitor>>(
        future: _current,
        builder: (context, snapshot) {
          final current = snapshot.data ?? const <SecurityCurrentVisitor>[];
          return TerraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TerraSectionTitle(
                  title: 'Currently on premises',
                  trailing: TerraBadge(label: '${current.length}'),
                ),
                const SizedBox(height: 8),
                if (current.isEmpty)
                  const TerraEmpty(message: 'No visitors are checked in.')
                else
                  ...current.map(
                    (visitor) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.people_outline,
                          color: TerraColors.forest),
                      title: Text(visitor.visitorName,
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        '${visitor.propertyLabel} · ${visitor.checkedInLabel}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
              ],
            ),
          );
        },
      );

  Widget _override() => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TerraSectionTitle(title: 'Turnstile PIN override'),
            const SizedBox(height: 4),
            const Text(
              'Enter the 6-digit guest access passcode.',
              style: TextStyle(color: TerraColors.muted, fontSize: 12),
            ),
            const SizedBox(height: 16),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: List.generate(
                6,
                (index) => Container(
                  width: 34,
                  height: 40,
                  margin: const EdgeInsets.symmetric(horizontal: 3),
                  alignment: Alignment.center,
                  decoration: BoxDecoration(
                    color: TerraColors.surfaceMuted,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    index < _pin.length ? '•' : '',
                    style: const TextStyle(fontSize: 20, color: TerraColors.forest),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),
            GridView.count(
              crossAxisCount: 3,
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              childAspectRatio: 1.7,
              children: [
                ...List.generate(
                  9,
                  (index) => OutlinedButton(
                    onPressed: () => _pinPress('${index + 1}'),
                    child: Text('${index + 1}'),
                  ),
                ),
                OutlinedButton(onPressed: () => _pinPress('CLR'), child: const Text('CLR')),
                OutlinedButton(onPressed: () => _pinPress('0'), child: const Text('0')),
                FilledButton(onPressed: () => _pinPress('OK'), child: const Text('OK')),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _manualAdmission,
              icon: const Icon(Icons.how_to_reg_outlined),
              label: const Text('Manual admission'),
            ),
          ],
        ),
      );

  Widget _patrolLog() => FutureBuilder<List<SecurityIncidentReport>>(
        future: _reports,
        builder: (context, snapshot) {
          final reports = snapshot.data ?? const <SecurityIncidentReport>[];
          return TerraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                TerraSectionTitle(
                  title: 'Incident / patrol log',
                  trailing: TerraBadge(label: '${reports.length}'),
                ),
                const SizedBox(height: 8),
                if (reports.isEmpty)
                  const TerraEmpty(message: 'No incidents logged on this shift.')
                else
                  ...reports.map(
                    (report) => ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.report_problem_outlined,
                          color: TerraColors.amber),
                      title: Text('${report.reference} · ${report.category}',
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      subtitle: Text(
                        '${report.description} · ${report.status} · '
                        '${AppFormat.date(report.observedAt.toIso8601String())}',
                        style: const TextStyle(fontSize: 11),
                      ),
                    ),
                  ),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: _reportIncident,
                  icon: const Icon(Icons.add),
                  label: const Text('Log incident'),
                ),
              ],
            ),
          );
        },
      );
}
