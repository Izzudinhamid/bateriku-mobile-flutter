import 'dart:ui' show SemanticsRole;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/theme/bateriku_theme.dart';
import '../../../design_system/tokens/bateriku_tokens.dart';
import '../../../design_system/widgets/bateriku_option_row.dart';
import '../../../design_system/widgets/bateriku_stacked_footer.dart';
import '../state/onboarding_phone_controller.dart';

/// Content-sized country overlay, Figma 674:2542. The caller supplies only
/// countries approved for its environment. The existing sheet route owns
/// modality/focus restoration; this feature owns the distinct source layout.
class OnboardingCountrySheet extends StatelessWidget {
  const OnboardingCountrySheet({
    super.key,
    required this.countries,
    required this.selectedId,
  });

  final List<OnboardingCountry> countries;
  final String selectedId;

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
    child: MediaQuery.removeViewInsets(
      context: context,
      removeBottom: true,
      child: Material(
        color: BaterikuLightColors.surfaceBase,
        clipBehavior: Clip.antiAlias,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(
            top: Radius.circular(
              BaterikuComponentSizes.onboardingCountrySheetRadius,
            ),
          ),
        ),
        child: FocusScope(
          child: Shortcuts(
            shortcuts: const {
              SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
            },
            child: Actions(
              actions: {
                DismissIntent: CallbackAction<DismissIntent>(
                  onInvoke: (_) => Navigator.of(context).pop(),
                ),
              },
              child: Semantics(
                role: SemanticsRole.dialog,
                explicitChildNodes: true,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Padding(
                        padding: const EdgeInsets.fromLTRB(
                          BaterikuSpace.space16,
                          BaterikuSpace.space20,
                          BaterikuSpace.space16,
                          BaterikuComponentSizes
                              .onboardingCountrySheetContentBottom,
                        ),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: BaterikuSpace.space12,
                          children: [
                            Semantics(
                              header: true,
                              child: Text(
                                'Country code',
                                style: BaterikuTypography.headingSmall
                                    .toTextStyle(
                                      color: BaterikuSemanticColors.textPrimary,
                                    ),
                              ),
                            ),
                            RadioGroup<String>(
                              groupValue: selectedId,
                              onChanged: (id) =>
                                  Navigator.of(context).pop(id ?? selectedId),
                              child: Column(
                                spacing: BaterikuSpace.space12,
                                children: [
                                  for (final country in countries)
                                    BaterikuOptionRow<String>(
                                      value: country.id,
                                      title: country.name,
                                      detail: country.dialCode,
                                      toggleable: true,
                                    ),
                                ],
                              ),
                            ),
                          ],
                        ),
                      ),
                      BaterikuStackedFooter(
                        primary: BaterikuFooterAction(
                          label: 'Done',
                          onPressed: () =>
                              Navigator.of(context).pop(selectedId),
                        ),
                        secondary: BaterikuFooterAction(
                          label: 'Cancel',
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
