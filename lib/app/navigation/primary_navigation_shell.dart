import 'package:material_ui/material_ui.dart';

import '../../design_system/tokens/bateriku_tokens.dart';
import '../../design_system/widgets/bateriku_navigation.dart';
import 'app_navigation_controller.dart';
import 'app_route.dart';

/// Shared application presentation for the four mutually exclusive root tabs.
/// The router owns selection and authorization. The shell retains visited
/// subtrees, while a new session root discards all cached pages and scroll storage.
class PrimaryNavigationShell extends StatefulWidget {
  const PrimaryNavigationShell({
    super.key,
    required this.controller,
    required this.buildPage,
    required this.onSelected,
    required this.onBack,
  });

  final AppNavigationController controller;
  final Widget Function(BuildContext, NavigationEntry) buildPage;
  final ValueChanged<BaterikuDestination> onSelected;
  final VoidCallback onBack;

  static BaterikuDestination destinationFor(AppRoute route) =>
      switch (route.destination) {
        AppDestination.home => BaterikuDestination.home,
        AppDestination.marketplace => BaterikuDestination.marketplace,
        AppDestination.garage => BaterikuDestination.vehicle,
        AppDestination.account => BaterikuDestination.account,
        _ => throw ArgumentError('Expected a primary destination'),
      };

  static AppRoute routeFor(BaterikuDestination destination) =>
      switch (destination) {
        BaterikuDestination.home => const AppRoute.home(),
        BaterikuDestination.marketplace => const AppRoute.marketplace(),
        BaterikuDestination.vehicle => const AppRoute.garage(),
        BaterikuDestination.account => const AppRoute.account(),
      };

  @override
  State<PrimaryNavigationShell> createState() => _PrimaryNavigationShellState();
}

class _PrimaryNavigationShellState extends State<PrimaryNavigationShell> {
  final _visited = <BaterikuDestination, NavigationEntry>{};
  final _storage = <BaterikuDestination, PageStorageBucket>{};
  (AppNavigationController, int)? _sessionRoot;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: widget.controller,
    builder: (context, _) {
      final sessionRoot = (
        widget.controller,
        widget.controller.entries.first.id,
      );
      if (_sessionRoot != sessionRoot) {
        _sessionRoot = sessionRoot;
        _visited.clear();
        _storage.clear();
      }
      final entry = widget.controller.primaryEntry;
      final selected = PrimaryNavigationShell.destinationFor(entry.route);
      _visited[selected] = entry;
      return PopScope(
        canPop: selected == BaterikuDestination.home,
        onPopInvokedWithResult: (didPop, _) {
          if (!didPop &&
              widget.controller.current.id == entry.id &&
              selected != BaterikuDestination.home) {
            widget.onBack();
          }
        },
        child: Scaffold(
          backgroundColor: BaterikuSemanticColors.surfaceCanvas,
          bottomNavigationBar: BaterikuBottomNavigation(
            selected: selected,
            onSelected: widget.onSelected,
          ),
          // Offstage children retain their state and scroll positions.
          // The active child changes in the same frame as the indicator.
          body: Stack(
            fit: StackFit.expand,
            children: [
              for (final destination in BaterikuDestination.values)
                if (_visited[destination] case final page?)
                  Offstage(
                    key: ValueKey((sessionRoot, destination)),
                    offstage: destination != selected,
                    child: TickerMode(
                      enabled: destination == selected,
                      child: ExcludeFocus(
                        excluding: destination != selected,
                        child: PrimaryScrollController.none(
                          child: PageStorage(
                            bucket: _storage.putIfAbsent(
                              destination,
                              PageStorageBucket.new,
                            ),
                            child: Builder(
                              builder: (context) =>
                                  widget.buildPage(context, page),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
            ],
          ),
        ),
      );
    },
  );
}
