import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/navigation/app_route.dart';
import '../../app/state/screen_data.dart';
import '../../design_system/assets/bateriku_assets.dart';
import '../../design_system/tokens/bateriku_tokens.dart';
import '../../design_system/theme/bateriku_theme.dart';
import '../../design_system/widgets/bateriku_button.dart';
import '../../design_system/widgets/bateriku_feedback.dart';
import '../../design_system/widgets/bateriku_navigation.dart';
import '../../design_system/widgets/bateriku_navigation_rows.dart';
import 'state/account_controller.dart';

/// Account A00, A01 and A02. Its session and route callbacks are provided by
/// the application host; no authentication or downstream feature is owned here.
class AccountScreen extends StatelessWidget {
  const AccountScreen({
    super.key,
    required this.controller,
    required this.onNavigate,
    required this.onDestination,
    this.showBottomNavigation = true,
    required this.onSessionRecovery,
    required this.onSignOut,
    this.developmentControls,
  });

  final AccountController controller;
  final ValueChanged<AppRoute> onNavigate;
  final ValueChanged<BaterikuDestination> onDestination;
  final bool showBottomNavigation;
  final VoidCallback onSessionRecovery;
  final VoidCallback onSignOut;
  final Widget? developmentControls;

  @override
  Widget build(BuildContext context) => Scaffold(
    backgroundColor: BaterikuSemanticColors.surfaceCanvas,
    bottomNavigationBar: showBottomNavigation
        ? BaterikuBottomNavigation(
            selected: BaterikuDestination.account,
            onSelected: onDestination,
          )
        : null,
    body: SafeArea(
      bottom: false,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Padding(
            padding: const EdgeInsets.symmetric(
              horizontal: BaterikuSpace.space16,
              vertical: BaterikuSpace.space12,
            ),
            child: ConstrainedBox(
              constraints: const BoxConstraints(
                minHeight: BaterikuComponentSizes.navigationRowIconExtent,
              ),
              child: Align(
                alignment: AlignmentDirectional.centerStart,
                child: Semantics(
                  header: true,
                  child: Text(
                    'Account',
                    style: BaterikuTypography.headingScreen.toTextStyle(
                      color: BaterikuSemanticColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: Listenable.merge([
                controller.session,
                controller.summary,
              ]),
              builder: (context, _) {
                final summary = controller.summary.state;
                final data = summary.currentData;
                return ListView(
                  padding: EdgeInsets.fromLTRB(
                    BaterikuSpace.space16,
                    controller.isGuest
                        ? BaterikuSpace.space16
                        : BaterikuSpace.space12,
                    BaterikuSpace.space16,
                    BaterikuSpace.space16,
                  ),
                  children: [
                    if (controller.isGuest)
                      AccountPanel(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: BaterikuSpace.space12,
                          children: [
                            const Align(
                              alignment: AlignmentDirectional.centerStart,
                              child: AccountIconTile(
                                icon: BaterikuAssets.rewardsIcon,
                              ),
                            ),
                            const AccountHeading(
                              title: 'Your Bateriku account',
                              message: 'Sign in to manage your vehicles, bookings, and BPoint.',
                            ),
                            BaterikuButton(
                              label: 'Sign in or create an account',
                              onPressed: () =>
                                  onNavigate(const AppRoute.signIn()),
                            ),
                          ],
                        ),
                      )
                    else ...[
                      if (data != null)
                        AccountPanel(
                          child: Row(
                            spacing: BaterikuSpace.space12,
                            children: [
                              const AccountIconTile(
                                icon: BaterikuAssets.checkCircleIcon,
                                soft: true,
                              ),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Your Bateriku account',
                                      style: BaterikuTypography.headingSmall
                                          .toTextStyle(),
                                    ),
                                    Text(
                                      'Signed in',
                                      style: BaterikuTypography.captionDefault
                                          .toTextStyle(
                                            color: BaterikuSemanticColors
                                                .textSecondary,
                                          ),
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        )
                      else
                        AccountReadFeedback(
                          phase: summary.phase,
                          subject: 'Account',
                          onRetry: controller.loadSummary,
                          onSessionRecovery: onSessionRecovery,
                        ),
                      const SizedBox(height: BaterikuSpace.space16),
                      BaterikuShortcutRow(
                        title: 'Rewards',
                        detail: data == null
                            ? 'View your rewards'
                            : '${data.points} BPoint available',
                        icon: BaterikuAssets.rewardsIcon,
                        onPressed: () => onNavigate(const AppRoute.rewards()),
                      ),
                      const SizedBox(height: BaterikuSpace.space8),
                      BaterikuShortcutRow(
                        title: 'My Garage',
                        detail: 'Manage your vehicles',
                        icon: BaterikuAssets.settingsVehicleIcon,
                        onPressed: () => onNavigate(const AppRoute.garage()),
                      ),
                      const SizedBox(height: BaterikuSpace.space8),
                      BaterikuShortcutRow(
                        title: 'Notifications',
                        detail: 'See order and service updates',
                        icon: BaterikuAssets.headerNotificationIcon,
                        onPressed: () =>
                            onNavigate(const AppRoute.notifications()),
                      ),
                      const SizedBox(height: BaterikuSpace.space16),
                      BaterikuShortcutRow(
                        title: 'Orders & bookings',
                        detail: data?.newCustomer == true
                            ? 'View your order and booking history'
                            : 'Track purchases and service requests',
                        icon: BaterikuAssets.clockIcon,
                        onPressed: () =>
                            onNavigate(const AppRoute.ordersAndBookings()),
                      ),
                      const SizedBox(height: BaterikuSpace.space16),
                      BaterikuButton(
                        label: 'Sign out',
                        variant: ButtonVariant.ghost,
                        alignArrowToEnd: true,
                        onPressed: onSignOut,
                      ),
                    ],
                    if (developmentControls != null) ...[
                      const SizedBox(height: BaterikuSpace.space24),
                      developmentControls!,
                    ],
                  ],
                );
              },
            ),
          ),
        ],
      ),
    ),
  );
}

/// Feature-owned compositions shared by the approved Account frames.
class AccountPanel extends StatelessWidget {
  const AccountPanel({
    super.key,
    required this.child,
    this.radius = BaterikuRadius.radius16,
    this.bordered = true,
  });

  final Widget child;
  final double radius;
  final bool bordered;

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: BaterikuLightColors.surfaceBase,
      borderRadius: BorderRadius.circular(radius),
      border: bordered
          ? Border.all(color: BaterikuNavigationColors.navigationDivider)
          : null,
    ),
    child: Padding(
      padding: EdgeInsets.all(
        BaterikuSpace.space16 + (bordered ? BaterikuStroke.stroke1 : 0),
      ),
      child: child,
    ),
  );
}

class AccountIconTile extends StatelessWidget {
  const AccountIconTile({
    super.key,
    required this.icon,
    this.soft = false,
    this.extent = BaterikuComponentSizes.fieldBaselineHeight,
  });

