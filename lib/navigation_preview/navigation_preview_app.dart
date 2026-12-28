import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';

import '../app/navigation/app_navigation_controller.dart';
import '../app/navigation/app_route.dart';
import '../app/navigation/primary_navigation_shell.dart';
import '../design_system/theme/bateriku_theme.dart';
import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_app_header.dart';
import '../design_system/widgets/bateriku_button.dart';
import '../design_system/widgets/bateriku_feedback_state.dart';
import '../design_system/widgets/bateriku_navigation.dart';
import 'navigation_fixtures.dart';

/// Internal test host for the application navigation contracts. Production
/// app and Widget Gallery entry points remain independent of these fixtures.
class NavigationPreviewApp extends StatefulWidget {
  const NavigationPreviewApp({super.key, this.controller});

  final AppNavigationController? controller;

  @override
  State<NavigationPreviewApp> createState() => _NavigationPreviewAppState();
}

class _NavigationPreviewAppState extends State<NavigationPreviewApp> {
  late final _controller =
      widget.controller ?? NavigationFixtures.createController();
  late final _delegate = _PreviewRouterDelegate(_controller);

  @override
  void dispose() {
    _delegate.dispose();
    if (widget.controller == null) _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => MaterialApp.router(
    title: 'Bateriku Navigation QA',
    theme: BaterikuTheme.verifiedLight,
    routerDelegate: _delegate,
  );
}

/// A small Flutter adapter around the shared stack. The preview has no
/// production RouteInformationParser or native deep-link registration.
class _PreviewRouterDelegate extends RouterDelegate<Object>
    with ChangeNotifier, PopNavigatorRouterDelegateMixin<Object> {
  _PreviewRouterDelegate(this.controller) {
    controller.addListener(notifyListeners);
  }

  final AppNavigationController controller;

  var _navigatorKey = GlobalKey<NavigatorState>();
  int? _rootEntryId;

  @override
  GlobalKey<NavigatorState> get navigatorKey => _navigatorKey;

  @override
  Future<void> setNewRoutePath(Object configuration) =>
      SynchronousFuture<void>(null);

  @override
  Future<bool> popRoute() => SynchronousFuture(controller.back());

  @override
  Widget build(BuildContext context) {
    final entries = controller.entries;
    if (_rootEntryId != entries.first.id) {
      // Session replacement creates a new root. Discard the old Navigator
      // subtree so private pages are not retained in an exit transition.
      _rootEntryId = entries.first.id;
      _navigatorKey = GlobalKey<NavigatorState>();
    }
    final primaryIndex = entries.indexOf(controller.primaryEntry);
    return Navigator(
      key: navigatorKey,
      pages: [
        MaterialPage<void>(
          key: ValueKey(entries.first.id),
          child: PrimaryNavigationShell(
            key: ValueKey(entries.first.id),
            controller: controller,
            buildPage: (context, entry) =>
                _PreviewPage(controller: controller, entry: entry),
            onSelected: (destination) => controller.selectPrimary(
              PrimaryNavigationShell.routeFor(destination),
            ),
            onBack: controller.back,
          ),
        ),
        for (final entry in entries.skip(primaryIndex + 1))
          MaterialPage<void>(
            key: ValueKey(entry.id),
            child: _PreviewPage(controller: controller, entry: entry),
          ),
      ],
      onDidRemovePage: (page) {
        // A gesture-driven pop can remove a page from Navigator. A page that
        // the controller already removed must not trigger a second Back.
        final key = page.key;
        if (key is ValueKey<int>) controller.pageRemoved(key.value);
      },
    );
  }

  @override
  void dispose() {
    controller.removeListener(notifyListeners);
    super.dispose();
  }
}

class _PreviewPage extends StatefulWidget {
  const _PreviewPage({required this.controller, required this.entry});

  final AppNavigationController controller;
  final NavigationEntry entry;

  @override
  State<_PreviewPage> createState() => _PreviewPageState();
}

class _PreviewPageState extends State<_PreviewPage> {
  final _focusNodes = <String, FocusNode>{};
  int? _lastRestoration;
  bool get _isHome => widget.entry.route.destination == AppDestination.home;
  AppNavigationController get _navigation => widget.controller;
  AppRoute get _route => widget.entry.route;

  @override
  void initState() {
    super.initState();
    _navigation.addListener(_restoreFocus);
  }

  @override
  void dispose() {
    _navigation.removeListener(_restoreFocus);
    for (final node in _focusNodes.values) {
      node.dispose();
    }
    super.dispose();
  }

