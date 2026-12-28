import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/navigation/app_route.dart';
import '../../app/state/screen_data.dart';
import '../../design_system/assets/bateriku_assets.dart';
import '../../design_system/theme/bateriku_theme.dart';
import '../../design_system/tokens/bateriku_tokens.dart';
import '../../design_system/widgets/bateriku_app_header.dart';
import '../../design_system/widgets/bateriku_button.dart';
import '../../design_system/widgets/bateriku_control_action.dart';
import '../../design_system/widgets/bateriku_feedback.dart';
import '../../design_system/widgets/bateriku_feedback_state.dart';
import '../../design_system/widgets/bateriku_navigation.dart';
import 'home_service_grid.dart';
import 'home_discovery.dart';
import 'state/home_dashboard_controller.dart';

/// H01–H06, 386:2653/2831 and the Home handoff. Routing and availability
/// remain host-owned; this widget never accesses a service or customer API.
class HomeDashboardScreen extends StatelessWidget {
  const HomeDashboardScreen({
    super.key,
    required this.controller,
    required this.onLocation,
    required this.onVehicle,
    required this.onHelp,
    required this.onNotifications,
    required this.onService,
    required this.onDestination,
    this.showBottomNavigation = true,
    required this.onBooking,
    required this.onActiveBookings,
    this.scrollController,
    this.partnerOffers = const [],
    this.branches = const [],
    this.onPartner,
    this.onBranch,
    this.onReminder,
  });
  final HomeDashboardController controller;
  final VoidCallback onLocation,
      onVehicle,
      onHelp,
      onNotifications,
      onActiveBookings;
  final ValueChanged<HomeService> onService;
  final ValueChanged<BaterikuDestination> onDestination;
  final bool showBottomNavigation;
  final ValueChanged<RecordReference> onBooking;
  final ScrollController? scrollController;
  final List<HomePartnerOffer> partnerOffers;
  final List<HomeBranch> branches;
  final ValueChanged<HomePartnerOffer>? onPartner;
  final ValueChanged<HomeBranch>? onBranch;
  final ValueChanged<HomeVehicle>? onReminder;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller,
    builder: (context, _) {
      // On the constrained enlarged-text engineering specimen, make urgent
      // assistance reachable immediately after the greeting. Normal Home
      // retains the Figma header then assistance ordering.
      final prioritizeHelp =
          MediaQuery.sizeOf(context).width <= 360 &&
          MediaQuery.textScalerOf(context).scale(21) >= 31.5;
      return Scaffold(
        backgroundColor: BaterikuSemanticColors.surfaceCanvas,
        bottomNavigationBar: showBottomNavigation
            ? BaterikuBottomNavigation(
                selected: BaterikuDestination.home,
                onSelected: onDestination,
              )
            : null,
        body: SafeArea(
          bottom: false,
          child: ListView(
            controller: scrollController,
            padding: const EdgeInsets.only(
              top: BaterikuSpace.space16,
              bottom: BaterikuSpace.space24,
            ),
            children: [
              for (final child in <Widget>[
                _WelcomeHeader(
                  location: controller.location?.title,
                  unread: controller.hasUnread,
                  onLocation: onLocation,
                  onNotifications: onNotifications,
                  priorityHelp: prioritizeHelp
                      ? _UrgentHelp(onHelp: onHelp, actionFirst: true)
                      : null,
                ),
                // The approved handoff explicitly requires urgent help directly below
                // the header, before bookings and promotion (APP-08 / HOME-AC06).
                if (!prioritizeHelp) ...[
                  const SizedBox(height: BaterikuSpace.space16),
                  _UrgentHelp(onHelp: onHelp),
                ],
                const SizedBox(height: BaterikuSpace.space16),
                _vehicleSection(),
                if (!controller.isGuest) ...[
                  if (controller.featuredBooking case final booking?) ...[
                    const SizedBox(height: BaterikuSpace.space16),
                    _BookingSummary(
                      booking: booking,
                      retained: controller.bookings.state.isRetained,
                      onPressed: controller.bookings.state.currentData == null
                          ? null
                          : () => onBooking(booking.reference),
                    ),
                    if (controller.activeBookings.length > 1) ...[
                      const SizedBox(height: BaterikuSpace.space8),
                      BaterikuButton(
                        label: 'View all (${controller.activeBookings.length})',
                        variant: ButtonVariant.secondary,
                        onPressed: controller.bookings.state.currentData == null
                            ? null
                            : onActiveBookings,
                      ),
                    ],
                  ],
                  if (_hasFailure(controller.bookings.state.phase)) ...[
                    const SizedBox(height: BaterikuSpace.space12),
                    _SectionRecovery(
                      title: 'Active bookings',
                      phase: controller.bookings.state.phase,
                      retained: controller.bookings.state.isRetained,
                      onRetry: controller.retryBookings,
                    ),
                  ] else if (controller.bookings.state.isBusy &&
                      controller.featuredBooking == null) ...[
                    const SizedBox(height: BaterikuSpace.space12),
                    const _LoadingSection(label: 'Loading active bookings…'),
                  ],
                  if (_hasFailure(controller.unread.state.phase)) ...[
                    const SizedBox(height: BaterikuSpace.space12),
                    _SectionRecovery(
                      title: 'Notifications',
                      phase: controller.unread.state.phase,
                      retained: false,
                      onRetry: controller.retryUnread,
                    ),
                  ],
                ],
                const SizedBox(height: BaterikuSpace.space16),
                HomeServiceGrid(
                  category: controller.category,
                  onCategory: controller.selectCategory,
                  onService: onService,
                ),
                if (branches.isNotEmpty && onBranch != null) ...[
                  const SizedBox(height: BaterikuSpace.space16),
                  HomeDiscoverySection(branches: branches, onBranch: onBranch!),
                ],
              ])
                Padding(
                  padding: const EdgeInsets.symmetric(
                    horizontal: BaterikuSpace.space16,
                  ),
                  child: child,
                ),
              if (partnerOffers.isNotEmpty && onPartner != null) ...[
                const SizedBox(height: BaterikuSpace.space16),
                HomePartnerCarousel(
                  offers: partnerOffers,
                  onPartner: onPartner!,
                ),
              ],
              Padding(
                padding: const EdgeInsets.fromLTRB(
                  BaterikuSpace.space16,
                  BaterikuSpace.space16,
                  BaterikuSpace.space16,
                  0,
                ),
                child: BaterikuButton(
                  label: 'Explore Marketplace',
                  variant: ButtonVariant.secondary,
                  onPressed: () =>
                      onDestination(BaterikuDestination.marketplace),
                ),
              ),
            ],
          ),
        ),
      );
    },
  );

  bool _hasFailure(ReadPhase phase) => switch (phase) {
    ReadPhase.error ||
    ReadPhase.offline ||
    ReadPhase.unavailable ||
    ReadPhase.unauthorized ||
    ReadPhase.unknown => true,
    _ => false,
  };

  Widget _vehicleSection() {
    final state = controller.vehicles.state;
    if (controller.isGuest) {
      return _VehicleSummary(
        title: 'Your vehicle',
        action: 'Add your vehicle  →',
        onPressed: onVehicle,
      );
    }
    if (state.isBusy && state.data == null ||
        state.phase == ReadPhase.initial) {
      return const _LoadingSection(label: 'Loading your vehicle…');
    }
    if (_hasFailure(state.phase) && !state.isRetained) {
      return _SectionRecovery(
        title: 'Your vehicle',
        phase: state.phase,
        retained: false,
        onRetry: controller.retryVehicles,
      );
    }
    final vehicle = controller.vehicle;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: BaterikuSpace.space8,
      children: [
        _VehicleSummary(
          title: vehicle?.title ?? 'No vehicle added',
          action: state.isRetained
              ? 'Saved vehicle · cached information'
              : vehicle == null
              ? 'Add a vehicle for faster bookings  →'
              : 'Change vehicle  →',
          onPressed: state.isRetained || state.isBusy ? null : onVehicle,
        ),
        if (vehicle?.reminder case final reminder?)
          BaterikuButton(
            label: reminder,
            variant: ButtonVariant.secondary,
            onPressed: state.currentData == null || onReminder == null
                ? null
                : () => onReminder!(vehicle!),
          ),
        if (_hasFailure(state.phase))
          _SectionRecovery(
            title: 'Your vehicle',
            phase: state.phase,
            retained: state.isRetained,
            onRetry: controller.retryVehicles,
          ),
      ],
    );
  }
}

