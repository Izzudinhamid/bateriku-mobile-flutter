import 'dart:math' as math;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/theme/bateriku_theme.dart';
import '../../../design_system/tokens/bateriku_tokens.dart';

/// One native editable verification-code control with the Figma cell treatment.
/// A single input preserves platform paste, backspace, selection and SMS autofill.
class OnboardingOtpInput extends StatelessWidget {
  const OnboardingOtpInput({
    super.key,
    required this.controller,
    required this.focusNode,
    required this.length,
    required this.onChanged,
    required this.enabled,
    this.compact = false,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final int length;
  final ValueChanged<String> onChanged;
  final bool enabled;
  final bool compact;

  @override
  Widget build(BuildContext context) {
    final typography = BaterikuTypography.headingScreen
        .toTextStyle(
          color: compact
              ? BaterikuOnboardingColors.otpCompactDigit
              : BaterikuSemanticColors.textPrimary,
        )
        .copyWith(
          fontWeight: compact ? FontWeight.w500 : null,
          height: compact
              ? BaterikuComponentSizes.onboardingOtpCompactLineHeight /
                    BaterikuTypeSizes.size24
              : null,
        );
    final height = math.max(
      compact
          ? BaterikuComponentSizes.onboardingOtpCompactCellHeight
          : BaterikuComponentSizes.onboardingOtpCellExtent,
      MediaQuery.textScalerOf(context).scale(typography.fontSize!) *
          (typography.height ?? 1),
    );
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(
          maxWidth: BaterikuComponentSizes.onboardingOtpRowWidth,
        ),
        child: LayoutBuilder(
          builder: (context, constraints) {
            // The visual cells share the available width, retaining the source
            // gap when possible and remaining part of one accessible field.
            final gap = math.min(
              compact
                  ? BaterikuComponentSizes.onboardingOtpCompactGap
                  : BaterikuComponentSizes.onboardingOtpCellGap,
              constraints.maxWidth / (length * 4),
            );
            return SizedBox(
              height: height,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  ExcludeSemantics(
                    child: ListenableBuilder(
                      listenable: Listenable.merge([controller, focusNode]),
                      builder: (context, _) {
                        final code = controller.text;
                        final active = math.min(
                          math.max(controller.selection.extentOffset, 0),
                          length - 1,
                        );
                        return Row(
                          spacing: gap,
                          children: List.generate(length, (index) {
                            final selected =
                                enabled &&
                                focusNode.hasFocus &&
                                index == active;
                            return Expanded(
                              child: DecoratedBox(
                                decoration: BoxDecoration(
                                  color: BaterikuOnboardingColors.phoneSurface,
                                  borderRadius: BorderRadius.all(
                                    Radius.circular(
                                      compact
                                          ? BaterikuComponentSizes
                                                .onboardingOtpCompactCellRadius
                                          : BaterikuComponentSizes
                                                .onboardingOtpCellRadius,
                                    ),
                                  ),
                                  border: compact && !selected
                                      ? null
                                      : Border.all(
                                          color: selected
                                              ? BaterikuSemanticColors
                                                    .surfaceAssistance
                                              : BaterikuSemanticColors
                                                    .borderControl,
                                          width: selected
                                              ? BaterikuStroke.stroke1
                                              : BaterikuComponentSizes
                                                    .onboardingOtpCellStroke,
                                        ),
                                  boxShadow: [
                                    if (!selected)
                                      BoxShadow(
                                        color: BaterikuOnboardingColors
                                            .otpCellShadow,
                                        blurRadius: compact
                                            ? BaterikuComponentSizes
                                                  .onboardingOtpCompactShadowBlur
                                            : BaterikuComponentSizes
                                                  .onboardingOtpCellShadowBlur,
                                      ),
                                  ],
                                ),
                                child: Center(
                                  child: Text(
                                    index < code.length ? code[index] : '',
                                    style: typography,
                                  ),
                                ),
                              ),
                            );
                          }),
                        );
                      },
                    ),
                  ),
                  // The real editor occupies the visible row and receives every
                  // tap; the passive cells above supply the visual feedback.
                  Semantics(
                    label: 'Verification code, $length digits',
                    child: TextField(
                      key: const ValueKey('onboarding-otp-editor'),
                      controller: controller,
                      focusNode: focusNode,
                      enabled: enabled,
                      keyboardType: TextInputType.number,
                      textInputAction: TextInputAction.done,
                      autofillHints: const [AutofillHints.oneTimeCode],
                      autocorrect: false,
                      enableSuggestions: false,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(length),
                      ],
                      onChanged: onChanged,
                      onTap: () {
                        // The caret progresses across the cells from the end
                        // of the current contiguous code. Selection/paste is
                        // still handled by the native editor on long press.
                        controller.selection = TextSelection.collapsed(
                          offset: controller.text.length,
                        );
                      },
                      style: typography.copyWith(color: Colors.transparent),
                      showCursor: false,
                      cursorColor: BaterikuSemanticColors.surfaceAssistance,
                      decoration: const InputDecoration(
                        border: InputBorder.none,
                        enabledBorder: InputBorder.none,
                        focusedBorder: InputBorder.none,
                        disabledBorder: InputBorder.none,
                        filled: false,
                        isDense: true,
                        contentPadding: EdgeInsets.zero,
                        counterText: '',
                      ),
                    ),
                  ),
                ],
              ),
            );
          },
        ),
      ),
    );
  }
}