  void _restoreFocus() {
    final restoration = _navigation.restoration;
    if (restoration == null ||
        restoration.entryId != widget.entry.id ||
        restoration.sequence == _lastRestoration) {
      return;
    }
    _lastRestoration = restoration.sequence;
    final node = _focusNodes[restoration.focusKey];
    if (node == null) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _navigation.current.id == widget.entry.id) {
        node.requestFocus();
      }
    });
  }

  String get _title => switch (_route.destination) {
    AppDestination.home => 'Navigation QA',
    AppDestination.signIn => 'Sign-in fixture',
    AppDestination.batteryPurchase => 'Battery Purchase fixture',
    AppDestination.receipt => 'Receipt fixture',
    AppDestination.account => 'Account fixture',
    AppDestination.rewards => 'Rewards fixture',
    AppDestination.ordersAndBookings => 'Orders & bookings fixture',
    AppDestination.notifications => 'Notifications fixture',
    AppDestination.tracking => 'Tracking fixture',
    AppDestination.marketplace => 'Marketplace fixture',
    AppDestination.garage => 'My Garage fixture',
    AppDestination.addVehicle => 'Add Vehicle fixture',
    AppDestination.recovery => 'Recovery fixture',
  };

  @override
  Widget build(BuildContext context) => Scaffold(
    body: SafeArea(
      top: false,
      bottom: !_isHome && !widget.entry.isPrimarySelection,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          BaterikuAppHeader(
            title: _title,
            leading: _isHome
                ? null
                : BaterikuHeaderAction(
                    kind: BaterikuHeaderActionKind.back,
                    onPressed: _navigation.back,
                  ),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(BaterikuSpace.space16),
              children: [
                Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: BaterikuSpace.space12,
                  children: _content(context),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );

  Widget _button(String label, VoidCallback action) => BaterikuButton(
    key: ValueKey('preview-action-$label'),
    label: label,
    variant: ButtonVariant.secondary,
    focusNode: _focusNodes.putIfAbsent(label, FocusNode.new),
    onPressed: () {
      // Remember the exact opener even when the tap does not request focus.
      _focusNodes[label]!.requestFocus();
      action();
    },
  );

  Widget _link(String label, AppRoute route) =>
      _button(label, () => _navigation.open(route, returnFocus: label));

  Widget _notification(
    String label,
    RecordReference? reference, {
    bool expired = false,
  }) => _button(
    label,
    () => NavigationFixtures.openNotification(
      _navigation,
      reference == null
          ? null
          : (reference.id, reference.fulfilment.name, expired),
      returnFocus: label,
    ),
  );

  List<Widget> _content(BuildContext context) {
    if (_route.destination != AppDestination.recovery &&
        _navigation.isResolving &&
        _navigation.current.id == widget.entry.id) {
      // Keep the originating page mounted while lookup is pending.
      return [
        Semantics(liveRegion: true, child: const Text('Checking the record…')),
        ..._routeContent(context),
      ];
    }
    return _routeContent(context);
  }

  List<Widget> _routeContent(
    BuildContext context,
  ) => switch (_route.destination) {
    AppDestination.home => _home(context),
    AppDestination.signIn => [
      const Text('Simulate a confirmed sign-in result.'),
      _button(
        'Sign in as demo account A',
        () => _navigation.completeSignIn(NavigationFixtures.accountOne),
      ),
      _button(
        'Sign in as demo account B',
        () => _navigation.completeSignIn(NavigationFixtures.accountTwo),
      ),
      _button('Cancel sign-in', _navigation.back),
    ],
    AppDestination.batteryPurchase => [
      Text('Demo draft: ${_route.draft?.draftId ?? "None"}'),
      Text('Demo vehicle: ${_route.draft?.vehicleId ?? "None"}'),
      _link(
        'Open demo receipt',
        const AppRoute.receipt(NavigationFixtures.roadside),
      ),
    ],
    AppDestination.receipt => [
      ..._recordDetails(),
      _link('Track from receipt', AppRoute.tracking(_route.record!)),
      _button('Back to Home', _navigation.returnHome),
    ],
    AppDestination.account => [
      Text('Demo session: ${_navigation.accountId ?? "Guest"}'),
      _link('Orders & bookings', const AppRoute.ordersAndBookings()),
      _link('My Garage from Account', const AppRoute.garage()),
      _button('Sign out', () => _navigation.replaceSession(null)),
    ],
    AppDestination.ordersAndBookings => [
      const Text(
        'These two fixture records share the same display label and ID.',
      ),
      _link(
        'Battery service · Roadside',
        const AppRoute.tracking(NavigationFixtures.roadside),
      ),
      _link(
        'Battery service · Workshop',
        const AppRoute.tracking(NavigationFixtures.workshop),
      ),
    ],
    AppDestination.notifications => [
      _notification('Open in-app notification', NavigationFixtures.roadside),
      _notification('Open workshop notification', NavigationFixtures.workshop),
      _notification('Open missing record link', NavigationFixtures.missing),
      _notification(
        'Open another account’s record',
        NavigationFixtures.otherAccount,
      ),
      _notification('Open invalid link', null),
      _notification(
        'Open expired link',
        NavigationFixtures.roadside,
        expired: true,
      ),
    ],
    AppDestination.tracking => [
      ..._recordDetails(),
      _button('Back to Home', _navigation.returnHome),
    ],
    AppDestination.marketplace => [
      const Text('Both Marketplace entry points resolve this destination.'),
      _button('Return to origin', _navigation.back),
    ],
    AppDestination.rewards => [
      const Text('Rewards destination fixture.'),
      _button('Return to origin', _navigation.back),
    ],
    AppDestination.garage => [
      const Text('Home and Account resolve the same Garage destination.'),
      _button('Return to origin', _navigation.back),
    ],
    AppDestination.addVehicle => [
      const Text('Vehicle creation is a separate destination.'),
      _button('Return to origin', _navigation.back),
    ],
    AppDestination.recovery => [
      BaterikuFeedbackState(
        variant: BaterikuFeedbackVariant.error,
        title: 'Destination unavailable',
        message: 'This destination could not be opened in the current session.',
        actionLabel: 'Return to origin',
        onAction: _navigation.back,
        liveRegion: true,
      ),
    ],
  };

  List<Widget> _recordDetails() => [
    const Text('Authorized demo record'),
    Text('Record ID: ${_route.record!.id}'),
    Text('Fulfilment: ${_route.record!.fulfilment.name}'),
  ];

  List<Widget> _home(BuildContext context) {
    final home = _navigation.homeContext;
    return [
      Text(
        'Route contract test preview',
        style: Theme.of(context).textTheme.titleLarge,
      ),
      Text('Demo session: ${_navigation.accountId ?? "Guest"}'),
      Wrap(
        spacing: BaterikuSpace.space8,
        runSpacing: BaterikuSpace.space8,
        children: [
          for (final (category, label) in [
            (HomeCategory.roadside, 'Roadside'),
            (HomeCategory.carServices, 'Car Services'),
            (HomeCategory.essential, 'Essential'),
          ])
            BaterikuTab(
              label: label,
              selected: home.category == category,
              onSelected: () => _navigation.updateHomeContext((
                category: category,
                vehicleId: home.vehicleId,
                activeBooking: home.activeBooking,
              )),
            ),
        ],
      ),
      Text('Vehicle context: ${home.vehicleId ?? "None"}'),
      Text('Active booking context: ${home.activeBooking?.id ?? "None"}'),
      _button(
        'Use demo vehicle',
        () => _navigation.updateHomeContext((
          category: home.category,
          vehicleId: 'demo-vehicle',
          activeBooking: home.activeBooking,
        )),
      ),
      if (_navigation.accountId == NavigationFixtures.accountOne)
        _button(
          'Use demo active booking',
          () => _navigation.updateHomeContext((
            category: home.category,
            vehicleId: home.vehicleId,
            activeBooking: NavigationFixtures.roadside,
          )),
        ),
      if (_navigation.accountId == null)
        _link('Open sign-in', const AppRoute.signIn())
      else
        _button('Sign out', () => _navigation.replaceSession(null)),
      _link(
        'Start Battery Purchase',
        AppRoute.batteryPurchase((
          draftId: 'demo-draft',
          vehicleId: home.vehicleId,
        )),
      ),
      _link(
        'Track from Home',
        AppRoute.tracking(home.activeBooking ?? NavigationFixtures.roadside),
      ),
      _link('Explore Marketplace', const AppRoute.marketplace()),
      _link('Open My Garage', const AppRoute.garage()),
      _link('Open Account', const AppRoute.account()),
      _link('Open notification inbox', const AppRoute.notifications()),
      _notification('Simulate phone notification', NavigationFixtures.roadside),
      _notification('Simulate invalid phone link', null),
    ];
  }
}
