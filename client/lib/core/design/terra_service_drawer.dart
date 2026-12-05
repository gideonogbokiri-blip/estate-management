import 'package:flutter/material.dart';

import 'terra_theme.dart';

/// One service entry in the navigation drawer / sidebar.
class TerraMenuService {
  const TerraMenuService({
    required this.label,
    required this.icon,
    required this.onTap,
    this.section = 'Services',
    this.danger = false,
    this.badge,
  });

  final String label;
  final IconData icon;
  final VoidCallback onTap;
  final String section;
  final bool danger;
  final String? badge;
}

/// Shared navigation panel. [asDrawer] controls whether taps pop a Drawer.
class TerraMenuPanel extends StatelessWidget {
  const TerraMenuPanel({
    super.key,
    required this.estateName,
    required this.userName,
    required this.services,
    this.onProfile,
    this.onSignOut,
    this.asDrawer = true,
    this.width,
    this.userLabel,
  });

  final String estateName;
  final String userName;
  final List<TerraMenuService> services;
  final VoidCallback? onProfile;
  final VoidCallback? onSignOut;
  final bool asDrawer;
  final double? width;
  final String? userLabel;

  void _activate(BuildContext context, VoidCallback action) {
    if (asDrawer && Navigator.of(context).canPop()) Navigator.of(context).pop();
    action();
  }

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final sections = <String, List<TerraMenuService>>{};
    for (final service in services) {
      sections.putIfAbsent(service.section, () => []).add(service);
    }
    final panel = SafeArea(
      child: ListView(
        padding: EdgeInsets.zero,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(20, 16, 20, 20),
            decoration: BoxDecoration(color: scheme.primary),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      width: 36,
                      height: 36,
                      decoration: BoxDecoration(
                        color: scheme.onPrimary.withValues(alpha: .16),
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Icon(Icons.eco_outlined,
                          color: scheme.onPrimary, size: 20),
                    ),
                    const SizedBox(width: 10),
                    Flexible(
                      child: Text(
                        estateName.toUpperCase(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontFamily: 'Georgia',
                          color: scheme.onPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: .6,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Text(
                  userLabel ?? userName,
                  style: TextStyle(
                    color: scheme.onPrimary,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
          if (onProfile != null)
            ListTile(
              leading: Icon(Icons.person_outline,
                  color: scheme.primary, size: 20),
              title: const Text('My profile'),
              onTap: () => _activate(context, onProfile!),
            ),
          Divider(height: 1, color: scheme.outlineVariant),
          for (final section in sections.entries) ...[
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 18, 20, 6),
              child: TerraLabel(section.key),
            ),
            ...section.value.map(
              (service) => ListTile(
                leading: Icon(
                  service.icon,
                  color: service.danger ? scheme.error : scheme.primary,
                  size: 20,
                ),
                title: Text(
                  service.label,
                  style: TextStyle(
                    color: service.danger ? scheme.error : scheme.onSurface,
                    fontWeight: FontWeight.w600,
                    fontSize: 13,
                  ),
                ),
                trailing: service.badge != null
                    ? Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 7, vertical: 3),
                        decoration: BoxDecoration(
                          color: scheme.primaryContainer,
                          borderRadius: BorderRadius.circular(999),
                        ),
                        child: Text(
                          service.badge!,
                          style: TextStyle(
                            fontSize: 9,
                            fontWeight: FontWeight.w700,
                            color: scheme.onPrimaryContainer,
                          ),
                        ),
                      )
                    : Icon(Icons.chevron_right,
                        size: 16, color: scheme.onSurface.withValues(alpha: .55)),
                onTap: () => _activate(context, service.onTap),
              ),
            ),
          ],
          Divider(height: 1, color: scheme.outlineVariant),
          if (onSignOut != null)
            ListTile(
              leading: Icon(Icons.logout_outlined,
                  color: scheme.error, size: 20),
              title: Text('Sign out', style: TextStyle(color: scheme.error)),
              onTap: () => _activate(context, onSignOut!),
            ),
          const SizedBox(height: 20),
        ],
      ),
    );
    if (width == null) return panel;
    return SizedBox(width: width, child: panel);
  }
}

/// Overlay drawer for phones.
class TerraServiceDrawer extends StatelessWidget {
  const TerraServiceDrawer({
    super.key,
    required this.estateName,
    required this.userName,
    required this.services,
    this.onProfile,
    this.onSignOut,
    this.userLabel,
  });

  final String estateName;
  final String userName;
  final List<TerraMenuService> services;
  final VoidCallback? onProfile;
  final VoidCallback? onSignOut;
  final String? userLabel;

  @override
  Widget build(BuildContext context) => Drawer(
        backgroundColor: Theme.of(context).colorScheme.surface,
        shape: const RoundedRectangleBorder(borderRadius: BorderRadius.zero),
        child: TerraMenuPanel(
          estateName: estateName,
          userName: userName,
          services: services,
          onProfile: onProfile,
          onSignOut: onSignOut,
          userLabel: userLabel,
        ),
      );
}

/// Always-visible sidebar for Windows/desktop.
class TerraSidebar extends StatelessWidget {
  const TerraSidebar({
    super.key,
    required this.estateName,
    required this.userName,
    required this.services,
    this.onProfile,
    this.onSignOut,
    this.width = 248,
    this.userLabel,
  });

  final String estateName;
  final String userName;
  final List<TerraMenuService> services;
  final VoidCallback? onProfile;
  final VoidCallback? onSignOut;
  final double width;
  final String? userLabel;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    return Container(
      width: width + 24,
      padding: const EdgeInsets.all(12),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(24),
        child: Container(
          width: width,
          decoration: BoxDecoration(
            color: scheme.surfaceContainerLow,
            borderRadius: BorderRadius.circular(24),
            boxShadow: [
              BoxShadow(
                color: scheme.shadow.withValues(alpha: .12),
                blurRadius: 20,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: TerraMenuPanel(
            estateName: estateName,
            userName: userName,
            services: services,
            onProfile: onProfile,
            onSignOut: onSignOut,
            asDrawer: false,
            width: width,
            userLabel: userLabel,
          ),
        ),
      ),
    );
  }
}
