import 'package:material_ui/material_ui.dart';

import '../features/onboarding/onboarding_policy_navigation.dart';
import '../features/onboarding/screens/onboarding_policy_review_screen.dart';

/// Development-only legal destinations and a deterministic browser test double.
/// No fixture opens a live web page or records consent.
OnboardingPolicyNavigation onboardingPolicyFixture({bool available = true}) =>
    OnboardingPolicyNavigation(
      termsContent: available
          ? 'The approved app Terms of Use will appear here.'
          : null,
      privacyDestination: Uri.https('example.test', '/privacy'),
      openBrowser: (context, destination) async {
        if (!available) return OnboardingPolicyBrowserResult.unavailable;
        final route = MaterialPageRoute<void>(
          builder: (_) => OnboardingPolicyReviewScreen(
            title: 'Privacy Policy',
            content:
                'Development fixture · simulated external browser.\n\n'
                '$destination\n\n'
                'The approved Privacy Policy destination is pending.',
          ),
        );
        await Navigator.of(context).push(route);
        await route.completed;
        return OnboardingPolicyBrowserResult.returned;
      },
    );
