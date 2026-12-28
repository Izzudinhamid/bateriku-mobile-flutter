import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../design_system/assets/bateriku_assets.dart';
import '../../design_system/theme/bateriku_theme.dart';
import '../../design_system/tokens/bateriku_tokens.dart';
import '../../design_system/widgets/bateriku_control_action.dart';
import '../../design_system/widgets/bateriku_feedback.dart';
import '../../design_system/widgets/bateriku_stacked_footer.dart';
import '../../design_system/widgets/bateriku_text_field.dart';
import '../onboarding/screens/onboarding_sign_in_gate.dart';
import '../onboarding/state/onboarding_permission_controller.dart';

/// Figma 466:14758/14773. The host supplies the authorized location results.
/// The current fixture filters a finite source list and never queries maps.
class HomeLocationSearchScreen extends StatefulWidget {
  const HomeLocationSearchScreen({
    super.key,
    required this.locations,
    this.initialLocationId,
  });

  final List<OnboardingManualLocation> locations;
  final String? initialLocationId;

  @override
  State<HomeLocationSearchScreen> createState() =>
      _HomeLocationSearchScreenState();
}

class _HomeLocationSearchScreenState extends State<HomeLocationSearchScreen> {
  final _input = TextEditingController();
  String _query = '';
  late String? _selectedId = widget.initialLocationId;

  List<OnboardingManualLocation> get _results => _query.isEmpty
      ? widget.locations
      : widget.locations
            .where(
              (place) => '${place.title} ${place.detail}'
                  .toLowerCase()
                  .contains(_query),
            )
            .toList();

  @override
  void dispose() {
    _input.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final results = _results;
    final selected = results
        .where((place) => place.id == _selectedId)
        .firstOrNull;
    return Scaffold(
      backgroundColor: BaterikuLightColors.surfaceBase,
      body: SafeArea(
        bottom: false,
        child: LayoutBuilder(
          builder: (context, constraints) => SingleChildScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            child: ConstrainedBox(
              constraints: BoxConstraints(minHeight: constraints.maxHeight),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OnboardingProtectedHeader(
                    title: 'Vehicle Location',
                    onBack: () => Navigator.of(context).pop(),
                  ),
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: BaterikuSpace.space16,
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: BaterikuSpace.space12,
                      children: [
                        BaterikuTextField(
                          label: 'Search Location',
                          controller: _input,
                          placeholder: 'Search your current Location',
                          textInputAction: TextInputAction.search,
                          leading: SvgPicture.asset(
                            BaterikuAssets.searchIcon,
                            width: 24,
                            height: 24,
                            excludeFromSemantics: true,
                          ),
                          onChanged: (text) => setState(() {
                            _query = text.trim().toLowerCase();
                            if (!_results.any(
                              (place) => place.id == _selectedId,
                            )) {
                              _selectedId = null;
                            }
                          }),
                        ),
                        Semantics(
                          liveRegion: true,
                          child: Text(
                            results.isEmpty
                                ? 'No matching locations'
                                : '${results.length} locations',
                            style: BaterikuTypography.captionDefault
                                .toTextStyle(
                                  color: BaterikuSemanticColors.textSecondary,
                                ),
                          ),
                        ),
                        for (final place in results)
                          BaterikuControlAction(
                            onActivate: () =>
                                setState(() => _selectedId = place.id),
                            builder: (context, focused) => Semantics(
                              selected: place.id == _selectedId,
                              button: true,
                              label: '${place.title}, ${place.detail}',
                              onTap: () =>
                                  setState(() => _selectedId = place.id),
                              excludeSemantics: true,
                              child: Container(
                                constraints: const BoxConstraints(
                                  minHeight: 48,
                                ),
                                padding: const EdgeInsets.symmetric(
                                  vertical: BaterikuSpace.space8,
                                ),
                                decoration: BoxDecoration(
                                  color: place.id == _selectedId
                                      ? BaterikuSemanticColors.surfaceSoft
                                      : null,
                                  border: Border(
                                    bottom: BorderSide(
                                      color: focused
                                          ? BaterikuSemanticColors.borderFocus
                                          : BaterikuNavigationColors
                                                .navigationDivider,
                                    ),
                                  ),
                                ),
                                child: Row(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  spacing: BaterikuSpace.space8,
                                  children: [
                                    SvgPicture.asset(
                                      BaterikuAssets.locationIcon,
                                      width: 24,
                                      height: 24,
                                      excludeFromSemantics: true,
                                    ),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        spacing: BaterikuSpace.space4,
                                        children: [
                                          Text(
                                            place.title,
                                            style: BaterikuTypography.labelField
                                                .toTextStyle(
                                                  color: BaterikuSemanticColors
                                                      .textPrimary,
                                                ),
                                          ),
                                          Text(
                                            place.detail,
                                            style: BaterikuTypography
                                                .captionDefault
                                                .toTextStyle(
                                                  color: BaterikuSemanticColors
                                                      .textSecondary,
                                                ),
                                          ),
                                          if (place.id == _selectedId)
                                            const Text('Selected'),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                  ),
                  BaterikuStackedFooter(
                    primary: BaterikuFooterAction(
                      label: 'Use this location',
                      onPressed: selected == null
                          ? null
                          : () => Navigator.of(context).pop(selected),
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
    );
  }
}

/// Figma 932:2760 / 932:2794, using the accepted transparent footer and
/// shared alert presentation. The host owns lookup and coverage outcomes.
class HomeLocationRecoveryScreen extends StatelessWidget {
  const HomeLocationRecoveryScreen({
    super.key,
    required this.outsideCoverage,
    required this.onBack,
    required this.onPrimary,
    required this.onSecondary,
  });

  final bool outsideCoverage;
  final VoidCallback onBack;
  final VoidCallback? onPrimary;
  final VoidCallback? onSecondary;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: BaterikuSemanticColors.surfaceCanvas,
    body: SafeArea(
      bottom: false,
      child: LayoutBuilder(
        builder: (context, constraints) => SingleChildScrollView(
          child: ConstrainedBox(
            constraints: BoxConstraints(minHeight: constraints.maxHeight),
            child: IntrinsicHeight(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  OnboardingProtectedHeader(title: 'Home', onBack: onBack),
                  if (outsideCoverage)
                    const Padding(
                      padding: EdgeInsets.all(BaterikuSpace.space16),
                      child: BaterikuNotice(
                        kind: BaterikuNoticeKind.neutral,
                        title: 'No BGarage near this location',
                        message: 'Try another location to check workshop availability. You can also open Roadside assistance.',
                        liveRegion: true,
                      ),
                    ),
                  const Spacer(),
                  if (!outsideCoverage)
                    const Padding(
                      padding: EdgeInsets.symmetric(
                        horizontal: BaterikuSpace.space16,
                      ),
                      child: BaterikuFeedbackBanner(
                        tone: BaterikuBannerTone.negative,
                        title: 'We couldn’t find your location',
                        message: 'Check your connection and try again, or enter an address manually.',
                        liveRegion: true,
                      ),
                    ),
                  BaterikuStackedFooter(
                    topPadding: BaterikuSpace.space16,
                    primary: BaterikuFooterAction(
                      label: outsideCoverage ? 'Change location' : 'Try again',
                      onPressed: onPrimary,
                    ),
                    secondary: BaterikuFooterAction(
                      label: outsideCoverage
                          ? 'View Roadside assistance'
                          : 'Enter an address',
                      onPressed: onSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    ),
  );
}
