import 'dart:math' as math;

import 'package:flutter/semantics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../../app/state/submission_state.dart';
import '../../../design_system/assets/bateriku_assets.dart';
import '../../../design_system/theme/bateriku_theme.dart';
import '../../../design_system/tokens/bateriku_tokens.dart';
import '../../../design_system/widgets/bateriku_app_header.dart';
import '../../../design_system/widgets/bateriku_bottom_sheet.dart';
import '../../../design_system/widgets/bateriku_control_action.dart';
import '../../../design_system/widgets/bateriku_feedback.dart';
import '../../../design_system/widgets/bateriku_stacked_footer.dart';
import '../../../design_system/widgets/bateriku_text_field.dart';
import '../../../design_system/widgets/bateriku_text_link.dart';
import '../onboarding_policy_navigation.dart';
import '../state/onboarding_phone_controller.dart';
import 'onboarding_country_sheet.dart';

export '../onboarding_policy_navigation.dart' show OnboardingPolicyLink;

/// Shared sign-up/sign-in phone composition. Figma 514:23900, 514:23921,
/// 514:23942, 514:25423, 514:25444, 514:25562 and compact 1443:2275.
class OnboardingPhoneScreen extends StatefulWidget {
  const OnboardingPhoneScreen({
    super.key,
    required this.controller,
    required this.onClose,
    required this.openPolicy,
    required this.openVerification,
    this.autofocus = true,
  });

  final OnboardingPhoneController controller;
  final VoidCallback onClose;
  final Future<void> Function(BuildContext context, OnboardingPolicyLink link)
  openPolicy;
  final Future<void> Function(
    BuildContext context,
    PhoneVerificationRequest request,
  )
  openVerification;
  final bool autofocus;

  @override
  State<OnboardingPhoneScreen> createState() => _OnboardingPhoneScreenState();
}

