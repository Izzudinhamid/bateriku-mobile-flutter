import 'dart:async';

import 'package:material_ui/material_ui.dart';

import '../app/navigation/app_route.dart';
import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_button.dart';
import '../features/onboarding/state/onboarding_entry_controller.dart';
import '../features/onboarding/state/onboarding_otp_controller.dart';
import '../features/onboarding/state/onboarding_protected_controller.dart';
import 'onboarding_phone_preview.dart';
import 'onboarding_session_fixture.dart';

/// Internal diagnostics only. Account settings and production sign-out UX
/// belong to the owning feature and are outside this preview.
class OnboardingSessionPreview extends StatefulWidget {
  const OnboardingSessionPreview({super.key, required this.scenario});

  final SessionPreviewScenario scenario;

  @override
  State<OnboardingSessionPreview> createState() =>
      _OnboardingSessionPreviewState();
}

class _OnboardingSessionPreviewState extends State<OnboardingSessionPreview> {
  final _fixture = OnboardingSessionFixture();
  ProtectedAuthAttempt? _cancelledAttempt;
  late String _result = switch (widget.scenario) {
    SessionPreviewScenario.signOut => 'Sign out, then inspect all four private sections and the cleared route context.',
    SessionPreviewScenario.signIn => 'Sign out Customer A, then sign in as Customer B with the fixture phone and OTP.',
    SessionPreviewScenario.clearPrivate => 'Switch to the confirmed Customer B fixture, inspect the cleared sections, then load B data.',
    SessionPreviewScenario.stale => 'Start delayed account reads, switch or sign out, and complete the held replies.',
    SessionPreviewScenario.renewal => 'Start delayed account reads, renew the current session, then complete the old replies.',
  };
  bool _opening = false;

  @override
  void initState() {
    super.initState();
    unawaited(_fixture.load());
  }

  void _replace(String? account) {
    _fixture.replace(account);
    setState(
      () => _result = 'Session replaced. Previous private state and pending routes cleared.',
    );
  }

  Future<void> _signIn() async {
    if (_opening || _fixture.session.accountId != null) return;
    setState(() => _opening = true);
    try {
      await _fixture.navigation.open(const AppRoute.signIn());
      final attempt = _fixture.coordinator.activeAttempt;
      if (!mounted || attempt == null) return;
      final route = MaterialPageRoute<String>(
        builder: (_) => OnboardingPhonePreview(
          intent: OnboardingAuthIntent.signIn,
          returnToEntryHost: true,
          protectedSession: _fixture.session,
          verifiedCustomer: const OtpReturningCustomer(
            OnboardingSessionFixture.accountB,
          ),
        ),
      );
      final result = await Navigator.of(context).push(route);
      await route.completed;
      if (!mounted) return;
      if (result == null) {
        _fixture.coordinator.cancel(attempt);
        _result = 'Authentication cancelled.';
      } else {
        final outcome = await _fixture.coordinator.confirm(attempt, result);
        if (!mounted) return;
        _result = 'Confirmed sign-in: ${outcome.name}';
        if (_fixture.session.accountId == OnboardingSessionFixture.accountB) {
          await _fixture.load();
        }
      }
    } finally {
      if (mounted) setState(() => _opening = false);
    }
  }

  Future<void> _cancelProtected() async {
    await _fixture.navigation.open(const AppRoute.notifications());
    final attempt = _fixture.coordinator.activeAttempt;
    if (!mounted || attempt == null) return;
    _fixture.coordinator.cancel(attempt);
    setState(() {
      _cancelledAttempt = attempt;
      _result = 'Protected sign-in cancelled. Pending destination cleared.';
    });
  }

  Future<void> _deliverCancelled() async {
    final attempt = _cancelledAttempt;
    if (attempt == null) return;
    final outcome = await _fixture.coordinator.confirm(
      attempt,
      OnboardingSessionFixture.accountA,
    );
    if (mounted) {
      setState(() => _result = 'Late authentication result: ${outcome.name}');
    }
  }

