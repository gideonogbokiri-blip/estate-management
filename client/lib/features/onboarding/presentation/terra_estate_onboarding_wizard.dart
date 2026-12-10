import 'dart:math';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';

import '../../../core/config/gps_capture.dart';
import '../../../core/design/app_theme.dart';
import '../../../core/design/terra_theme.dart';
import '../../../core/navigation/auth_redirect.dart';
import '../../../data/api.dart';

/// Stitch "Estate Registration Onboarding Wizard" — four guided sections that
/// save to the real application draft and submit for platform review.
class TerraEstateOnboardingWizard extends StatefulWidget {
  const TerraEstateOnboardingWizard({
    super.key,
    required this.repository,
    required this.onSignOut,
  });

  final EstateApplicationApiRepository repository;
  final VoidCallback onSignOut;

  @override
  State<TerraEstateOnboardingWizard> createState() =>
      _TerraEstateOnboardingWizardState();
}

class _TerraEstateOnboardingWizardState
    extends State<TerraEstateOnboardingWizard> {
  final _formKey = GlobalKey<FormState>();
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _state = TextEditingController();
  final _lga = TextEditingController();
  final _contactName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _management = TextEditingController();
  final _registration = TextEditingController();
  final _homeCount = TextEditingController();
  final _phaseCount = TextEditingController();
  final _structure = TextEditingController();

  String _type = 'Gated community';
  String _relationship = 'Estate owner';
  String _documentCategory = 'management_authorization';
  EstateApplicationDraft? _draft;
  List<EstateApplicationDocumentRecord> _documents = const [];
  int _step = 0;
  bool _loading = true;
  bool _busy = false;
  bool _uploading = false;
  bool _capturingGps = false;
  String? _error;
  String? _notice;
  double? _latitude;
  double? _longitude;
  double? _accuracyMeters;
  String? _gpsMessage;

  static const _types = [
    'Gated community',
    'Residential estate',
    'Mixed-use development',
    'Commercial property',
  ];
  static const _relationships = [
    'Estate owner',
    'Facility manager',
    'Resident association',
    'Developer representative',
  ];
  static const _categories = {
    'management_authorization': 'Management authorization',
    'business_registration': 'Business registration',
    'ownership_proof': 'Ownership proof',
    'address_proof': 'Address proof',
    'other': 'Other supporting document',
  };
  static const _steps = [
    ('Identity & Location', Icons.domain_outlined),
    ('Physical Hierarchy', Icons.apartment_outlined),
    ('Governance & Vault', Icons.lock_outline),
    ('Platform Review', Icons.fact_check_outlined),
  ];

  @override
  void initState() {
    super.initState();
    _restore();
  }

  @override
  void dispose() {
    for (final controller in [
      _name,
      _address,
      _state,
      _lga,
      _contactName,
      _email,
      _phone,
      _management,
      _registration,
      _homeCount,
      _phaseCount,
      _structure,
    ]) {
      controller.dispose();
    }
    super.dispose();
  }

  Future<void> _restore() async {
    setState(() => _loading = true);
    try {
      final account = await widget.repository.restoreSession();
      if (account == null) {
        if (mounted) goToSingleSignIn();
        return;
      }
      _draft = await widget.repository.loadMyDraft();
      _documents = await widget.repository.loadMyApplicationDocuments();
      // Prefill contact details from the signed-in account.
      _contactName.text = _contactName.text.isEmpty
          ? account.displayName
          : _contactName.text;
      _email.text = _email.text.isEmpty ? account.email : _email.text;
      final draft = _draft;
      if (draft != null) {
        _name.text = draft.proposedName;
        _address.text = draft.address;
        _state.text = draft.state;
        _lga.text = draft.lga;
        _contactName.text = draft.applicantContactName;
        _email.text = draft.applicantContactEmail;
        _phone.text = draft.applicantContactPhone;
        _management.text = draft.managementEntityName;
        _registration.text = draft.registrationNumber;
        _homeCount.text = draft.homeCount;
        _phaseCount.text = draft.phaseCount;
        _structure.text = draft.structureSummary;
        _latitude = draft.latitude;
        _longitude = draft.longitude;
        if (_types.contains(draft.estateType)) _type = draft.estateType;
        if (_relationships.contains(draft.applicantRelationship)) {
          _relationship = draft.applicantRelationship;
        }
      }
    } catch (error) {
      _error = '$error';
    }
    if (!mounted) return;
    setState(() => _loading = false);
  }

  bool get _editable {
    final status = _draft?.status.toLowerCase() ?? 'draft';
    return status == 'draft' || status == 'more_information_required';
  }

  EstateApplicationDraft _collectDraft() => EstateApplicationDraft(
        reference: _draft?.reference ?? '',
        proposedName: _name.text.trim(),
        estateType: _type,
        address: _address.text.trim(),
        state: _state.text.trim(),
        lga: _lga.text.trim(),
        applicantRelationship: _relationship,
        applicantContactName: _contactName.text.trim(),
        applicantContactEmail: _email.text.trim(),
        applicantContactPhone: _phone.text.trim(),
        managementEntityName: _management.text.trim(),
        registrationNumber: _registration.text.trim(),
        homeCount: _homeCount.text.trim(),
        phaseCount: _phaseCount.text.trim(),
        structureSummary: _structure.text.trim(),
        updatedAt: DateTime.now(),
        latitude: _latitude,
        longitude: _longitude,
      );

  Future<void> _captureGps() async {
    if (!_editable) return;
    setState(() {
      _capturingGps = true;
      _gpsMessage = null;
    });
    try {
      final pos = await captureCurrentLocation();
      if (!mounted) return;
      setState(() {
        _latitude = pos.latitude;
        _longitude = pos.longitude;
        _accuracyMeters = pos.accuracyMeters;
        _gpsMessage = 'GPS location captured.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() => _gpsMessage = 'Could not capture GPS location: $error');
    } finally {
      if (mounted) setState(() => _capturingGps = false);
    }
  }

  Future<void> _saveDraft() async {
    if (!_editable) return;
    try {
      _draft = await widget.repository.saveMyDraft(_collectDraft());
      if (!mounted) return;
      setState(() => _notice = 'Draft saved.');
    } catch (error) {
      if (!mounted) return;
      setState(() => _error = '$error');
    }
  }

  Future<void> _continue() async {
    if (!_formKey.currentState!.validate()) return;
    await _saveDraft();
    if (!mounted) return;
    setState(() {
      _step = (_step + 1).clamp(0, 3);
      _error = null;
    });
  }

  String? _validateAll() {
    if (_name.text.trim().isEmpty) return 'Enter the estate name.';
    if (_address.text.trim().isEmpty) return 'Enter the estate address.';
    if (_state.text.trim().isEmpty) return 'Enter the state.';
    if (_lga.text.trim().isEmpty) return 'Enter the local government area.';
    if (_contactName.text.trim().isEmpty) return 'Enter the applicant name.';
    if (!_email.text.contains('@')) return 'Enter a valid applicant email.';
    if (_phone.text.trim().isEmpty) return 'Enter the applicant phone number.';
    if (_management.text.trim().isEmpty) return 'Enter the operating legal entity.';
    if (_homeCount.text.trim().isEmpty) return 'Enter the number of planned homes.';
    return null;
  }

  Future<void> _submit() async {
    final problem = _validateAll();
    if (problem != null) {
      setState(() => _error = problem);
      return;
    }
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      _draft = await widget.repository.saveMyDraft(_collectDraft());
      await widget.repository.submitMyApplication();
      if (!mounted) return;
      setState(() {
        _busy = false;
        _notice = 'Application submitted for platform review.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _busy = false;
      });
    }
  }

  Future<void> _uploadDocument() async {
    setState(() {
      _error = null;
      _notice = null;
    });
    try {
      final selection = await FilePicker.pickFile(
        type: FileType.custom,
        allowedExtensions: const ['pdf', 'jpg', 'jpeg', 'png'],
      );
      if (selection == null) return;
      final length = await selection.length();
      if (length == null || length <= 0 || length > 10 * 1024 * 1024) {
        setState(() => _error = 'Choose a file up to 10 MB.');
        return;
      }
      setState(() => _uploading = true);
      _draft = await widget.repository.saveMyDraft(_collectDraft());
      final bytes = await selection.readAsBytes();
      final document = await widget.repository.uploadMyApplicationDocument(
        category: _documentCategory,
        fileName: selection.name,
        bytes: bytes,
        idempotencyKey: List<int>.generate(
          24,
          (_) => Random.secure().nextInt(256),
        ).map((value) => value.toRadixString(16).padLeft(2, '0')).join(),
      );
      if (!mounted) return;
      setState(() {
        _documents = [..._documents, document];
        _uploading = false;
        _notice = 'Document added to the verification vault.';
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = '$error';
        _uploading = false;
      });
    }
  }

  Future<void> _download(EstateApplicationDocumentRecord document) async {
    try {
      final bytes =
          await widget.repository.downloadMyApplicationDocument(document.id);
      await FilePicker.saveFile(
          fileName: document.displayName ?? 'document', bytes: bytes);
    } catch (_) {
      if (!mounted) return;
      setState(() => _error = 'The document could not be downloaded.');
    }
  }

  int get _completeness {
    var done = 0;
    if (_name.text.trim().isNotEmpty &&
        _address.text.trim().isNotEmpty &&
        _state.text.trim().isNotEmpty) done++;
    if (_contactName.text.trim().isNotEmpty &&
        _email.text.trim().isNotEmpty) done++;
    if (_homeCount.text.trim().isNotEmpty &&
        _structure.text.trim().isNotEmpty) done++;
    if (_documents.isNotEmpty) done++;
    return done;
  }

  @override
  Widget build(BuildContext context) {
    final status = _draft?.status ?? 'Draft';
    return Theme(
      data: Theme.of(context),
      child: Scaffold(
        backgroundColor: Theme.of(context).colorScheme.surface,
        appBar: AppBar(
          title: const Text('Estate application'),
          actions: [
            const ThemeToggleButton(),
            IconButton(
              tooltip: 'Sign out',
              onPressed: widget.onSignOut,
              icon: const Icon(Icons.logout_outlined),
            ),
          ],
        ),
        body: SafeArea(
          child: _loading
              ? const Center(
                  child: CircularProgressIndicator(color: TerraColors.forest))
              : LayoutBuilder(
                  builder: (context, constraints) {
                    final wide = constraints.maxWidth >= 1100;
                    final body = Form(
                      key: _formKey,
                      child: ListView(
                        padding: const EdgeInsets.fromLTRB(20, 20, 20, 40),
                        children: [
                          TerraLabel(
                              'APPLICATION ${_draft?.reference.isNotEmpty == true ? _draft!.reference : 'DRAFT'} · $status'),
                          const SizedBox(height: 6),
                          Text(
                            'Estate Application${_name.text.trim().isEmpty ? '' : ': ${_name.text.trim()}'}',
                            style: const TextStyle(
                                fontFamily: 'Georgia',
                                fontSize: 24,
                                fontWeight: FontWeight.w700,
                                color: TerraColors.forest),
                          ),
                          const SizedBox(height: 14),
                          _stepIndicator(),
                          const SizedBox(height: 20),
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
                          if (_notice != null)
                            Padding(
                              padding: const EdgeInsets.only(bottom: 12),
                              child: TerraCard(
                                color: TerraColors.sage,
                                child: Text(_notice!,
                                    style: const TextStyle(
                                        fontSize: 12, color: TerraColors.forest)),
                              ),
                            ),
                          _stepContent(),
                          const SizedBox(height: 18),
                          _actions(),
                        ],
                      ),
                    );
                    if (!wide) {
                      return SingleChildScrollView(
                        child: Column(
                          children: [
                            body,
                            Padding(
                              padding: const EdgeInsets.fromLTRB(20, 0, 20, 30),
                              child: _sidePanel(),
                            ),
                          ],
                        ),
                      );
                    }
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(flex: 7, child: body),
                        const VerticalDivider(width: 1),
                        SizedBox(width: 340, child: _sidePanel()),
                      ],
                    );
                  },
                ),
        ),
      ),
    );
  }

  Widget _stepIndicator() => Row(
        children: [
          for (var i = 0; i < _steps.length; i++)
            Expanded(
              child: Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        CircleAvatar(
                          radius: 14,
                          backgroundColor: i == _step
                              ? TerraColors.forest
                              : i < _step
                                  ? TerraColors.sage
                                  : TerraColors.surfaceMuted,
                          child: i < _step
                              ? const Icon(Icons.check,
                                  size: 15, color: TerraColors.white)
                              : Text('${i + 1}',
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w800,
                                      color: i == _step
                                          ? TerraColors.white
                                          : TerraColors.muted)),
                        ),
                        const SizedBox(height: 6),
                        Text(
                          _steps[i].$1,
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w800,
                              color: i == _step
                                  ? TerraColors.forest
                                  : TerraColors.muted),
                        ),
                      ],
                    ),
                  ),
                  if (i < _steps.length - 1)
                    Container(
                      width: 18,
                      height: 1,
                      color: TerraColors.line,
                    ),
                ],
              ),
            ),
        ],
      );

  Widget _stepContent() => switch (_step) {
        0 => _identityCard(),
        1 => _hierarchyCard(),
        2 => _vaultCard(),
        _ => _reviewCard(),
      };

  Widget _identityCard() => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TerraSectionTitle(title: 'Identity & Location'),
            const SizedBox(height: 4),
            const Text(
              'The legal name and address of the estate being registered.',
              style: TextStyle(fontSize: 11, color: TerraColors.muted),
            ),
            const SizedBox(height: 14),
            TextFormField(
              controller: _name,
              enabled: _editable,
              decoration: const InputDecoration(labelText: 'Proposed estate name'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter the estate name.'
                  : null,
            ),
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _type,
              onChanged: _editable
                  ? (value) => setState(() => _type = value ?? _type)
                  : null,
              items: [
                for (final type in _types)
                  DropdownMenuItem(value: type, child: Text(type)),
              ],
              decoration: const InputDecoration(labelText: 'Estate type'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _address,
              enabled: _editable,
              decoration: const InputDecoration(labelText: 'Address'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter the estate address.'
                  : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _state,
                    enabled: _editable,
                    decoration: const InputDecoration(labelText: 'State'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter the state.'
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _lga,
                    enabled: _editable,
                    decoration: const InputDecoration(labelText: 'Local government area'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter the local government area.'
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            OutlinedButton.icon(
              onPressed: _editable && !_capturingGps ? _captureGps : null,
              icon: const Icon(Icons.my_location_outlined, size: 18),
              label: _capturingGps
                  ? const Text('Capturing location…')
                  : const Text('Capture GPS location'),
            ),
            if (_latitude != null && _longitude != null) ...[
              const SizedBox(height: 6),
              Text(
                'Location: ${_latitude!.toStringAsFixed(6)}, ${_longitude!.toStringAsFixed(6)}'
                '${_accuracyMeters != null ? ' · ±${_accuracyMeters!.toStringAsFixed(0)} m' : ''}',
                style: const TextStyle(fontSize: 11, color: TerraColors.muted),
              ),
            ],
            if (_gpsMessage != null) ...[
              const SizedBox(height: 4),
              Text(_gpsMessage!, style: const TextStyle(fontSize: 11)),
            ],
          ],
        ),
      );

  Widget _hierarchyCard() => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TerraSectionTitle(title: 'Applicant & physical hierarchy'),
            const SizedBox(height: 4),
            const Text(
              'The applicant, operating entity and planned unit hierarchy.',
              style: TextStyle(fontSize: 11, color: TerraColors.muted),
            ),
            const SizedBox(height: 14),
            DropdownButtonFormField<String>(
              value: _relationship,
              onChanged: _editable
                  ? (value) => setState(() => _relationship = value ?? _relationship)
                  : null,
              items: [
                for (final item in _relationships)
                  DropdownMenuItem(value: item, child: Text(item)),
              ],
              decoration: const InputDecoration(labelText: 'Applicant relationship'),
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _contactName,
              enabled: _editable,
              decoration: const InputDecoration(labelText: 'Contact name'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter the contact name.'
                  : null,
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _email,
                    enabled: _editable,
                    keyboardType: TextInputType.emailAddress,
                    decoration: const InputDecoration(labelText: 'Email'),
                    validator: (value) => value == null || !value.contains('@')
                        ? 'Enter a valid email.'
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _phone,
                    enabled: _editable,
                    decoration: const InputDecoration(labelText: 'Phone'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter a phone number.'
                        : null,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _management,
              enabled: _editable,
              decoration: const InputDecoration(labelText: 'Operating legal entity'),
              validator: (value) => value == null || value.trim().isEmpty
                  ? 'Enter the operating legal entity.'
                  : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _registration,
              enabled: _editable,
              decoration: const InputDecoration(labelText: 'Registration number'),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: TextFormField(
                    controller: _homeCount,
                    enabled: _editable,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Planned homes'),
                    validator: (value) => value == null || value.trim().isEmpty
                        ? 'Enter planned homes.'
                        : null,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: TextFormField(
                    controller: _phaseCount,
                    enabled: _editable,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(labelText: 'Phases'),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _structure,
              enabled: _editable,
              maxLines: 3,
              maxLength: 500,
              decoration: const InputDecoration(
                  labelText: 'Structure summary', alignLabelWithHint: true),
            ),
          ],
        ),
      );

  Widget _vaultCard() => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            TerraSectionTitle(
              title: 'Document verification vault',
              trailing: TerraBadge(label: '${_documents.length}'),
            ),
            const SizedBox(height: 4),
            const Text(
              'Upload the mandate documents that authorise estate management.',
              style: TextStyle(fontSize: 11, color: TerraColors.muted),
            ),
            const SizedBox(height: 14),
            if (_editable) ...[
              DropdownButtonFormField<String>(
                value: _documentCategory,
                onChanged: (value) =>
                    setState(() => _documentCategory = value ?? _documentCategory),
                items: [
                  for (final entry in _categories.entries)
                    DropdownMenuItem(
                        value: entry.key, child: Text(entry.value)),
                ],
                decoration: const InputDecoration(labelText: 'Document category'),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: _uploading ? null : _uploadDocument,
                icon: const Icon(Icons.upload_file_outlined),
                label: Text(_uploading
                    ? 'Uploading…'
                    : 'Select document from secure storage'),
              ),
            ],
            const SizedBox(height: 14),
            if (_documents.isEmpty)
              const TerraEmpty(message: 'No documents uploaded yet.')
            else
              ..._documents.map(
                (document) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: const Icon(Icons.description_outlined,
                      color: TerraColors.forest, size: 18),
                  title: Text(document.displayName ?? 'Document',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 12)),
                  subtitle: Text(
                    '${_categories[document.category ?? ''] ?? document.category ?? ''} · '
                    '${document.status ?? ''}',
                    style: const TextStyle(fontSize: 10),
                  ),
                  trailing: IconButton(
                    tooltip: 'Download',
                    onPressed: () => _download(document),
                    icon: const Icon(Icons.download_outlined, size: 18),
                  ),
                ),
              ),
          ],
        ),
      );

  Widget _reviewCard() => TerraCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const TerraSectionTitle(title: 'Submission readiness'),
            const SizedBox(height: 4),
            const Text(
              'Confirm the details below, then submit for Super Admin review.',
              style: TextStyle(fontSize: 11, color: TerraColors.muted),
            ),
            const SizedBox(height: 14),
            _row('Estate', _name.text.isEmpty ? '—' : _name.text),
            _row('Type', _type),
            _row('Location',
                '${_address.text}, ${_state.text}, ${_lga.text}'),
            _row('Applicant', _contactName.text.isEmpty ? '—' : _contactName.text),
            _row('Entity', _management.text.isEmpty ? '—' : _management.text),
            _row('Homes', _homeCount.text.isEmpty ? '—' : _homeCount.text),
            _row('Documents', '${_documents.length}'),
            const SizedBox(height: 12),
            TerraCard(
              color: TerraColors.surfaceMuted,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.lock_outline,
                      size: 16, color: TerraColors.forest),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      'Submission places the estate in the platform review queue. '
                      'You become its chairman only after super-admin approval.',
                      style: const TextStyle(
                          fontSize: 11, color: TerraColors.muted, height: 1.5),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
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
                        fontSize: 11, color: TerraColors.muted))),
            Expanded(child: Text(value, style: const TextStyle(fontSize: 11))),
          ],
        ),
      );

  Widget _actions() => Row(
        children: [
          if (_step > 0)
            OutlinedButton.icon(
              onPressed: () => setState(() => _step--),
              icon: const Icon(Icons.arrow_back_outlined, size: 15),
              label: const Text('Back'),
            ),
          const Spacer(),
          if (_editable && _step < 3)
            TextButton(
              onPressed: _saveDraft,
              child: const Text('Save draft'),
            ),
          if (_step < 3)
            FilledButton.icon(
              onPressed: _continue,
              icon: const Icon(Icons.arrow_forward_outlined, size: 15),
              label: const Text('Continue'),
            )
          else if (_editable)
            FilledButton.icon(
              onPressed: _busy ? null : _submit,
              icon: const Icon(Icons.lock_outline, size: 15),
              label: Text(_busy ? 'Submitting…' : 'Submit for review'),
            ),
        ],
      );

  Widget _sidePanel() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TerraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const TerraSectionTitle(title: 'Onboarding completeness'),
                const SizedBox(height: 12),
                LinearProgressIndicator(
                  value: _completeness / 4,
                  backgroundColor: TerraColors.surfaceMuted,
                  color: TerraColors.forest,
                  minHeight: 6,
                ),
                const SizedBox(height: 8),
                Text('${_completeness * 25}% · $_completeness of 4 sections',
                    style: const TextStyle(
                        fontSize: 11, color: TerraColors.muted)),
              ],
            ),
          ),
          const SizedBox(height: 14),
          TerraCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const TerraSectionTitle(title: 'Submission checklist'),
                const SizedBox(height: 10),
                _check('Estate identity & location', _name.text.isNotEmpty),
                _check('Applicant & entity', _contactName.text.isNotEmpty),
                _check('Unit hierarchy', _homeCount.text.isNotEmpty),
                _check('Mandate document vault', _documents.isNotEmpty),
              ],
            ),
          ),
        ],
      );

  Widget _check(String label, bool done) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          children: [
            Icon(
              done ? Icons.check_circle : Icons.radio_button_unchecked,
              size: 16,
              color: done ? TerraColors.forest : TerraColors.muted,
            ),
            const SizedBox(width: 8),
            Expanded(
              child: Text(label,
                  style: TextStyle(
                      fontSize: 11,
                      color: done ? TerraColors.ink : TerraColors.muted)),
            ),
          ],
        ),
      );
}
