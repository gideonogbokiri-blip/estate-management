import 'package:flutter/material.dart';

import '../../../core/theme/estate_theme.dart';
import '../data/platform_application_repository.dart';

/// Super-admin customer support desk: find any resident across estates, open
/// their complete dossier and update their login email and contact details.
class PlatformCustomersPage extends StatefulWidget {
  const PlatformCustomersPage({
    super.key,
    required this.repository,
    required this.estates,
  });

  final PlatformApplicationApiRepository repository;
  final List<PlatformEstateRecord> estates;

  @override
  State<PlatformCustomersPage> createState() => _PlatformCustomersPageState();
}

class _PlatformCustomersPageState extends State<PlatformCustomersPage> {
  final _search = TextEditingController();
  String? _estateId;
  late Future<List<PlatformCustomerRecord>> _customers;

  @override
  void initState() {
    super.initState();
    _customers = _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<List<PlatformCustomerRecord>> _load() => widget.repository
      .loadPlatformCustomers(search: _search.text, estateId: _estateId);

  void _reload() => setState(() => _customers = _load());

  Future<void> _open(PlatformCustomerRecord customer) async {
    showDialog<void>(
      context: context,
      builder: (context) => FutureBuilder<PlatformCustomerDetail>(
        future: widget.repository.loadPlatformCustomer(customer.userId),
        builder: (context, snapshot) {
          if (snapshot.hasError) {
            return AlertDialog(
              title: const Text('Customer record'),
              content: Text('${snapshot.error}'),
              actions: [
                TextButton(
                  onPressed: () => Navigator.pop(context),
                  child: const Text('Close'),
                ),
              ],
            );
          }
          if (!snapshot.hasData) {
            return const AlertDialog(
              content: SizedBox(
                width: 320,
                height: 160,
                child: Center(child: CircularProgressIndicator()),
              ),
            );
          }
          return _DossierDialog(
            detail: snapshot.requireData,
            repository: widget.repository,
            onChanged: () {
              Navigator.pop(context);
              _reload();
            },
          );
        },
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('Customers', style: Theme.of(context).textTheme.headlineSmall),
          const SizedBox(height: 5),
          const Text(
            'Find any resident across all estates, open their complete record and update their contact details.',
            style: TextStyle(color: EstateColors.muted),
          ),
          const SizedBox(height: 16),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: _search,
                  decoration: const InputDecoration(
                    hintText: 'Search name, email or estate',
                    prefixIcon: Icon(Icons.search),
                  ),
                  onSubmitted: (_) => _reload(),
                ),
              ),
              const SizedBox(width: 10),
              IconButton.filledTonal(
                tooltip: 'Search',
                onPressed: _reload,
                icon: const Icon(Icons.search),
              ),
            ],
          ),
          const SizedBox(height: 12),
          if (widget.estates.isNotEmpty)
            DropdownButtonFormField<String?>(
              initialValue: _estateId,
              decoration: const InputDecoration(
                labelText: 'Estate',
                prefixIcon: Icon(Icons.apartment_outlined),
              ),
              items: [
                const DropdownMenuItem<String?>(
                  value: null,
                  child: Text('All estates'),
                ),
                ...widget.estates.map(
                  (estate) => DropdownMenuItem<String?>(
                    value: estate.id,
                    child: Text(estate.name),
                  ),
                ),
              ],
              onChanged: (value) {
                setState(() {
                  _estateId = value;
                  _customers = _load();
                });
              },
            ),
          const SizedBox(height: 18),
          FutureBuilder<List<PlatformCustomerRecord>>(
            future: _customers,
            builder: (context, snapshot) {
              if (snapshot.hasError) {
                return Card(
                  child: Padding(
                    padding: const EdgeInsets.all(20),
                    child: Text('Could not load customers: ${snapshot.error}'),
                  ),
                );
              }
              if (!snapshot.hasData) {
                return const Center(child: CircularProgressIndicator());
              }
              final items = snapshot.requireData;
              if (items.isEmpty) {
                return const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Center(child: Text('No customers match this search.')),
                  ),
                );
              }
              return Column(
                children: items
                    .map(
                      (customer) => Card(
                        child: ListTile(
                          leading: CircleAvatar(
                            backgroundColor: const Color(0xFFE4EFE8),
                            child: Text(
                              customer.name.isEmpty ? '?' : customer.name[0].toUpperCase(),
                              style: const TextStyle(
                                  color: EstateColors.forest,
                                  fontWeight: FontWeight.w700),
                            ),
                          ),
                          title: Text(customer.name,
                              style: const TextStyle(fontWeight: FontWeight.w700)),
                          subtitle: Text(
                            '${customer.email} · ${customer.estateName}\n'
                            '${customer.propertyCode ?? 'No property'} · '
                            '${customer.membershipStatus}',
                            maxLines: 2,
                          ),
                          isThreeLine: true,
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () => _open(customer),
                        ),
                      ),
                    )
                    .toList(),
              );
            },
          ),
        ],
      );
}

