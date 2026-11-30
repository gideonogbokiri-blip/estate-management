import 'package:flutter/material.dart';

import 'core/design/app_theme.dart';
import 'features/platform_admin/data/platform_application_api_repository.dart';
import 'features/platform_admin/presentation/platform_admin_gate.dart';

void main() {
  runApp(const ZvendPlatformAdminApp());
}

class ZvendPlatformAdminApp extends StatelessWidget {
  const ZvendPlatformAdminApp({super.key});

  @override
  Widget build(BuildContext context) => ThemeAwareApp(
        title: 'Estate Management | Platform Operations',
        useEstateTheme: true,
        home: PlatformAdminGate(repository: PlatformApplicationApiClient()),
      );
}
