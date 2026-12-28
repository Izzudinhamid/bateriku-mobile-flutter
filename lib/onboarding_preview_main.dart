import 'package:flutter/widgets.dart';

import 'onboarding_preview/onboarding_preview_app.dart';

void main() => runApp(
  const OnboardingPreviewApp(
    startFirstLaunch: bool.fromEnvironment('BATERIKU_ONBOARDING_FIRST_RUN'),
    startProtected: bool.fromEnvironment('BATERIKU_ONBOARDING_PROTECTED'),
    startPolicies: bool.fromEnvironment('BATERIKU_ONBOARDING_POLICIES'),
    startPermissions: bool.fromEnvironment('BATERIKU_ONBOARDING_PERMISSIONS'),
    startSessionQa: bool.fromEnvironment('BATERIKU_ONBOARDING_SESSION_QA'),
  ),
);