class _WelcomeHeader extends StatelessWidget {
  const _WelcomeHeader({
    required this.location,
    required this.unread,
    required this.onLocation,
    required this.onNotifications,
    this.priorityHelp,
  });
  final Widget? priorityHelp;
  final String? location;
  final bool unread;
  final VoidCallback onLocation, onNotifications;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: 5,
    children: [
      Row(
        children: [
          Expanded(
            child: Text(
              'Welcome to Bateriku',
              style: BaterikuTypography.captionDefault.toTextStyle(
                color: BaterikuSemanticColors.textSecondary,
              ),
            ),
          ),
          BaterikuHeaderAction(
            kind: unread
                ? BaterikuHeaderActionKind.alert
                : BaterikuHeaderActionKind.notification,
            iconColor: BaterikuSemanticColors.surfaceAssistance,
            onPressed: onNotifications,
          ),
        ],
      ),
      if (priorityHelp case final help?) ...[
        const SizedBox(height: BaterikuSpace.space12),
        help,
        const SizedBox(height: BaterikuSpace.space12),
      ],
      Semantics(
        header: true,
        child: Align(
          alignment: Alignment.centerLeft,
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 272),
            child: Text(
              'What does your vehicle need?',
              style: BaterikuTypography.headingSection
                  .toTextStyle(color: BaterikuSemanticColors.textPrimary)
                  .copyWith(fontSize: 21, height: 29 / 21),
            ),
          ),
        ),
      ),
      BaterikuControlAction(
        onActivate: onLocation,
        builder: (context, focused) => Semantics(
          button: true,
          label: 'Service location · ${location ?? 'Select location'}',
          onTap: onLocation,
          excludeSemantics: true,
          child: Container(
            constraints: const BoxConstraints(minHeight: 44),
            alignment: Alignment.centerLeft,
            decoration: focused
                ? BoxDecoration(
                    border: Border.all(
                      color: BaterikuSemanticColors.borderFocus,
                    ),
                    borderRadius: BorderRadius.circular(BaterikuRadius.radius8),
                  )
                : null,
            child: Text(
              'Service location  ·  ${location ?? 'Select location'}',
              style: BaterikuTypography.captionDefault
                  .toTextStyle(color: BaterikuSemanticColors.textSecondary)
                  .copyWith(fontSize: 11, height: 16 / 11),
            ),
          ),
        ),
      ),
    ],
  );
}