  @override
  void dispose() {
    _fixture.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(
      title: const Text('Session QA'),
      backgroundColor: BaterikuLightColors.surfaceBase,
      surfaceTintColor: Colors.transparent,
      scrolledUnderElevation: 0,
    ),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: Listenable.merge([
          _fixture.session,
          _fixture.navigation,
          ..._fixture.sections.values,
        ]),
        builder: (context, _) => ListView(
          padding: const EdgeInsets.all(BaterikuSpace.space16),
          children: [
            Semantics(
              header: true,
              child: Text(
                widget.scenario.label,
                style: Theme.of(context).textTheme.titleLarge,
              ),
            ),
            const SizedBox(height: BaterikuSpace.space12),
            const Text('Internal fixture · No live account data'),
            const SizedBox(height: BaterikuSpace.space12),
            Semantics(
              header: true,
              child: Text('Session: ${_fixture.customer}'),
            ),
            Text('Session generation: ${_fixture.session.version}'),
            for (final entry in _fixture.sections.entries)
              Text('${entry.key.name}: ${entry.value.state.data ?? 'Cleared'}'),
            Text(
              'Selected vehicle: ${_fixture.navigation.homeContext.vehicleId == null ? 'Cleared' : 'Fixture selected'}',
            ),
            Text(
              'Active booking: ${_fixture.navigation.homeContext.activeBooking == null ? 'Cleared' : 'Fixture selected'}',
            ),
            Text(
              'Pending destination: ${_fixture.navigation.pendingDestination?.destination.name ?? 'None'}',
            ),
            Text('Delayed replies: ${_fixture.pendingReplies}'),
            const SizedBox(height: BaterikuSpace.space12),
            Semantics(liveRegion: true, child: Text(_result)),
            const SizedBox(height: BaterikuSpace.space16),
            for (final (label, action) in <(String, VoidCallback?)>[
              (
                'Sign out Customer A / B',
                _fixture.session.accountId == null
                    ? null
                    : () => _replace(null),
              ),
              (
                'Sign in as Customer B',
                _fixture.session.accountId == null && !_opening
                    ? _signIn
                    : null,
              ),
              (
                'Switch to Customer B · confirmed fixture',
                _fixture.session.accountId == OnboardingSessionFixture.accountA
                    ? () => _replace(OnboardingSessionFixture.accountB)
                    : null,
              ),
              (
                'Renew current session',
                _fixture.session.accountId == null
                    ? null
                    : () => _replace(_fixture.session.accountId),
              ),
              (
                'Load current account data',
                _fixture.session.accountId == null
                    ? null
                    : () => unawaited(_fixture.load()),
              ),
              (
                'Start delayed account reads',
                _fixture.session.accountId == null ||
                        _fixture.pendingReplies > 0
                    ? null
                    : () {
                        unawaited(_fixture.load(delayed: true));
                        setState(
                          () => _result = 'Replies held. Change or renew the session before completing them.',
                        );
                      },
              ),
              (
                'Complete delayed replies',
                _fixture.pendingReplies == 0
                    ? null
                    : () {
                        _fixture.completeDelayed();
                        setState(
                          () => _result = 'Delayed replies delivered. Check the current account state.',
                        );
                      },
              ),
              (
                'Start and cancel protected sign-in',
                _fixture.session.accountId == null ? _cancelProtected : null,
              ),
              (
                'Deliver cancelled authentication result',
                _cancelledAttempt == null ? null : _deliverCancelled,
              ),
            ])
              Padding(
                padding: const EdgeInsets.only(bottom: BaterikuSpace.space12),
                child: BaterikuButton(
                  label: label,
                  variant: ButtonVariant.secondary,
                  onPressed: action,
                ),
              ),
          ],
        ),
      ),
    ),
  );
}
