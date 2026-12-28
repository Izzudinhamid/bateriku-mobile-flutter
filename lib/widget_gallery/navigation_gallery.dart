import 'dart:ui' show SemanticsRole;

import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/assets/bateriku_assets.dart';
import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_app_header.dart';
import '../design_system/widgets/bateriku_bottom_sheet.dart';
import '../design_system/widgets/bateriku_button.dart';
import '../design_system/widgets/bateriku_navigation.dart';
import '../design_system/widgets/bateriku_navigation_rows.dart';
import '../design_system/widgets/bateriku_stacked_footer.dart';
import '../design_system/widgets/bateriku_text_field.dart';
import '../design_system/widgets/bateriku_toggle_controls.dart';

class NavigationGallery extends StatefulWidget {
  const NavigationGallery({super.key});

  @override
  State<NavigationGallery> createState() => _NavigationGalleryState();
}

class _NavigationGalleryState extends State<NavigationGallery> {
  BaterikuDestination _destination = BaterikuDestination.home;
  int _tab = 0;
  int _homeTab = 0;
  bool _longLabels = false;
  bool _hideNavigation = false;

  Future<void> _openDestination(String title) => Navigator.of(context)
      .push<void>(
        MaterialPageRoute<void>(
          builder: (context) => Scaffold(
            body: SafeArea(
              top: false,
              child: Column(
                children: [
                  BaterikuAppHeader(
                    title: title,
                    leading: BaterikuHeaderAction(
                      kind: BaterikuHeaderActionKind.back,
                      onPressed: () => Navigator.pop(context),
                    ),
                  ),
                  const Expanded(
                    child: Center(child: Text('Gallery destination')),
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final width = _longLabels ? 320.0 : double.infinity;
    return ListView(
      padding: const EdgeInsets.all(BaterikuSpace.space16),
      children: [
        Align(
          alignment: Alignment.topCenter,
          child: SizedBox(
            width: width,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: BaterikuSpace.space12,
              children: [
                const _Heading('Navigation'),
                BaterikuSwitch(
                  label: 'Compact layout and long labels',
                  value: _longLabels,
                  onChanged: (value) => setState(() => _longLabels = value),
                ),
                const _Heading('Headers'),
                const Text('Title'),
                BaterikuAppHeader(
                  title: _longLabels
                      ? 'Battery assistance and vehicle service details'
                      : 'Vehicle details',
                  leading: BaterikuHeaderAction(
                    kind: BaterikuHeaderActionKind.back,
                    onPressed: () => _openDestination('Back action preview'),
                  ),
                  trailing: BaterikuHeaderAction(
                    kind: BaterikuHeaderActionKind.cart,
                    onPressed: () => _openDestination('Cart preview'),
                  ),
                ),
                const Text('Side title'),
                BaterikuAppHeader(
                  layout: BaterikuHeaderLayout.sideTitle,
                  title: _longLabels
                      ? 'Notifications and recent booking updates'
                      : 'Updates',
                  leading: BaterikuHeaderAction(
                    kind: BaterikuHeaderActionKind.close,
                    onPressed: () => _openDestination('Close action preview'),
                  ),
                  trailing: BaterikuHeaderAction(
                    kind: BaterikuHeaderActionKind.notification,
                    onPressed: () => _openDestination('Notifications preview'),
                  ),
                ),
                const Text('Empty title'),
                BaterikuAppHeader(
                  layout: BaterikuHeaderLayout.empty,
                  leading: BaterikuHeaderAction(
                    kind: BaterikuHeaderActionKind.close,
                    onPressed: () => _openDestination('Close action preview'),
                  ),
                ),
                const Text('Location and unread alert'),
                BaterikuAppHeader(
                  layout: BaterikuHeaderLayout.location,
                  title: _longLabels
                      ? 'Shah Alam, Selangor, service area preview'
                      : 'Shah Alam, Selangor',
                  locationLabel: 'YOUR LOCATION',
                  onLocationPressed: () => _openDestination('Location preview'),
                  trailing: BaterikuHeaderAction(
                    kind: BaterikuHeaderActionKind.alert,
                    onPressed: () =>
                        _openDestination('Unread notifications preview'),
                  ),
                ),
                const Text('Disabled header actions'),
                const Center(
                  child: Wrap(
                    spacing: BaterikuSpace.space8,
                    children: [
                      BaterikuHeaderAction(
                        kind: BaterikuHeaderActionKind.back,
                        onPressed: null,
                      ),
                      BaterikuHeaderAction(
                        kind: BaterikuHeaderActionKind.close,
                        onPressed: null,
                      ),
                      BaterikuHeaderAction(
                        kind: BaterikuHeaderActionKind.cart,
                        onPressed: null,
                      ),
                      BaterikuHeaderAction(
                        kind: BaterikuHeaderActionKind.notification,
                        onPressed: null,
                      ),
                    ],
                  ),
                ),
                const _Heading('Bottom navigation'),
                BaterikuSwitch(
                  label: 'Empty navigation',
                  value: _hideNavigation,
                  onChanged: (value) => setState(() => _hideNavigation = value),
                ),
                BaterikuBottomNavigation(
                  selected: _hideNavigation ? null : _destination,
                  onSelected: (value) => setState(() => _destination = value),
                  labels: _longLabels
                      ? const {
                          BaterikuDestination.marketplace:
                              'Marketplace and services',
                          BaterikuDestination.vehicle: 'My Garage and vehicles',
                        }
                      : const {},
                ),
                BaterikuButton(
                  label: 'Open selected destination',
                  onPressed: _hideNavigation
                      ? null
                      : () => _openDestination(
                          '${_destination.defaultLabel} preview',
                        ),
                ),
                const _Heading('Shared tabs'),
                Semantics(
                  role: SemanticsRole.tabBar,
                  container: true,
                  explicitChildNodes: true,
                  child: Wrap(
                    spacing: BaterikuSpace.space8,
                    runSpacing: BaterikuSpace.space8,
                    children: [
                      BaterikuTab(
                        label: 'All',
                        selected: _tab == 0,
                        onSelected: () => setState(() => _tab = 0),
                      ),
                      BaterikuTab(
                        label: _longLabels
                            ? 'Continuing service appointments'
                            : 'Upcoming',
                        selected: _tab == 1,
                        onSelected: () => setState(() => _tab = 1),
                      ),
                      const BaterikuTab(
                        label: 'Selected, unavailable',
                        selected: true,
                        onSelected: null,
                      ),
                      const BaterikuTab(
                        label: 'Unavailable',
                        selected: false,
                        onSelected: null,
                      ),
                    ],
                  ),
                ),
                const _Heading('Home service tabs'),
                Semantics(
                  role: SemanticsRole.tabBar,
                  container: true,
                  explicitChildNodes: true,
                  child: Row(
                    spacing: BaterikuSpace.space6,
                    children: [
                      for (final (index, label) in const [
                        'Roadside',
                        'Car Services',
                        'Essential',
                      ].indexed)
                        Expanded(
                          child: BaterikuTab(
                            label: label,
                            selected: _homeTab == index,
                            variant: BaterikuTabVariant.home,
                            onSelected: () => setState(() => _homeTab = index),
                          ),
                        ),
                    ],
                  ),
                ),
                BaterikuButton(
                  label: 'Open selected service tab',
                  onPressed: () => _openDestination(
                    const ['Roadside', 'Car Services', 'Essential'][_homeTab],
                  ),
                ),
                const _Heading('Navigation rows'),
                BaterikuShortcutRow(
                  title: 'My Vouchers',
                  detail: 'View redeemed rewards',
                  onPressed: () => _openDestination('Rewards preview'),
                ),
                BaterikuSettingsRow(
                  title: 'My Garage',
                  detail: 'Honda City · 2023',
                  onPressed: () => _openDestination('Garage preview'),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }
}

class SheetsGallery extends StatefulWidget {
  const SheetsGallery({super.key});

  @override
  State<SheetsGallery> createState() => _SheetsGalleryState();
}

class _SheetsGalleryState extends State<SheetsGallery> {
  final _openers = {
    for (final extent in BaterikuSheetExtent.values) extent: FocusNode(),
  };
  final _keyboardOpener = FocusNode();
  String? _outcome;

  @override
  void dispose() {
    for (final opener in _openers.values) {
      opener.dispose();
    }
    _keyboardOpener.dispose();
    super.dispose();
  }

  Future<void> _open(
    BaterikuSheetExtent extent, {
    bool keyboard = false,
  }) async {
    final result = await BaterikuBottomSheet.show<String>(
      context,
      // Keep the dismissal target testable while the scrim paint is open.
      barrierColor: Colors.transparent,
      opener: keyboard ? _keyboardOpener : _openers[extent],
      sheet: BaterikuBottomSheet(
        title: keyboard ? 'Keyboard and scrolling' : 'Check your battery',
        subtitle: 'Peace of mind for your next journey.',
        summary: 'Visit a Bateriku outlet for a quick battery check and advice on the right next step.',
        initialExtent: extent,
        illustration: SvgPicture.asset(
          BaterikuAssets.successIllustration,
          width: BaterikuComponentSizes.statusIllustrationMinimum,
          excludeFromSemantics: true,
        ),
        content: keyboard
            ? const Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: BaterikuSpace.space12,
                children: [
                  BaterikuTextField(
                    label: 'Vehicle notes',
                    placeholder: 'Enter a note',
                  ),
                  Text(
                    'Scroll to reach the actions when the keyboard is open.',
                  ),
                  Text('This preview uses sample information.'),
                ],
              )
            : null,
        primary: BaterikuFooterAction(
          label: keyboard ? 'Done' : 'Find nearest outlet',
          onPressed: () => Navigator.of(context).pop('Primary action selected'),
        ),
        secondaryLabel: 'Maybe later',
      ),
    );
    if (mounted) setState(() => _outcome = result ?? 'Sheet dismissed');
  }

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(BaterikuSpace.space16),
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: BaterikuSpace.space12,
        children: [
          const _Heading('Sheets'),
          for (final (extent, name) in const [
            (BaterikuSheetExtent.compact, 'Compact'),
            (BaterikuSheetExtent.medium, 'Medium'),
            (BaterikuSheetExtent.expanded, 'Expanded'),
          ])
            BaterikuButton(
              label: 'Open $name sheet',
              variant: ButtonVariant.secondary,
              focusNode: _openers[extent],
              onPressed: () => _open(extent),
            ),
          BaterikuButton(
            label: 'Open keyboard and scrolling example',
            variant: ButtonVariant.secondary,
            focusNode: _keyboardOpener,
            onPressed: () =>
                _open(BaterikuSheetExtent.expanded, keyboard: true),
          ),
          if (_outcome case final outcome?)
            Semantics(liveRegion: true, child: Text(outcome)),
        ],
      ),
    ],
  );
}

class _Heading extends StatelessWidget {
  const _Heading(this.label);

  final String label;

  @override
  Widget build(BuildContext context) => Semantics(
    header: true,
    child: Text(label, style: Theme.of(context).textTheme.titleMedium),
  );
}