class _UrgentHelp extends StatelessWidget {
  const _UrgentHelp({required this.onHelp, this.actionFirst = false});
  final VoidCallback onHelp;
  final bool actionFirst;
  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(BaterikuSpace.space16),
    decoration: const BoxDecoration(
      color: BaterikuSemanticColors.surfaceAssistance,
      borderRadius: BorderRadius.all(Radius.circular(BaterikuRadius.radius16)),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: 9,
      children: [
        if (actionFirst)
          BaterikuButton(label: 'Call Bateriku', onPressed: onHelp),
        Text(
          'Need roadside help?',
          style: BaterikuTypography.labelField
              .toTextStyle(color: BaterikuLightColors.surfaceBase)
              .copyWith(fontSize: 15, height: 21 / 15),
        ),
        Text(
          'For breakdowns, flat tyres or battery issues.',
          style: BaterikuTypography.captionDefault.toTextStyle(
            color: const Color(0xFFE1E7E5),
          ),
        ),
        if (!actionFirst)
          BaterikuButton(label: 'Call Bateriku', onPressed: onHelp),
      ],
    ),
  );
}

class _VehicleSummary extends StatelessWidget {
  const _VehicleSummary({
    required this.title,
    required this.action,
    required this.onPressed,
  });
  final String title, action;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => _HomeSummaryCard(
    onPressed: onPressed,
    label: '$title. $action',
    child: Row(
      spacing: 10,
      children: [
        Container(
          width: 36,
          height: 36,
          decoration: BoxDecoration(
            color: const Color(0xFFF0F8DD),
            borderRadius: BorderRadius.circular(10),
          ),
          alignment: Alignment.center,
          child: SvgPicture.asset(
            BaterikuAssets.carIcon,
            width: 22,
            height: 22,
            excludeFromSemantics: true,
          ),
        ),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: 3,
            children: [
              Text(
                title,
                style: BaterikuTypography.extended13SemiBold145pct
                    .toTextStyle(color: BaterikuSemanticColors.textPrimary)
                    .copyWith(height: 18 / 13),
              ),
              Text(
                action,
                style: BaterikuTypography.captionEmphasis
                    .toTextStyle(
                      color: onPressed == null
                          ? BaterikuSemanticColors.textSecondary
                          : BaterikuSemanticColors.borderFocus,
                    )
                    .copyWith(fontWeight: FontWeight.w600, height: 17 / 12),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}

class _BookingSummary extends StatelessWidget {
  const _BookingSummary({
    required this.booking,
    required this.retained,
    required this.onPressed,
  });
  final HomeBooking booking;
  final bool retained;
  final VoidCallback? onPressed;
  @override
  Widget build(BuildContext context) => _HomeSummaryCard(
    onPressed: onPressed,
    label:
        '${booking.title}, ${booking.status}. ${retained ? 'Cached' : 'View booking status'}',
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: BaterikuSpace.space8,
      children: [
        Text(
          booking.inProgressRoadside
              ? 'Active roadside request'
              : 'Active booking',
          style: BaterikuTypography.labelField.toTextStyle(
            color: BaterikuSemanticColors.textPrimary,
          ),
        ),
        Text(
          '${booking.title} · ${booking.reference.id}',
          style: BaterikuTypography.captionDefault.toTextStyle(
            color: BaterikuSemanticColors.textSecondary,
          ),
        ),
        Text(
          booking.status,
          style: BaterikuTypography.captionDefault.toTextStyle(
            color: BaterikuSemanticColors.textSecondary,
          ),
        ),
        Text(
          retained
              ? 'Cached details · refresh to track'
              : 'View booking status  →',
          style: BaterikuTypography.captionEmphasis.toTextStyle(
            color: retained
                ? BaterikuSemanticColors.textSecondary
                : BaterikuSemanticColors.borderFocus,
          ),
        ),
      ],
    ),
  );
}

class _HomeSummaryCard extends StatelessWidget {
  const _HomeSummaryCard({
    required this.onPressed,
    required this.label,
    required this.child,
  });
  final VoidCallback? onPressed;
  final String label;
  final Widget child;
  @override
  Widget build(BuildContext context) => BaterikuControlAction(
    onActivate: onPressed,
    builder: (context, focused) => Semantics(
      button: onPressed != null,
      enabled: onPressed != null,
      label: label,
      onTap: onPressed,
      excludeSemantics: true,
      child: Container(
        constraints: const BoxConstraints(minHeight: 64),
        padding: const EdgeInsets.all(BaterikuSpace.space12),
        decoration: BoxDecoration(
          color: BaterikuLightColors.surfaceBase,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: focused
                ? BaterikuSemanticColors.borderFocus
                : BaterikuNavigationColors.homeTabOutline,
          ),
        ),
        child: child,
      ),
    ),
  );
}

class _LoadingSection extends StatelessWidget {
  const _LoadingSection({required this.label});
  final String label;
  @override
  Widget build(BuildContext context) => BaterikuFeedbackState(
    variant: BaterikuFeedbackVariant.loading,
    title: label,
    message: '',
    liveRegion: true,
  );
}

class _SectionRecovery extends StatelessWidget {
  const _SectionRecovery({
    required this.title,
    required this.phase,
    required this.retained,
    required this.onRetry,
  });
  final String title;
  final ReadPhase phase;
  final bool retained;
  final VoidCallback onRetry;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: BaterikuSpace.space8,
    children: [
      BaterikuNotice(
        kind: BaterikuNoticeKind.warning,
        title: phase == ReadPhase.offline
            ? '$title · Offline'
            : '$title couldn’t load',
        message: retained
            ? 'Cached information. Refresh to see current details.'
            : 'Roadside assistance is available. Try refreshing to load this section.',
        liveRegion: true,
      ),
      BaterikuButton(
        label: 'Retry $title',
        variant: ButtonVariant.secondary,
        onPressed: onRetry,
      ),
    ],
  );
}
