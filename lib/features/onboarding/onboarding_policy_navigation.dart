import 'package:material_ui/material_ui.dart';

import 'screens/onboarding_policy_review_screen.dart';

enum OnboardingPolicyLink {
  terms('Terms of Use'),
  privacy('Privacy Policy');

  const OnboardingPolicyLink(this.title);
  final String title;
}

/// Return from the external browser includes cancellation. Neither outcome
/// confirms consent or authentication.
enum OnboardingPolicyBrowserResult { returned, unavailable }

/// The owning host supplies an adapter that completes when the customer has
/// returned from the browser, or when the browser cannot open the destination.
typedef OnboardingPolicyBrowser =
    Future<OnboardingPolicyBrowserResult> Function(
      BuildContext context,
      Uri destination,
    );

/// Route-local policy destinations. Product/Privacy must supply approved legal
/// content and URL, and the platform host must supply the browser adapter.
/// This contract has no access to phone, challenge, session or pending intent.
class OnboardingPolicyNavigation {
  const OnboardingPolicyNavigation({
    required this.termsContent,
    required this.privacyDestination,
    required this.openBrowser,
  });

  final String? termsContent;
  final Uri? privacyDestination;
  final OnboardingPolicyBrowser openBrowser;

  Future<void> open(BuildContext context, OnboardingPolicyLink link) async {
    if (link == OnboardingPolicyLink.terms) {
      final content = termsContent;
      if (content != null && content.trim().isNotEmpty) {
        await _review(context, link, content);
        return;
      }
    } else {
      final destination = privacyDestination;
      // A configured web destination must be an absolute HTTPS URI without
      // embedded credentials. Owner approval of its content is external.
      if (destination != null &&
          destination.scheme == 'https' &&
          destination.host.isNotEmpty &&
          destination.userInfo.isEmpty) {
        OnboardingPolicyBrowserResult result;
        try {
          result = await openBrowser(context, destination);
        } on Exception {
          result = OnboardingPolicyBrowserResult.unavailable;
        }
        if (result == OnboardingPolicyBrowserResult.returned) return;
      }
    }
    if (!context.mounted || ModalRoute.of(context)?.isCurrent == false) return;
    await _review(
      context,
      link,
      'This policy is currently unavailable. Return to your phone number and try again.',
      unavailable: true,
    );
  }

  Future<void> _review(
    BuildContext context,
    OnboardingPolicyLink link,
    String content, {
    bool unavailable = false,
  }) async {
    final route = MaterialPageRoute<void>(
      builder: (_) => OnboardingPolicyReviewScreen(
        title: link.title,
        content: content,
        unavailable: unavailable,
      ),
    );
    await Navigator.of(context).push(route);
    // Wait for the route to leave the overlay before restoring the editor.
    await route.completed;
  }
}
