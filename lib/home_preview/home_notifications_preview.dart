import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/assets/bateriku_assets.dart';
import '../design_system/theme/bateriku_theme.dart';
import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_button.dart';
import '../design_system/widgets/bateriku_cards.dart';
import '../design_system/widgets/bateriku_control_action.dart';
import '../features/onboarding/screens/onboarding_sign_in_gate.dart';

/// N01, N02, N03 are supporting Home review endpoints. These original Figma
/// sample notifications are synthetic, and no production inbox is queried.
class HomeNotificationsPreview extends StatefulWidget {
  const HomeNotificationsPreview({
    super.key,
    required this.showExamples,
    required this.allRead,
    required this.onMarkAllRead,
  });

  final bool showExamples;
  final bool allRead;
  final VoidCallback onMarkAllRead;

  @override
  State<HomeNotificationsPreview> createState() =>
      _HomeNotificationsPreviewState();
}

typedef _Notification = ({
  String heading,
  String title,
  String message,
  String date,
  String? icon,
  bool unread,
  bool purchase,
});

const _examples = <_Notification>[
  (
    heading: 'Today · 18 Nov 2026',
    title: 'Service booking confirmed',
    message: 'Periodical Service is confirmed for 28 Nov at 10:00 AM.',
    date: '18 Nov 2026 · 10:30 AM',
    icon: BaterikuAssets.wrenchIcon,
    unread: true,
    purchase: false,
  ),
  (
    heading: 'Yesterday · 17 Nov 2026',
    title: 'Battery replacement completed',
    message: 'Your replacement is complete. Receipt is ready to view.',
    date: '17 Nov 2026 · 5:42 PM',
    icon: BaterikuAssets.batteryIcon,
    unread: false,
    purchase: false,
  ),
  (
    heading: '',
    title: 'Tyre installation completed',
    message: 'Your tyre installation service has been completed.',
    date: '17 Nov 2026 · 11:08 AM',
    icon: BaterikuAssets.homeNotificationTyre,
    unread: false,
    purchase: false,
  ),
  (
    heading: 'Earlier',
    title: 'Maintenance reminder',
    message: 'Review your vehicle mileage and plan your next service.',
    date: '14 Nov 2026 · 8:00 AM',
    icon: BaterikuAssets.calendarIcon,
    unread: false,
    purchase: false,
  ),
  (
    heading: '4 Nov 2026',
    title: 'Battery order placed',
    message: 'Your battery order BAT-20481 has been placed.',
    date: '4 Nov 2026 · 10:33 AM (+08:00)',
    icon: BaterikuAssets.batteryIcon,
    unread: true,
    purchase: true,
  ),
];

class _HomeNotificationsPreviewState extends State<HomeNotificationsPreview> {
  bool _unreadOnly = false;
  late bool _allRead = widget.allRead;

  void _markAllRead() {
    if (_allRead || !widget.showExamples) return;
    setState(() => _allRead = true);
    widget.onMarkAllRead();
  }