class _DossierDialog extends StatefulWidget {
  const _DossierDialog({
    required this.detail,
    required this.repository,
    required this.onChanged,
  });

  final PlatformCustomerDetail detail;
  final PlatformApplicationApiRepository repository;
  final VoidCallback onChanged;

  @override
  State<_DossierDialog> createState() => _DossierDialogState();
}

class _DossierDialogState extends State<_DossierDialog> {
  static const _sectionTitles = {
    'estates': 'Estates & roles',
    'properties': 'Properties',
    'tenancies': 'Tenancies',
    'ownerships': 'Ownership',
    'household': 'Household',
    'wallets': 'Wallets & transactions',
    'invoices': 'Invoices & receipts',
    'rentPayments': 'Rent payments',
    'serviceOrders': 'Service orders',
    'visitorPasses': 'Visitor passes',
    'maintenance': 'Maintenance requests',
    'identityVerifications': 'KYC verification',
    'notifications': 'Notifications',
  };

  Future<void> _edit() async {
    final customer = widget.detail.customer;
    final name = TextEditingController(text: customer['name']?.toString() ?? '');
    final email = TextEditingController(text: customer['email']?.toString() ?? '');
    final phone = TextEditingController(text: customer['phone']?.toString() ?? '');
    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Edit customer'),
        content: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Full name'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: email,
                keyboardType: TextInputType.emailAddress,
                decoration: const InputDecoration(
                    labelText: 'Login email', helperText: 'This changes how they sign in.'),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: phone,
                decoration: const InputDecoration(labelText: 'Phone'),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Save changes'),
          ),
        ],
      ),
    );
    if (saved != true) return;
    try {
      await widget.repository.updatePlatformCustomer(
        customer['userId']?.toString() ?? '',
        displayName: name.text.trim(),
        email: email.text.trim(),
        phone: phone.text.trim(),
      );
      if (!mounted) return;
      widget.onChanged();
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Could not save customer: $error')),
      );
    }
  }

  @override
  Widget build(BuildContext context) => Dialog(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 760, maxHeight: 720),
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 18, 12, 12),
                child: Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            widget.detail.customer['name']?.toString() ?? 'Customer',
                            style: Theme.of(context).textTheme.titleLarge,
                          ),
                          Text(
                            '${widget.detail.customer['email'] ?? ''} · '
                            '${widget.detail.customer['phone'] ?? 'No phone'}',
                            style: const TextStyle(
                                fontSize: 12, color: EstateColors.muted),
                          ),
                        ],
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _edit,
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Edit'),
                    ),
                    IconButton(
                      onPressed: () => Navigator.pop(context),
                      icon: const Icon(Icons.close),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                  children: [
                    for (final entry in widget.detail.sections.entries) ...[
                      Padding(
                        padding: const EdgeInsets.only(top: 12, bottom: 6),
                        child: Text(
                          _sectionTitles[entry.key] ?? entry.key,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 13),
                        ),
                      ),
                      if (entry.value.isEmpty)
                        const Padding(
                          padding: EdgeInsets.only(bottom: 8),
                          child: Text('None recorded',
                              style: TextStyle(
                                  fontSize: 11, color: EstateColors.muted)),
                        )
                      else
                        ...entry.value.map(
                          (row) => Padding(
                            padding: const EdgeInsets.only(bottom: 6),
                            child: Container(
                              padding: const EdgeInsets.all(10),
                              decoration: BoxDecoration(
                                color: const Color(0xFFF6F8F6),
                                borderRadius: BorderRadius.circular(10),
                              ),
                              child: Wrap(
                                spacing: 12,
                                runSpacing: 4,
                                children: row.entries
                                    .where((item) => item.value != null)
                                    .map(
                                      (item) => Text(
                                        '${item.key}: ${_display(item.value)}',
                                        style: const TextStyle(fontSize: 11),
                                      ),
                                    )
                                    .toList(),
                              ),
                            ),
                          ),
                        ),
                    ],
                  ],
                ),
              ),
            ],
          ),
        ),
      );

  String _display(Object? value) {
    if (value is List) return value.join(', ');
    if (value is Map) return value.toString();
    return value?.toString() ?? '';
  }
}
