import 'package:material_ui/material_ui.dart';

import '../theme/bateriku_theme.dart';
import '../tokens/bateriku_tokens.dart';

/// A short text action whose destination and Back behaviour belong to the caller.
class BaterikuTextLink extends StatelessWidget {
  const BaterikuTextLink({
    super.key,
    required this.label,
    required this.onPressed,
    this.compactPolicy = false,
    this.otpResend = false,
  }) : assert(!compactPolicy || !otpResend);

  final String label;
  final VoidCallback? onPressed;

  /// Verified Onboarding legal-link specimen (12 px Medium, dark green).
  final bool compactPolicy;

  /// Verified 14 px Regular dark-green resend action in the OTP screens.
  final bool otpResend;

  @override
  Widget build(BuildContext context) {
    final link = Semantics(
      link: true,
      child: TextButton(
        onPressed: onPressed,
        style: ButtonStyle(
          alignment: compactPolicy
              ? AlignmentDirectional.bottomStart
              : AlignmentDirectional.centerStart,
          tapTargetSize: compactPolicy
              ? MaterialTapTargetSize.shrinkWrap
              : null,
          foregroundColor: WidgetStateProperty.resolveWith(
            (states) => compactPolicy || otpResend
                ? states.contains(WidgetState.disabled)
                      ? BaterikuSemanticColors.textSecondary
                      : BaterikuOnboardingColors.policyLink
                : BaterikuFormColors.textLink,
          ),
          backgroundColor: const WidgetStatePropertyAll(Colors.transparent),
          overlayColor: const WidgetStatePropertyAll(Colors.transparent),
          textStyle: WidgetStatePropertyAll(
            (otpResend
                    ? BaterikuTypography.bodyComfortable
                    : compactPolicy
                    ? BaterikuTypography.captionEmphasis
                    : BaterikuTypography.labelAction)
                .toTextStyle(),
          ),
          minimumSize: const WidgetStatePropertyAll(
            Size(
              BaterikuComponentSizes.interfaceIconControlMinimum,
              BaterikuComponentSizes.interfaceIconControlMinimum,
            ),
          ),
          padding: const WidgetStatePropertyAll(EdgeInsets.zero),
          side: WidgetStateProperty.resolveWith(
            (states) => states.contains(WidgetState.focused)
                ? const BorderSide(
                    color: BaterikuSemanticColors.borderFocus,
                    width: BaterikuStroke.stroke2,
                  )
                : BorderSide.none,
          ),
        ),
        child: Text(label),
      ),
    );
    // Compact policy links must expose their name, link role and activation
    // together. The Material TextButton otherwise creates a separate child node.
    return compactPolicy ? MergeSemantics(child: link) : link;
  }
}