  final String icon;
  final bool soft;
  final double extent;

  @override
  Widget build(BuildContext context) => Container(
    width: extent,
    height: extent,
    alignment: Alignment.center,
    decoration: BoxDecoration(
      color: soft
          ? BaterikuSemanticColors.surfaceSoft
          : BaterikuBookingColors.selectedFill,
      borderRadius: BorderRadius.circular(BaterikuRadius.radius12),
    ),
    child: SvgPicture.asset(
      icon,
      width: BaterikuSpace.space24,
      height: BaterikuSpace.space24,
      excludeFromSemantics: true,
    ),
  );
}

class AccountHeading extends StatelessWidget {
  const AccountHeading({super.key, required this.title, required this.message});

  final String title;
  final String message;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: BaterikuSpace.space8,
    children: [
      Semantics(
        header: true,
        child: Text(
          title,
          style: BaterikuTypography.headingScreen.toTextStyle(),
        ),
      ),
      Text(
        message,
        style: BaterikuTypography.bodyDefault.toTextStyle(
          color: BaterikuSemanticColors.textSecondary,
        ),
      ),
    ],
  );
}

/// Shared UI-11 read outcome presentation, with explicit stale-data labelling.
/// No unknown or failed result can be presented as confirmed empty.
class AccountReadFeedback extends StatelessWidget {
  const AccountReadFeedback({
    super.key,
    required this.phase,
    required this.subject,
    required this.onRetry,
    required this.onSessionRecovery,
    this.retained = false,
  });

  final ReadPhase phase;
  final String subject;
  final VoidCallback onRetry;
  final VoidCallback onSessionRecovery;
  final bool retained;

  @override
  Widget build(BuildContext context) {
    final busy =
        phase == ReadPhase.initial ||
        phase == ReadPhase.loading ||
        phase == ReadPhase.refreshing;
    final unauthorized = phase == ReadPhase.unauthorized;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: BaterikuSpace.space8,
      children: [
        BaterikuNotice(
          kind: busy || retained
              ? BaterikuNoticeKind.neutral
              : BaterikuNoticeKind.error,
          title: busy
              ? (retained ? 'Refreshing $subject…' : 'Loading $subject…')
              : unauthorized
              ? 'Sign in again'
              : phase == ReadPhase.offline
              ? '$subject · Offline'
              : '$subject couldn’t load',
          message: busy
              ? (retained
                    ? 'Showing previously loaded details.'
                    : 'Please wait.')
              : unauthorized
              ? 'Sign in to access your account.'
              : retained
              ? 'Showing previously loaded details. Refresh before opening a record.'
              : 'Please try again.',
          liveRegion: true,
        ),
        if (!busy)
          BaterikuButton(
            label: unauthorized ? 'Sign in again' : 'Try again',
            variant: ButtonVariant.secondary,
            onPressed: unauthorized ? onSessionRecovery : onRetry,
          ),
      ],
    );
  }
}
