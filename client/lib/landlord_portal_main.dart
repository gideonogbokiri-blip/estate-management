import 'package:flutter/material.dart';

import 'core/design/app_theme.dart';
import 'features/onboarding/data/estate_application_repository.dart';
import 'features/landlord/presentation/terra/terra_landlord_page.dart';

void main() => runApp(const LandlordPortfolioApp());

class LandlordPortfolioApp extends StatelessWidget {
  const LandlordPortfolioApp({super.key});

  @override
  Widget build(BuildContext context) => ThemeAwareApp(
        title: 'Landlord portfolio',
        home: TerraLandlordPage(repository: EstateApplicationApiClient()),
      );
}