  @override
  Widget build(BuildContext context) {
    final unreadCount = _allRead ? 0 : _examples.where((n) => n.unread).length;
    final items = widget.showExamples
        ? _examples
              .where((n) => !_unreadOnly || (!_allRead && n.unread))
              .toList()
        : const <_Notification>[];
    return Scaffold(
      backgroundColor: BaterikuSemanticColors.surfaceCanvas,
      body: SafeArea(
        child: Column(
          children: [
            OnboardingProtectedHeader(
              title: 'Notifications',
              onBack: () => Navigator.of(context).pop(),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(BaterikuSpace.space16),
                children: [
                  if (widget.showExamples) ...[
                    Wrap(
                      spacing: BaterikuSpace.space8,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        _Filter(
                          label: 'All (5)',
                          minimumWidth: 76,
                          selected: !_unreadOnly,
                          onPressed: () => setState(() => _unreadOnly = false),
                        ),
                        _Filter(
                          label: 'Unread ($unreadCount)',
                          minimumWidth: 103,
                          selected: _unreadOnly,
                          onPressed: () => setState(() => _unreadOnly = true),
                        ),
                        BaterikuControlAction(
                          onActivate: unreadCount == 0 ? null : _markAllRead,
                          builder: (context, focused) => Semantics(
                            button: true,
                            enabled: unreadCount > 0,
                            onTap: unreadCount > 0 ? _markAllRead : null,
                            label: 'Mark all read',
                            excludeSemantics: true,
                            child: Container(
                              constraints: const BoxConstraints(minHeight: 44),
                              alignment: Alignment.centerLeft,
                              width: 96,
                              decoration: focused
                                  ? BoxDecoration(
                                      border: Border.all(
                                        color:
                                            BaterikuSemanticColors.borderFocus,
                                      ),
                                    )
                                  : null,
                              child: Text(
                                'Mark all read',
                                style: BaterikuTypography.captionEmphasis
                                    .toTextStyle(
                                      color: unreadCount > 0
                                          ? BaterikuSemanticColors.borderFocus
                                          : BaterikuSemanticColors
                                                .textSecondary,
                                    ),
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: BaterikuSpace.space12),
                    Text(
                      'Your recent updates',
                      style: BaterikuTypography.captionDefault.toTextStyle(
                        color: BaterikuSemanticColors.textSecondary,
                      ),
                    ),
                  ],
                  if (items.isEmpty) ...[
                    const SizedBox(height: BaterikuSpace.space16),
                    Text(
                      widget.showExamples
                          ? 'No unread notifications'
                          : 'No notifications yet',
                      style: BaterikuTypography.headingCompact.toTextStyle(),
                    ),
                    if (!widget.showExamples)
                      const Text(
                        'Order, booking and rewards updates will appear here.',
                      ),
                  ],
                  for (final item in items) ...[
                    if (item.heading.isNotEmpty)
                      Padding(
                        padding: const EdgeInsets.symmetric(
                          vertical: BaterikuSpace.space16,
                        ),
                        child: Text(
                          item.heading,
                          style: BaterikuTypography.captionEmphasis.toTextStyle(
                            color: BaterikuSemanticColors.textSecondary,
                          ),
                        ),
                      ),
                    Padding(
                      padding: const EdgeInsets.only(
                        bottom: BaterikuSpace.space12,
                      ),
                      child: _NotificationRow(
                        item: item,
                        unread: !_allRead && item.unread,
                        onPressed: item.purchase
                            ? () => Navigator.of(context).push(
                                MaterialPageRoute<void>(
                                  builder: (_) => const _PurchaseNotification(),
                                ),
                              )
                            : null,
                      ),
                    ),
                  ],
                  if (widget.showExamples)
                    const Text('Sample notifications for design review only.'),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _Filter extends StatelessWidget {
  const _Filter({
    required this.label,
    required this.selected,
    required this.onPressed,
    required this.minimumWidth,
  });
  final String label;
  final bool selected;
  final double minimumWidth;
  final VoidCallback onPressed;
  @override
  Widget build(BuildContext context) => BaterikuControlAction(
    onActivate: onPressed,
    builder: (context, focused) => Semantics(
      selected: selected,
      button: true,
      label: label,
      onTap: onPressed,
      excludeSemantics: true,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 44),
        child: Align(
          widthFactor: 1,
          heightFactor: 1,
          child: Container(
            constraints: BoxConstraints(minHeight: 35, minWidth: minimumWidth),
            padding: const EdgeInsets.symmetric(
              horizontal: BaterikuSpace.space12,
            ),
            decoration: BoxDecoration(
              color: selected
                  ? BaterikuNavigationColors.navigationSelectedSurface
                  : BaterikuLightColors.surfaceBase,
              borderRadius: BorderRadius.circular(30),
              border: Border.all(
                color: focused
                    ? BaterikuSemanticColors.borderFocus
                    : BaterikuNavigationColors.navigationDivider,
              ),
            ),
            child: Center(
              widthFactor: 1,
              heightFactor: 1,
              child: Text(
                label,
                style: BaterikuTypography.captionEmphasis.toTextStyle(
                  color: selected
                      ? BaterikuSemanticColors.borderFocus
                      : BaterikuSemanticColors.textSecondary,
                ),
              ),
            ),
          ),
        ),
      ),
    ),
  );
}

class _NotificationRow extends StatelessWidget {
  const _NotificationRow({
    required this.item,
    required this.unread,
    this.onPressed,
  });
  final _Notification item;
  final bool unread;
  final VoidCallback? onPressed;

  @override
  Widget build(BuildContext context) => BaterikuControlAction(
    onActivate: onPressed,
    builder: (context, focused) => Semantics(
      label:
          '${unread ? 'Unread' : 'Read'} notification. ${item.title}. ${item.message}. ${item.date}',
      button: onPressed != null,
      onTap: onPressed,
      excludeSemantics: true,
      child: Container(
        padding: const EdgeInsets.all(BaterikuSpace.space12),
        decoration: BoxDecoration(
          color: unread
              ? const Color(0xFFF7FBEF)
              : BaterikuLightColors.surfaceBase,
          borderRadius: BorderRadius.circular(BaterikuRadius.radius16),
          border: Border.all(
            color: focused
                ? BaterikuSemanticColors.borderFocus
                : BaterikuNavigationColors.navigationDivider,
          ),
        ),
        child: Row(
          spacing: BaterikuSpace.space12,
          children: [
            if (item.icon case final icon?)
              Container(
                width: 40,
                height: 40,
                decoration: BoxDecoration(
                  color: BaterikuNavigationColors.navigationSelectedSurface,
                  borderRadius: BorderRadius.circular(BaterikuRadius.radius12),
                ),
                alignment: Alignment.center,
                child: SvgPicture.asset(
                  icon,
                  width: 24,
                  height: 24,
                  excludeFromSemantics: true,
                ),
              ),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                spacing: BaterikuSpace.space4,
                children: [
                  Text(
                    item.title,
                    style: BaterikuTypography.labelField.toTextStyle(),
                  ),
                  Text(
                    item.message,
                    style: BaterikuTypography.captionDefault.toTextStyle(
                      color: BaterikuSemanticColors.textSecondary,
                    ),
                  ),
                  Text(
                    item.date,
                    style: BaterikuTypography.captionDefault.toTextStyle(
                      color: BaterikuSemanticColors.textSecondary,
                    ),
                  ),
                  if (unread)
                    Text(
                      'Unread',
                      style: BaterikuTypography.captionEmphasis.toTextStyle(
                        color: BaterikuSemanticColors.borderFocus,
                      ),
                    ),
                ],
              ),
            ),
            if (onPressed != null) const Text('›'),
          ],
        ),
      ),
    ),
  );
}

class _PurchaseNotification extends StatelessWidget {
  const _PurchaseNotification();
  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: BaterikuSemanticColors.surfaceCanvas,
    body: SafeArea(
      child: Column(
        children: [
          OnboardingProtectedHeader(
            title: 'Notification details',
            onBack: () => Navigator.of(context).pop(),
          ),
          Expanded(
            child: ListView(
              padding: const EdgeInsets.all(BaterikuSpace.space16),
              children: [
                Text(
                  'Purchase update',
                  style: BaterikuTypography.captionDefault.toTextStyle(
                    color: BaterikuSemanticColors.textSecondary,
                  ),
                ),
                Text(
                  'Battery order placed',
                  style: BaterikuTypography.headingCompact.toTextStyle(),
                ),
                const Text('4 Nov 2026 · 10:33 AM (+08:00)'),
                const SizedBox(height: BaterikuSpace.space16),
                const Text('Your battery order has been placed.'),
                const Text(
                  'We have received your purchase request. You can review the order information and follow any further updates from your account.',
                ),
                const SizedBox(height: BaterikuSpace.space16),
                Text(
                  'Purchase details',
                  style: BaterikuTypography.headingCompact.toTextStyle(),
                ),
                const BaterikuSummaryRow(
                  label: 'Reference',
                  amount: 'BAT-20481',
                ),
                const BaterikuSummaryRow(
                  label: 'Service',
                  amount: 'Delkor 46B24L 45Ah',
                ),
                const BaterikuSummaryRow(
                  label: 'Vehicle',
                  amount: 'Perodua Myvi · ZZQ 0000',
                ),
                const BaterikuSummaryRow(
                  label: 'Status',
                  amount: 'Order placed',
                ),
                const SizedBox(height: BaterikuSpace.space16),
                const BaterikuButton(label: 'View purchase', onPressed: null),
                const Text('Sample content · not a real order or live update.'),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
