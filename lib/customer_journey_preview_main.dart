import 'package:flutter/widgets.dart';

import 'home_preview/customer_journey_preview.dart';
import 'home_preview/account_fixture.dart';
import 'home_preview/home_fixture.dart';
import 'home_preview/garage_fixture.dart';

void main() => runApp(
  CustomerJourneyPreviewApp(
    garageScenario: GaragePreviewScenario.parse(
      const String.fromEnvironment(
        'BATERIKU_GARAGE_SCENARIO',
        defaultValue: 'standard',
      ),
    ),
    accountScenario: AccountPreviewScenario.parse(
      const String.fromEnvironment(
        'BATERIKU_ACCOUNT_SCENARIO',
        defaultValue: 'standard',
      ),
    ),
    accountQa: const bool.fromEnvironment('BATERIKU_ACCOUNT_QA'),
    scenario: HomePreviewScenario.parse(
      const String.fromEnvironment(
        'BATERIKU_HOME_SCENARIO',
        defaultValue: 'welcome',
      ),
    ),
  ),
);
