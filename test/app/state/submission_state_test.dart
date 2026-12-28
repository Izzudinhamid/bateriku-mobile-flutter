import 'package:bateriku_ui/app/state/confirmed_session.dart';
import 'package:bateriku_ui/app/state/submission_state.dart';
import 'package:bateriku_ui/screen_state_preview/state_preview_fixtures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ConfirmedSession session;
  late ManualFixtureService<String, SubmissionOutcome<String>> writes;
  late ManualFixtureService<String, SubmissionOutcome<String>> lookups;
  late SubmissionController<String, String> controller;

  setUp(() {
    session = ConfirmedSession(accountId: 'demo-a');
    writes = ManualFixtureService();
    lookups = ManualFixtureService();
    controller = SubmissionController(
      session: session,
      submit: writes.request,
      reconcile: lookups.request,
    );
  });

  tearDown(() {
    controller.dispose();
    session.dispose();
  });

  test(
    'submit blocks repeated activation before and after confirmation',
    () async {
      expect(controller.canSubmit, isTrue);
      final submit = controller.submit('attempt-a');
      expect(controller.state.phase, SubmissionPhase.submitting);
      expect(controller.canSubmit, isFalse);
      await controller.submit('attempt-a');
      await controller.submit('attempt-b');
      expect(writes.pending, hasLength(1));
      writes.pending.single.complete(const SubmissionConfirmed('booking-a'));
      await submit;
      expect(controller.state.confirmedData, 'booking-a');
      expect(controller.canSubmit, isFalse);
      await controller.submit('attempt-a');
      expect(writes.pending, isEmpty);
    },
  );

  test(
    'unknown result requires reconciliation with the original reference',
    () async {
      final submit = controller.submit('attempt-a');
      writes.pending.single.complete(const SubmissionUncertain());
      await submit;
      expect(controller.state.phase, SubmissionPhase.uncertain);
      expect(controller.canSubmit, isFalse);
      expect(controller.canReconcile, isTrue);
      await controller.submit('attempt-a');
      expect(writes.pending, isEmpty);

      final check = controller.reconcile();
      expect(controller.state.phase, SubmissionPhase.reconciling);
      await controller.reconcile();
      expect(lookups.pending, hasLength(1));
      expect(lookups.pending.single.key, 'attempt-a');
      lookups.pending.single.complete(const SubmissionUncertain());
      await check;
      expect(controller.canSubmit, isFalse);

      final nextCheck = controller.reconcile();
      lookups.pending.single.complete(
        const SubmissionConfirmed('existing-booking'),
      );
      await nextCheck;
      expect(controller.state.confirmedData, 'existing-booking');
      expect(controller.canSubmit, isFalse);
    },
  );

  test('explicit retry permission allows the same attempt only', () async {
    final submit = controller.submit('attempt-a');
    writes.pending.single.complete(const SubmissionUncertain());
    await submit;
    final check = controller.reconcile();
    lookups.pending.single.complete(const SubmissionRetryAllowed());
    await check;
    expect(controller.state.phase, SubmissionPhase.retryAllowed);
    await controller.submit('different-attempt');
    expect(writes.pending, isEmpty);
    final retry = controller.submit('attempt-a');
    expect(writes.pending.single.key, 'attempt-a');
    writes.pending.single.complete(const SubmissionConfirmed('one-booking'));
    await retry;
    expect(controller.state.confirmedData, 'one-booking');
  });

  test(
    'throwing transport leaves outcome uncertain and never auto-submits',
    () async {
      final throwing = SubmissionController<String, String>(
        session: session,
        submit: (_, _) async => throw StateError('private transport error'),
        reconcile: (_, _) async => throw StateError('private lookup error'),
      );
      addTearDown(throwing.dispose);
      await throwing.submit('attempt-a');
      expect(throwing.state.phase, SubmissionPhase.uncertain);
      expect(throwing.state.confirmedData, isNull);
      await throwing.reconcile();
      expect(throwing.state.phase, SubmissionPhase.uncertain);
      expect(throwing.canSubmit, isFalse);
    },
  );

  test(
    'denial hides confirmation and blocks submit or reconciliation',
    () async {
      final submit = controller.submit('attempt-a');
      writes.pending.single.complete(const SubmissionDenied());
      await submit;
      expect(controller.state.phase, SubmissionPhase.unauthorized);
      expect(controller.state.confirmedData, isNull);
      expect(controller.canSubmit, isFalse);
      expect(controller.canReconcile, isFalse);
    },
  );

  test(
    'sign-out and same-account replacement reject late confirmations',
    () async {
      for (final nextAccount in ['demo-a', null]) {
        final submit = controller.submit('attempt-a');
        session.replace(nextAccount);
        writes.pending.single.complete(
          const SubmissionConfirmed('old private booking'),
        );
        await submit;
        expect(controller.state.phase, SubmissionPhase.initial);
        expect(controller.state.confirmedData, isNull);
      }
      expect(controller.canSubmit, isFalse);
      await controller.submit('guest-attempt');
      expect(writes.pending, isEmpty);
    },
  );

  test('old reconciliation cannot replace a new account result', () async {
    final first = controller.submit('attempt-a');
    writes.pending.single.complete(const SubmissionUncertain());
    await first;
    final check = controller.reconcile();
    session.replace('demo-b');
    final next = controller.submit('attempt-b');
    writes.pending.single.complete(const SubmissionConfirmed('booking-b'));
    await next;
    lookups.pending.single.complete(const SubmissionConfirmed('booking-a'));
    await check;
    expect(controller.state.confirmedData, 'booking-b');
  });

  test(
    'session change during submitting notification prevents the old write',
    () async {
      controller.addListener(() {
        if (controller.state.phase == SubmissionPhase.submitting) {
          session.replace(null);
        }
      });
      await controller.submit('attempt-a');
      expect(writes.pending, isEmpty);
      expect(controller.state.phase, SubmissionPhase.initial);
    },
  );
}
