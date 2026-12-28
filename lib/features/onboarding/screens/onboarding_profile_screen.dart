import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../../../design_system/theme/bateriku_theme.dart';
import '../../../design_system/tokens/bateriku_tokens.dart';
import '../../../design_system/widgets/bateriku_app_header.dart';
import '../../../design_system/widgets/bateriku_feedback.dart';
import '../../../design_system/widgets/bateriku_stacked_footer.dart';
import '../../../design_system/widgets/bateriku_text_field.dart';
import '../state/onboarding_profile_controller.dart';

/// ONB-05 Personal Information and recovery frames 514:24060, 514:24072,
/// 674:2365 and 674:2402. Auth outcomes and navigation belong to the host.
class OnboardingProfileScreen extends StatefulWidget {
  const OnboardingProfileScreen({
    super.key,
    required this.controller,
    required this.onBack,
    required this.onCreated,
  });

  final OnboardingProfileController controller;
  final VoidCallback onBack;
  final Future<void> Function(ProfileCreated) onCreated;

  @override
  State<OnboardingProfileScreen> createState() =>
      _OnboardingProfileScreenState();
}

class _OnboardingProfileScreenState extends State<OnboardingProfileScreen> {
  // Figma's heading ends at y181 and first field starts at y220.
  static const double _headingToFormGap = 39;
  late final _name = TextEditingController(text: _controller.draft.name);
  late final _email = TextEditingController(text: _controller.draft.email);
  final _nameFocus = FocusNode();
  final _emailFocus = FocusNode();
  FocusNode? _lastField;