class _OnboardingPhoneScreenState extends State<OnboardingPhoneScreen> {
  late final _text = TextEditingController(text: widget.controller.input);
  final _inputFocus = FocusNode();
  final _countryFocus = FocusNode();
  bool _openingOverlay = false;
  bool _countryOverlayVisible = false;

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_syncClearedDraft);
    if (widget.autofocus) {
      WidgetsBinding.instance.addPostFrameCallback((_) => _restoreInputFocus());
    }
  }

  void _syncClearedDraft() {
    if (_text.text != widget.controller.input) {
      _text.text = widget.controller.input;
    }
    if (widget.controller.isClosed) _inputFocus.unfocus();
  }

  void _restoreInputFocus() {
    if (mounted && widget.controller.canEdit) _inputFocus.requestFocus();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_syncClearedDraft);
    _text.dispose();
    _inputFocus.dispose();
    _countryFocus.dispose();
    super.dispose();
  }

  Future<void> _openCountry() async {
    if (_openingOverlay || !widget.controller.canEdit) return;
    _openingOverlay = true;
    setState(() => _countryOverlayVisible = true);
    final restoreInput = _inputFocus.hasFocus;
    _inputFocus.unfocus();
    try {
      final id = await BaterikuBottomSheet.show<String>(
        context,
        sheet: OnboardingCountrySheet(
          countries: widget.controller.countries,
          selectedId: widget.controller.country.id,
        ),
        barrierColor: BaterikuSemanticColors.textPrimary,
        isDismissible: false,
        opener: _countryFocus,
      );
      if (!mounted) return;
      if (id != null) widget.controller.selectCountry(id);
      if (id != null || restoreInput) _restoreInputFocus();
    } finally {
      _openingOverlay = false;
      if (mounted) setState(() => _countryOverlayVisible = false);
    }
  }

  Future<void> _openPolicy(OnboardingPolicyLink link) async {
    if (_openingOverlay ||
        widget.controller.isBusy ||
        widget.controller.isClosed) {
      return;
    }
    _openingOverlay = true;
    final restoreInput = _inputFocus.hasFocus;
    _inputFocus.unfocus();
    try {
      await widget.openPolicy(context, link);
    } finally {
      _openingOverlay = false;
      if (restoreInput && mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && ModalRoute.of(context)?.isCurrent != false) {
            _restoreInputFocus();
          }
        });
        WidgetsBinding.instance.ensureVisualUpdate();
      }
    }
  }

  Future<void> _submit() async {
    if (_openingOverlay) return;
    if (!widget.controller.canContinue) {
      _restoreInputFocus();
      return;
    }
    _openingOverlay = true;
    try {
      // Returning from the confirmed handoff may reopen the same destination
      // without sending another code. Editing the draft clears this receipt.
      final request =
          widget.controller.confirmedRequest ??
          await widget.controller.submit();
      if (!mounted) return;
      if (request != null &&
          widget.controller.confirmedRequest == request &&
          ModalRoute.of(context)?.isCurrent != false) {
        _inputFocus.unfocus();
        await widget.openVerification(context, request);
      }
    } finally {
      _openingOverlay = false;
      if (mounted) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && (ModalRoute.of(context)?.isCurrent ?? true)) {
            _restoreInputFocus();
          }
        });
        // Retry can re-enable the field during the next build. A dismissed
        // OTP route may already have finished its last animation frame.
        WidgetsBinding.instance.ensureVisualUpdate();
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope(
    onPopInvokedWithResult: (didPop, _) {
      if (didPop) widget.controller.abandon();
    },
    child: AnnotatedRegion<SystemUiOverlayStyle>(
      value: _countryOverlayVisible
          ? SystemUiOverlayStyle.light
          : SystemUiOverlayStyle.dark,
      child: Scaffold(
        backgroundColor: BaterikuOnboardingColors.phoneSurface,
        body: SafeArea(
          bottom: false,
          child: LayoutBuilder(
            builder: (context, constraints) {
              // Select the verified compact content composition when the actual
              // safe viewport is shorter than the normal Figma keyboard specimen.
              final compact =
                  constraints.maxHeight <
                  BaterikuComponentSizes
                      .onboardingPhoneReferenceAvailableHeight;
              return Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height:
                        BaterikuComponentSizes.onboardingWelcomeHeaderHeight,
                    child: Padding(
                      padding: EdgeInsets.only(
                        left: compact
                            ? BaterikuSpace.space8
                            : BaterikuSpace.space4,
                      ),
                      child: Align(
                        alignment: Alignment.centerLeft,
                        child: BaterikuHeaderAction(
                          kind: BaterikuHeaderActionKind.close,
                          onPressed: () {
                            widget.controller.abandon();
                            _inputFocus.unfocus();
                            widget.onClose();
                          },
                        ),
                      ),
                    ),
                  ),
                  Expanded(
                    child: ListenableBuilder(
                      listenable: widget.controller,
                      builder: (context, _) => CustomScrollView(
                        slivers: [
                          SliverToBoxAdapter(child: _form(compact)),
                          SliverFillRemaining(
                            hasScrollBody: false,
                            child: Align(
                              alignment: Alignment.bottomLeft,
                              child: SizedBox(
                                width: double.infinity,
                                child: _policyLinks(
                                  context,
                                  constraints.maxWidth,
                                ),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  ListenableBuilder(
                    listenable: widget.controller,
                    builder: (context, _) => BaterikuStackedFooter(
                      topPadding: BaterikuSpace.space6,
                      primary: BaterikuFooterAction(
                        label: 'Continue',
                        onPressed: widget.controller.canContinue
                            ? _submit
                            : null,
                        isLoading: widget.controller.isBusy,
                        loadingAnnouncement: 'Requesting verification code',
                      ),
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    ),
  );

  Widget _form(bool compact) {
    final controller = widget.controller;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!compact)
          SizedBox(
            height: BaterikuComponentSizes.onboardingPhoneLogoArea,
            child: Center(
              child: SvgPicture.asset(
                BaterikuAssets.baterikuWordmarkGreenDark,
                width: BaterikuComponentSizes.onboardingWelcomeWordmarkWidth,
                height: BaterikuComponentSizes.onboardingWelcomeWordmarkHeight,
                excludeFromSemantics: true,
              ),
            ),
          ),
        Padding(
          padding: EdgeInsets.fromLTRB(
            BaterikuSpace.space16,
            compact
                ? BaterikuSpace.space12
                : BaterikuComponentSizes.onboardingPhoneBrandGap,
            BaterikuSpace.space16,
            BaterikuSpace.space16,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: compact ? BaterikuSpace.space12 : BaterikuSpace.space32,
            children: [
              Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: BaterikuSpace.space4,
                children: [
                  Semantics(
                    header: true,
                    child: Text(
                      'Let’s get started',
                      style: BaterikuTypography.headingScreen.toTextStyle(
                        color: BaterikuSemanticColors.textPrimary,
                      ),
                    ),
                  ),
                  Text(
                    'Start by entering your phone number',
                    style: BaterikuTypography.bodyInput.toTextStyle(
                      color: BaterikuSemanticColors.textSecondary,
                    ),
                  ),
                ],
              ),
              BaterikuTextField(
                label: 'Phone Number',
                controller: _text,
                focusNode: _inputFocus,
                errorText: controller.error,
                enabled: controller.canEdit,
                keyboardType: TextInputType.number,
                textInputAction: TextInputAction.done,
                leading: _PhonePrefix(
                  country: controller.country,
                  focusNode: _countryFocus,
                  onOpen: controller.canEdit ? _openCountry : null,
                ),
                onChanged: controller.changeNumber,
                onSubmitted: (_) => _submit(),
              ),
              if (controller.phase == SubmissionPhase.retryAllowed ||
                  controller.phase == SubmissionPhase.uncertain ||
                  controller.phase == SubmissionPhase.unauthorized)
                BaterikuNotice(
                  kind: BaterikuNoticeKind.error,
                  title: 'Unable to request verification code',
                  message: controller.phase == SubmissionPhase.retryAllowed
                      ? 'Please try again.'
                      : 'The request could not be confirmed. You can close this screen.',
                  liveRegion: true,
                ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _policyLinks(BuildContext context, double availableWidth) {
    final controller = widget.controller;
    const description = 'Joining our app means you agree with our';
    const terms = 'Terms of Use';
    const privacy = 'Privacy Policy';
    const conjunction = 'and';
    final caption = BaterikuTypography.captionDefault.toTextStyle(
      color: BaterikuSemanticColors.textSecondary,
    );
    final linkStyle = BaterikuTypography.captionEmphasis.toTextStyle();
    const targetExtent = BaterikuComponentSizes.interfaceIconControlMinimum;
    final captionWidget = Text(description, style: caption);
    final links = [
      BaterikuTextLink(
        label: terms,
        compactPolicy: true,
        onPressed: controller.isBusy || controller.isClosed
            ? null
            : () => _openPolicy(OnboardingPolicyLink.terms),
      ),
      Text(conjunction, style: caption),
      BaterikuTextLink(
        label: privacy,
        compactPolicy: true,
        onPressed: controller.isBusy || controller.isClosed
            ? null
            : () => _openPolicy(OnboardingPolicyLink.privacy),
      ),
    ];
    const inset = EdgeInsets.symmetric(horizontal: BaterikuSpace.space16);
    final contentWidth = math.max(0.0, availableWidth - inset.horizontal);
    Size measure(String text, TextStyle style, {double? width}) {
      final painter = TextPainter(
        text: TextSpan(text: text, style: style),
        textDirection: Directionality.of(context),
        textScaler: MediaQuery.textScalerOf(context),
      )..layout(maxWidth: width ?? double.infinity);
      final size = painter.size;
      painter.dispose();
      return size;
    }

    final termsSize = measure(terms, linkStyle);
    final privacySize = measure(privacy, linkStyle);
    final andSize = measure(conjunction, caption);
    final rowHeight = math.max(
      math.max(termsSize.height, privacySize.height),
      andSize.height,
    );
    final rowWidth =
        math.max(targetExtent, termsSize.width) +
        andSize.width +
        math.max(targetExtent, privacySize.width) +
        2 * BaterikuSpace.space4;
    final captionHeight = measure(
      description,
      caption,
      width: contentWidth,
    ).height;
    final linkRow = Wrap(
      crossAxisAlignment: WrapCrossAlignment.end,
      spacing: BaterikuSpace.space4,
      children: links,
    );
    final fitsCompact =
        rowWidth <= contentWidth && captionHeight + rowHeight <= targetExtent;
    return Padding(
      padding: inset,
      child: fitsCompact
          // The compact Figma caption and links share the link target's
          // vertical space. The caption cannot intercept pointer events.
          ? Semantics(
              container: true,
              explicitChildNodes: true,
              child: Stack(
                alignment: AlignmentDirectional.bottomStart,
                children: [
                  PositionedDirectional(
                    start: 0,
                    end: 0,
                    bottom: rowHeight,
                    child: Semantics(
                      sortKey: const OrdinalSortKey(0),
                      child: IgnorePointer(child: captionWidget),
                    ),
                  ),
                  Semantics(
                    container: true,
                    explicitChildNodes: true,
                    sortKey: const OrdinalSortKey(1),
                    child: linkRow,
                  ),
                ],
              ),
            )
          // Allow wrapping and natural height for narrow or scaled text.
          : Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisSize: MainAxisSize.min,
              children: [captionWidget, linkRow],
            ),
    );
  }
}

class _PhonePrefix extends StatelessWidget {
  const _PhonePrefix({
    required this.country,
    required this.focusNode,
    required this.onOpen,
  });
  final OnboardingCountry country;
  final FocusNode focusNode;
  final VoidCallback? onOpen;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      BaterikuControlAction(
        focusNode: focusNode,
        onActivate: onOpen,
        builder: (context, focused) => Semantics(
          button: true,
          enabled: onOpen != null,
          label: 'Country code, ${country.name} ${country.dialCode}',
          onTap: onOpen,
          excludeSemantics: true,
          child: ConstrainedBox(
            constraints: const BoxConstraints(
              minHeight: BaterikuComponentSizes.fieldBaselineHeight,
              minWidth: BaterikuComponentSizes.interfaceIconControlMinimum,
            ),
            child: DecoratedBox(
              decoration: BoxDecoration(
                borderRadius: const BorderRadius.all(
                  Radius.circular(BaterikuRadius.radius8),
                ),
                border: focused
                    ? Border.all(
                        color: BaterikuSemanticColors.surfaceAssistance,
                        width: BaterikuStroke.stroke2,
                      )
                    : null,
              ),
              child: Padding(
                padding: const EdgeInsets.only(
                  left: BaterikuSpace.space12,
                  right: BaterikuSpace.space8,
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  spacing: BaterikuSpace.space4,
                  children: [
                    SizedBox.square(
                      dimension: BaterikuComponentSizes.interfaceIconSize,
                      child: SvgPicture.asset(
                        country.flagAsset,
                        // Figma 659:2909 expands the flag master to a square.
                        fit: BoxFit.fill,
                        excludeFromSemantics: true,
                      ),
                    ),
                    SizedBox.square(
                      dimension:
                          BaterikuComponentSizes.onboardingCountryChevronExtent,
                      // Figma 659:2916 retains its 24 px vector in an 18 px
                      // instance, aligned to the top left.
                      child: OverflowBox(
                        alignment: Alignment.topLeft,
                        minWidth: BaterikuComponentSizes.interfaceIconSize,
                        maxWidth: BaterikuComponentSizes.interfaceIconSize,
                        minHeight: BaterikuComponentSizes.interfaceIconSize,
                        maxHeight: BaterikuComponentSizes.interfaceIconSize,
                        child: SvgPicture.asset(
                          BaterikuAssets.chevronDownIcon,
                          excludeFromSemantics: true,
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
      ExcludeSemantics(
        child: Text(
          '${country.dialCode} ',
          style: BaterikuTypography.bodyInput.toTextStyle(
            color: onOpen != null
                ? BaterikuSemanticColors.surfaceAssistance
                : BaterikuSemanticColors.textSecondary,
          ),
        ),
      ),
    ],
  );
}
