import 'package:flutter/material.dart';

import 'core/design/app_theme.dart';
import 'features/onboarding/data/estate_application_repository.dart';
import 'features/admin/presentation/terra/terra_manager_page.dart';

void main() {
  runApp(const ZvendEstateAdminApp());
}

class ZvendEstateAdminApp extends StatelessWidget {
  const ZvendEstateAdminApp({super.key});

  @override
  Widget build(BuildContext context) => ThemeAwareApp(
        title: 'Estate Management',
        home: TerraManagerPage(repository: EstateApplicationApiClient()),
      );
}
