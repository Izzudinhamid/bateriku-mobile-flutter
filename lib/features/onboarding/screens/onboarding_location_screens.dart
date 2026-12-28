import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/theme/bateriku_theme.dart';
import '../../../design_system/tokens/bateriku_tokens.dart';
import '../../../design_system/widgets/bateriku_app_header.dart';
import '../../../design_system/widgets/bateriku_option_row.dart';
import '../../../design_system/widgets/bateriku_stacked_footer.dart';
import '../state/onboarding_permission_controller.dart';

/// Figma 514:23291. The owner supplies the appropriate recovery copy and
/// Settings availability for the observed OS/service outcome.
class OnboardingLocationRecoveryScreen extends StatelessWidget {
  const OnboardingLocationRecoveryScreen({
    super.key,
    required this.title,
    required this.message,
    required this.onBack,
    required this.onManual,
    this.onSettings,
    this.settingsAvailable = false,
    this.settingsLoading = false,
  });

  final String title;
  final String message;
  final VoidCallback onBack;
  final VoidCallback? onManual;
  final VoidCallback? onSettings;
  final bool settingsAvailable;
  final bool settingsLoading;

  @override
  Widget build(BuildContext context) => _LocationLayout(
    title: title,
    onBack: onBack,
    bottomMessage: message,
    primary: BaterikuFooterAction(
      label: 'Choose location manually',
      onPressed: onManual,
    ),
    secondary: settingsAvailable
        ? BaterikuFooterAction(
            label: 'Settings',
            onPressed: onSettings,
            isLoading: settingsLoading,
            loadingAnnouncement: 'Checking location settings',
          )
        : null,
  );
}

/// Figma 674:2455. The internal preview supplies simulated Settings outcomes.
/// The real platform Settings screen remains the responsibility of its adapter.
class OnboardingLocationSettingsScreen extends StatelessWidget {
  const OnboardingLocationSettingsScreen({
    super.key,
    required this.onBack,
    required this.onAllow,
    required this.onManual,
  });

  final VoidCallback onBack;
  final VoidCallback onAllow;
  final VoidCallback onManual;

  @override
  Widget build(BuildContext context) => _LocationLayout(
    title: 'Location access',
    onBack: onBack,
    content: _LocationMessage(
      message:
          'Allow location access or choose where you want to receive service.',
    ),
    primary: BaterikuFooterAction(label: 'Allow location', onPressed: onAllow),
    secondary: BaterikuFooterAction(
      label: 'Choose location manually',
      onPressed: onManual,
    ),
  );
}

/// Figma 674:2483. Selection is a draft until the explicit Primary action.
/// Cancel and device Back discard it, leaving the caller's context intact.
class OnboardingManualLocationScreen extends StatefulWidget {
  const OnboardingManualLocationScreen({
    super.key,
    required this.locations,
    this.initialLocationId,
  });

  final List<OnboardingManualLocation> locations;
  final String? initialLocationId;

  @override
  State<OnboardingManualLocationScreen> createState() =>
      _OnboardingManualLocationScreenState();
}

class _OnboardingManualLocationScreenState
    extends State<OnboardingManualLocationScreen> {
  late String? _selected = widget.locations
      .where((location) => location.id == widget.initialLocationId)
      .firstOrNull
      ?.id;
  bool _finished = false;

  void _finish(OnboardingManualLocation? result) {
    if (_finished || ModalRoute.of(context)?.isCurrent == false) return;
    _finished = true;
    Navigator.of(context).pop(result);
  }

  @override
  Widget build(BuildContext context) {
    final selected = widget.locations
        .where((location) => location.id == _selected)
        .firstOrNull;
    return _LocationLayout(
      title: 'Choose a service location',
      onBack: () => _finish(null),
      content: RadioGroup<String>(
        groupValue: _selected,
        onChanged: (value) => setState(() => _selected = value),
        child: Column(
          spacing: BaterikuSpace.space12,
          children: [
            for (final location in widget.locations)
              BaterikuOptionRow<String>(
                value: location.id,
                title: location.title,
                detail: location.detail,
              ),
          ],
        ),
      ),
      primary: BaterikuFooterAction(
        label: 'Use this location',
        onPressed: selected == null ? null : () => _finish(selected),
      ),
      secondary: BaterikuFooterAction(
        label: 'Cancel',
        onPressed: () => _finish(null),
      ),
    );
  }
}

class _LocationMessage extends StatelessWidget {
  const _LocationMessage({required this.message, this.liveRegion = false});

  final String message;
  final bool liveRegion;

  @override
  Widget build(BuildContext context) => Semantics(
    liveRegion: liveRegion,
    child: Text(
      message,
      style: BaterikuTypography.bodyInput.toTextStyle(
        color: BaterikuSemanticColors.textSecondary,
      ),
    ),
  );
}

/// The three verified location screens share their feature-local composition.
/// Slivers let the heading, recovery copy and actions scroll when constrained.
class _LocationLayout extends StatelessWidget {
  const _LocationLayout({
    required this.title,
    required this.onBack,
    required this.primary,
    this.content,
    this.bottomMessage,
    this.secondary,
  });

  final String title;
  final VoidCallback onBack;
  final Widget? content;
  final String? bottomMessage;
  final BaterikuFooterAction primary;
  final BaterikuFooterAction? secondary;

  @override
  Widget build(BuildContext context) => AnnotatedRegion<SystemUiOverlayStyle>(
    value: SystemUiOverlayStyle.dark,
    child: Scaffold(
      backgroundColor: BaterikuLightColors.surfaceBase,
      body: SafeArea(
        bottom: false,
        child: CustomScrollView(
          slivers: [
            SliverToBoxAdapter(
              child: SizedBox(
                height: BaterikuComponentSizes.onboardingWelcomeHeaderHeight,
                child: Padding(
                  padding: const EdgeInsets.only(left: BaterikuSpace.space4),
                  child: Align(
                    alignment: Alignment.centerLeft,
                    child: BaterikuHeaderAction(
                      kind: BaterikuHeaderActionKind.back,
                      onPressed: onBack,
                    ),
                  ),
                ),
              ),
            ),
            SliverFillRemaining(
              hasScrollBody: false,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(
                      BaterikuSpace.space16,
                      BaterikuSpace.space4,
                      BaterikuSpace.space16,
                      BaterikuSpace.space16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: BaterikuComponentSizes.onboardingTermsGap,
                      children: [
                        Semantics(
                          header: true,
                          child: Text(
                            title,
                            style: BaterikuTypography.headingScreen.toTextStyle(
                              color: BaterikuSemanticColors.textPrimary,
                            ),
                          ),
                        ),
                        ?content,
                      ],
                    ),
                  ),
                  const Spacer(),
                  if (bottomMessage != null)
                    Padding(
                      padding: const EdgeInsets.symmetric(
                        horizontal: BaterikuSpace.space16,
                      ),
                      child: _LocationMessage(
                        message: bottomMessage!,
                        liveRegion: true,
                      ),
                    ),
                  BaterikuStackedFooter(
                    topPadding: bottomMessage == null
                        ? BaterikuSpace.space12
                        : BaterikuSpace.space16,
                    primary: primary,
                    secondary: secondary,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  );
}
