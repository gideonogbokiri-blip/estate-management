import 'package:flutter/material.dart';

import 'core/design/app_theme.dart';
import 'features/onboarding/data/estate_application_repository.dart';
import 'features/security/data/security_repository.dart';
import 'features/security/presentation/terra_gate_terminal_page.dart';

void main() {
  runApp(const ZvendEstateSecurityApp());
}

class ZvendEstateSecurityApp extends StatelessWidget {
  const ZvendEstateSecurityApp({super.key});

  @override
  Widget build(BuildContext context) => ThemeAwareApp(
        title: 'Terra Crest Gate',
        home: TerraGateTerminalPage(
          repository: ApiSecurityRepository(EstateApplicationApiClient()),
        ),
      );
}
