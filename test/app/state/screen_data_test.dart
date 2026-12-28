import 'package:bateriku_ui/app/state/confirmed_session.dart';
import 'package:bateriku_ui/app/state/screen_data.dart';
import 'package:bateriku_ui/screen_state_preview/state_preview_fixtures.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  late ManualFixtureService<String, ReadOutcome<String>> service;
  late ConfirmedSession session;
  late ScreenDataController<String, String> controller;

  setUp(() {
    service = ManualFixtureService();
    session = ConfirmedSession(accountId: 'demo-a');
    controller = ScreenDataController(
      loader: service.request,
      session: session,
      retainOnError: true,
      allowOfflineRetention: true,
    );
  });

  tearDown(() {
    controller.dispose();
    session.dispose();
  });

  Future<void> deliver(
    ReadOutcome<String> outcome, {
    String key = 'orders',
  }) async {
    final request = controller.load(key);
    service.pending.last.complete(outcome);
    await request;
  }

  test(
    'initial, loading, confirmed success, refresh and confirmed empty',
    () async {
      expect(controller.state.phase, ReadPhase.initial);
      final first = controller.load('orders');
      expect(controller.state.phase, ReadPhase.loading);
      expect(controller.state.isBusy, isTrue);
      expect(service.pending.single.accountId, 'demo-a');
      service.pending.single.complete(const ReadValue('verified'));
      await first;
      expect(controller.state.currentData, 'verified');

      final refresh = controller.load('orders');
      expect(controller.state.phase, ReadPhase.refreshing);
      expect(controller.state.data, 'verified');
      expect(controller.state.currentData, isNull);
      expect(controller.state.isRetained, isTrue);
      service.pending.single.complete(const ReadEmpty());
      await refresh;
      expect(controller.state.phase, ReadPhase.empty);
      expect(controller.state.data, isNull);
    },
  );

  test(
    'refresh failure retains permitted display data and retry recovers',
    () async {
      await deliver(const ReadValue('verified'));
      await deliver(const ReadFailed(ReadFailure.error));
      expect(controller.state.phase, ReadPhase.error);
      expect(controller.state.data, 'verified');
      expect(controller.state.currentData, isNull);
      await deliver(const ReadValue('updated'));
      expect(controller.state.currentData, 'updated');
    },
  );

  test(
    'offline before a success differs from offline with permitted cache',
    () async {
      await deliver(const ReadFailed(ReadFailure.offline));
      expect(controller.state.phase, ReadPhase.offline);
      expect(controller.state.isRetained, isFalse);
      await deliver(const ReadValue('last confirmed'));
      await deliver(const ReadFailed(ReadFailure.offline));
      expect(controller.state.phase, ReadPhase.offline);
      expect(controller.state.isRetained, isTrue);
      expect(controller.state.data, 'last confirmed');
      expect(controller.state.currentData, isNull);
    },
  );

  test('retention after error and offline is opt-in', () async {
    final isolated = ScreenDataController<String, String>(
      loader: service.request,
    );
    addTearDown(isolated.dispose);
    for (final failure in [ReadFailure.error, ReadFailure.offline]) {
      final load = isolated.load('quote');
      service.pending.single.complete(const ReadValue('last quote'));
      await load;
      final refresh = isolated.load('quote');
      expect(isolated.state.currentData, isNull);
      service.pending.single.complete(ReadFailed(failure));
      await refresh;
      expect(isolated.state.data, isNull);
    }
  });

  for (final (failure, phase) in [
    (ReadFailure.unavailable, ReadPhase.unavailable),
    (ReadFailure.unauthorized, ReadPhase.unauthorized),
    (ReadFailure.unknown, ReadPhase.unknown),
  ]) {
    test('$failure clears prior data and is distinct from empty', () async {
      await deliver(const ReadValue('private details'));
      await deliver(ReadFailed(failure));
      expect(controller.state.phase, phase);
      expect(controller.state.data, isNull);
      expect(controller.state.currentData, isNull);
      await deliver(const ReadValue('authorized retry'));
      expect(controller.state.currentData, 'authorized retry');
    });
  }

  test(
    'older same-key success and error cannot override the newer result',
    () async {
      for (final oldResult in <ReadOutcome<String>>[
        const ReadValue('old'),
        const ReadFailed(ReadFailure.unauthorized),
      ]) {
        final older = controller.load('orders');
        final oldCall = service.pending.single;
        final newer = controller.load('orders');
        service.pending.last.complete(const ReadValue('new'));
        await newer;
        oldCall.complete(oldResult);
        await older;
        expect(controller.state.currentData, 'new');
      }
    },
  );

  test(
    'changing the resource discards previous details and pending replies',
    () async {
      await deliver(const ReadValue('order A'), key: 'a');
      final old = controller.load('a');
      final oldCall = service.pending.single;
      final next = controller.load('b');
      expect(controller.key, 'b');
      expect(controller.state.phase, ReadPhase.loading);
      expect(controller.state.data, isNull);
      oldCall.complete(const ReadValue('order A stale'));
      await old;
      expect(controller.state.phase, ReadPhase.loading);
      service.pending.single.complete(const ReadValue('order B'));
      await next;
      expect(controller.state.currentData, 'order B');
    },
  );

  test(
    'private sections reset on switching or renewing the same session',
    () async {
      for (final account in ['demo-b', 'demo-b']) {
        await deliver(const ReadValue('private result'));
        final load = controller.load('orders');
        final call = service.pending.single;
        session.replace(account);
        expect(controller.key, isNull);
        expect(controller.state.phase, ReadPhase.initial);
        expect(controller.state.data, isNull);
        call.complete(const ReadValue('old-session result'));
        await load;
        expect(controller.state.data, isNull);
      }
    },
  );

  test(
    'a guest cannot start a private read and sign-out drops late data',
    () async {
      final request = controller.load('orders');
      final call = service.pending.single;
      session.replace(null);
      call.complete(const ReadValue('old-account details'));
      await request;
      await controller.load('orders');
      expect(controller.state.phase, ReadPhase.unauthorized);
      expect(controller.state.data, isNull);
      expect(service.pending, isEmpty);
    },
  );

  test(
    'independent public state survives private failure and sign-out',
    () async {
      final public = ScreenDataController<String, String>(
        loader: (_, _) async => const ReadValue('public services'),
      );
      addTearDown(public.dispose);
      await public.load('public');
      await deliver(const ReadFailed(ReadFailure.error));
      session.replace(null);
      expect(public.state.currentData, 'public services');
      expect(controller.state.data, isNull);
    },
  );

  test(
    'reset discards pending replies and unexpected exceptions are safe',
    () async {
      final load = controller.load('orders');
      controller.reset();
      service.pending.single.complete(const ReadValue('old'));
      await load;
      expect(controller.state.phase, ReadPhase.initial);
      final throwing = ScreenDataController<String, String>(
        loader: (_, _) async => throw StateError('private error detail'),
      );
      addTearDown(throwing.dispose);
      await throwing.load('orders');
      expect(throwing.state.phase, ReadPhase.error);
      expect(throwing.state.data, isNull);
    },
  );

  test(
    'session replacement during notification cancels before invoking reader',
    () async {
      controller.addListener(() {
        if (controller.state.phase == ReadPhase.loading) {
          session.replace('demo-b');
        }
      });
      await controller.load('orders');
      expect(service.pending, isEmpty);
      expect(controller.state.phase, ReadPhase.initial);
    },
  );
}