  OnboardingProfileController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_onStateChanged);
    _nameFocus.addListener(_rememberFocus);
    _emailFocus.addListener(_rememberFocus);
  }

  void _rememberFocus() {
    if (_nameFocus.hasFocus) _lastField = _nameFocus;
    if (_emailFocus.hasFocus) _lastField = _emailFocus;
  }

  void _onStateChanged() {
    if (!mounted) return;
    // The controller clears retained data when the verified flow is invalidated.
    if (_name.text != _controller.draft.name) {
      _name.text = _controller.draft.name;
    }
    if (_email.text != _controller.draft.email) {
      _email.text = _controller.draft.email;
    }
    setState(() {});
  }

  void _focusAfterBuild(FocusNode focus) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _controller.canEdit) focus.requestFocus();
    });
    WidgetsBinding.instance.ensureVisualUpdate();
  }

  void _editProfile() {
    _controller.editProfile();
    _focusAfterBuild(
      _controller.emailError != null ? _emailFocus : _lastField ?? _nameFocus,
    );
  }

  void _emailDone() {
    _controller.showEmailRecovery();
    if (_controller.canSubmit) {
      _submit();
    } else if (_controller.emailError != null) {
      _focusAfterBuild(_emailFocus);
    }
  }

  Future<void> _submit({bool reconcile = false}) async {
    if (reconcile ? !_controller.canReconcile : !_controller.canSubmit) return;
    FocusScope.of(context).unfocus();
    final result = await (reconcile
        ? _controller.reconcile()
        : _controller.submit());
    if (mounted && result != null) await widget.onCreated(result);
  }

  void _leave() {
    _controller.abandon();
    widget.onBack();
  }

  @override
  void dispose() {
    _controller.removeListener(_onStateChanged);
    _nameFocus.removeListener(_rememberFocus);
    _emailFocus.removeListener(_rememberFocus);
    _name.dispose();
    _email.dispose();
    _nameFocus.dispose();
    _emailFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final recovery =
        _controller.emailRecovery ||
        _controller.saveFailure ||
        _controller.uncertain ||
        _controller.unavailable;
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.dark,
      child: PopScope(
        onPopInvokedWithResult: (didPop, _) {
          if (didPop) _controller.abandon();
        },
        child: Scaffold(
          backgroundColor: recovery
              ? BaterikuLightColors.surfaceBase
              : BaterikuOnboardingColors.phoneSurface,
          body: SafeArea(
            bottom: false,
            child: AutofillGroup(
              onDisposeAction: AutofillContextAction.cancel,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  SizedBox(
                    height:
                        BaterikuComponentSizes.onboardingWelcomeHeaderHeight,
                    child: recovery
                        ? Padding(
                            padding: const EdgeInsets.only(
                              left: BaterikuSpace.space4,
                            ),
                            child: Align(
                              alignment: Alignment.centerLeft,
                              child: BaterikuHeaderAction(
                                kind: BaterikuHeaderActionKind.back,
                                onPressed: _controller.isBusy
                                    ? null
                                    : _controller.canEdit
                                    ? _editProfile
                                    : _leave,
                              ),
                            ),
                          )
                        : null,
                  ),
                  Expanded(
                    child: CustomScrollView(
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      slivers: [
                        SliverPadding(
                          padding: EdgeInsets.fromLTRB(
                            BaterikuSpace.space16,
                            recovery ? BaterikuSpace.space4 : 0,
                            BaterikuSpace.space16,
                            0,
                          ),
                          sliver: SliverToBoxAdapter(child: _content(recovery)),
                        ),
                        SliverFillRemaining(
                          hasScrollBody: false,
                          child: Align(
                            alignment: Alignment.bottomCenter,
                            child: _actions(),
                          ),
                        ),
                      ],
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

  Widget _content(bool recovery) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Semantics(
        header: true,
        child: Text(
          'Let’s complete your profile',
          style: BaterikuTypography.headingScreen.toTextStyle(
            color: BaterikuSemanticColors.textPrimary,
          ),
        ),
      ),
      if (!recovery) ...[
        const SizedBox(height: BaterikuSpace.space8),
        Text(
          'Nice to meet you. How should we address you?',
          style: BaterikuTypography.bodyInput.toTextStyle(
            color: BaterikuSemanticColors.textSecondary,
          ),
        ),
      ],
      if (!_controller.unavailable) ...[
        SizedBox(
          height: recovery
              ? BaterikuSpace.space8 + BaterikuSpace.space6
              : _headingToFormGap,
        ),
        BaterikuTextField(
          key: const ValueKey('profile-name'),
          label: 'Name *',
          placeholder: 'Enter your name',
          controller: _name,
          focusNode: _nameFocus,
          enabled: _controller.canEdit,
          errorText: _controller.nameError,
          keyboardType: TextInputType.name,
          textInputAction: TextInputAction.next,
          autofillHints: const [AutofillHints.name],
          onChanged: _controller.updateName,
          onSubmitted: (_) => _focusAfterBuild(_emailFocus),
        ),
        SizedBox(
          height: recovery
              ? BaterikuSpace.space8 + BaterikuSpace.space6
              : BaterikuSpace.space12,
        ),
        BaterikuTextField(
          key: const ValueKey('profile-email'),
          label: 'Email Address *',
          placeholder: 'Enter your email',
          controller: _email,
          focusNode: _emailFocus,
          enabled: _controller.canEdit,
          errorText: _controller.emailError,
          keyboardType: TextInputType.emailAddress,
          textInputAction: TextInputAction.done,
          autofillHints: const [AutofillHints.email],
          onChanged: _controller.updateEmail,
          onSubmitted: (_) => _emailDone(),
        ),
      ],
    ],
  );

  Widget _actions() {
    final BaterikuFeedbackBanner? banner;
    final BaterikuFooterAction primary;
    final BaterikuFooterAction? secondary;
    if (_controller.unavailable) {
      banner = const BaterikuFeedbackBanner(
        tone: BaterikuBannerTone.negative,
        title: 'Unable to complete your profile',
        message: 'Return to phone verification to continue.',
        liveRegion: true,
      );
      primary = BaterikuFooterAction(label: 'Back', onPressed: _leave);
      secondary = null;
    } else if (_controller.uncertain) {
      banner = const BaterikuFeedbackBanner(
        tone: BaterikuBannerTone.negative,
        title: 'Profile save status unknown',
        message: 'Your details are still here. Check the existing request.',
        liveRegion: true,
      );
      primary = BaterikuFooterAction(
        label: 'Check status',
        onPressed: _controller.canReconcile
            ? () => _submit(reconcile: true)
            : null,
        isLoading: _controller.isBusy,
        loadingAnnouncement: 'Checking profile save status',
      );
      secondary = BaterikuFooterAction(
        label: 'Back',
        onPressed: _controller.isBusy ? null : _leave,
      );
    } else if (_controller.saveFailure) {
      banner = const BaterikuFeedbackBanner(
        tone: BaterikuBannerTone.negative,
        title: 'Couldn’t save your profile',
        message:
            'Your details are still here. Check your connection and try again.',
        liveRegion: true,
      );
      primary = BaterikuFooterAction(
        label: 'Try again',
        onPressed: _controller.canSubmit ? _submit : null,
        isLoading: _controller.isBusy,
        loadingAnnouncement: 'Saving your profile',
      );
      secondary = BaterikuFooterAction(
        label: 'Edit profile',
        onPressed: _controller.canEdit ? _editProfile : null,
      );
    } else if (_controller.emailRecovery) {
      // The designer explicitly retained inline field-level email feedback.
      banner = null;
      primary = BaterikuFooterAction(
        label: 'Correct email',
        onPressed: () => _focusAfterBuild(_emailFocus),
      );
      secondary = BaterikuFooterAction(
        label: 'Back to profile',
        onPressed: _editProfile,
      );
    } else {
      banner = null;
      primary = BaterikuFooterAction(
        label: 'Continue',
        onPressed: _controller.canSubmit ? _submit : null,
        isLoading: _controller.isBusy,
        loadingAnnouncement: 'Saving your profile',
      );
      secondary = null;
    }
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (banner != null)
          Padding(
            padding: const EdgeInsets.fromLTRB(
              BaterikuComponentSizes.footerHorizontalInset,
              BaterikuSpace.space16,
              BaterikuComponentSizes.footerHorizontalInset,
              0,
            ),
            child: banner,
          ),
        BaterikuStackedFooter(
          topPadding: banner == null
              ? BaterikuSpace.space12
              : BaterikuSpace.space16,
          primary: primary,
          secondary: secondary,
        ),
      ],
    );
  }
}
