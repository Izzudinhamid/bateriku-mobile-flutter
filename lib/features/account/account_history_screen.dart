import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../app/navigation/app_route.dart';
import '../../app/state/screen_data.dart';
import '../../design_system/assets/bateriku_assets.dart';
import '../../design_system/tokens/bateriku_tokens.dart';
import '../../design_system/theme/bateriku_theme.dart';
import '../../design_system/widgets/bateriku_app_header.dart';
import '../../design_system/widgets/bateriku_control_action.dart';
import '../../design_system/widgets/bateriku_feedback.dart';
import '../../design_system/widgets/bateriku_navigation_rows.dart';
import '../../design_system/widgets/bateriku_progress.dart';
import '../../design_system/widgets/bateriku_stacked_footer.dart';
import '../onboarding/screens/onboarding_sign_in_gate.dart';
import 'account_screen.dart';
import 'state/account_controller.dart';

// The A04 source uses the item and kind for Roadside/workshop rows and
// the reference for installation rows. Qualify otherwise ambiguous titles
// with both kind and reference, including the shipment fixture.
String _historyDetail(
  AccountHistoryRecord record,
  List<AccountHistoryRecord> records,
) {
  final ambiguous =
      records.where((item) => item.title == record.title).length > 1;
  return [
    if (record.reference.fulfilment !=
            FulfilmentContext.marketplaceInstallation ||
        ambiguous)
      record.kind,
    if (ambiguous ||
        record.reference.fulfilment ==
            FulfilmentContext.marketplaceInstallation ||
        record.reference.fulfilment == FulfilmentContext.marketplaceShipment)
      record.displayReference,
    record.status,
  ].join(' · ');
}

/// A04 and A05. Only an acknowledged zero result displays the empty screen.
class AccountHistoryScreen extends StatelessWidget {
  const AccountHistoryScreen({
    super.key,
    required this.controller,
    required this.onBack,
    required this.onRecord,
    required this.onMarketplace,
    required this.onSessionRecovery,
    this.developmentControls,
  });

  final AccountController controller;
  final VoidCallback onBack;
  final ValueChanged<RecordReference> onRecord;
  final VoidCallback onMarketplace;
  final VoidCallback onSessionRecovery;
  final Widget? developmentControls;

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: controller.history,
    builder: (context, _) {
      final state = controller.history.state;
      final records = state.data ?? const <AccountHistoryRecord>[];
      final empty = state.phase == ReadPhase.empty;
      return Scaffold(
        backgroundColor: BaterikuSemanticColors.surfaceCanvas,
        bottomNavigationBar: empty
            ? BaterikuStackedFooter(
                primary: BaterikuFooterAction(
                  label: 'Explore Marketplace',
                  onPressed: onMarketplace,
                ),
              )
            : null,
        body: SafeArea(
          bottom: !empty,
          child: Column(
            children: [
              OnboardingProtectedHeader(
                title: 'Orders & bookings',
                onBack: onBack,
              ),
              Expanded(
                child: RefreshIndicator(
                  color: BaterikuSemanticColors.borderFocus,
                  onRefresh: controller.loadHistory,
                  child: ListView(
                    physics: const AlwaysScrollableScrollPhysics(),
                    padding: const EdgeInsets.fromLTRB(
                      BaterikuSpace.space16,
                      BaterikuSpace.space12,
                      BaterikuSpace.space16,
                      BaterikuSpace.space24,
                    ),
                    children: [
                      if (empty) ...[
                        const Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: AccountIconTile(
                            icon: BaterikuAssets.emptyOrdersIllustration,
                          ),
                        ),
                        const SizedBox(height: BaterikuSpace.space16),
                        const AccountHeading(
                          title: 'No orders or bookings yet',
                          message: 'Your orders and service bookings will appear here once you place them.',
                        ),
                      ] else ...[
                        const AccountHeading(
                          title: 'Your activity',
                          message: 'Follow updates for your orders and service bookings.',
                        ),
                        const SizedBox(height: BaterikuSpace.space16),
                        if (state.phase != ReadPhase.success) ...[
                          AccountReadFeedback(
                            phase: state.phase,
                            subject: 'Order history',
                            retained: state.isRetained,
                            onRetry: controller.loadHistory,
                            onSessionRecovery: onSessionRecovery,
                          ),
                          const SizedBox(height: BaterikuSpace.space16),
                        ],
                        for (final record in records)
                          Padding(
                            key: ValueKey(record.reference),
                            padding: const EdgeInsets.only(
                              bottom: BaterikuSpace.space16,
                            ),
                            child: BaterikuShortcutRow(
                              title: record.title,
                              detail: _historyDetail(record, records),
                              icon: BaterikuAssets.clockIcon,
                              onPressed: state.currentData == null
                                  ? null
                                  : () => onRecord(record.reference),
                            ),
                          ),
                      ],
                      if (developmentControls != null) ...[
                        const SizedBox(height: BaterikuSpace.space24),
                        developmentControls!,
                      ],
                    ],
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

/// A06 is the shared Roadside progress entry point. For other fulfilment
/// types this presents the authorized record summary and a documented handoff
/// pending each owning feature, without fabricating a tracking timeline.
class AccountRecordDetailScreen extends StatefulWidget {
  const AccountRecordDetailScreen({
    super.key,
    required this.record,
    required this.onBack,
    this.developmentControls,
  });

  final AccountHistoryRecord record;
  final VoidCallback onBack;
  final Widget? developmentControls;

  @override
  State<AccountRecordDetailScreen> createState() =>
      _AccountRecordDetailScreenState();
}

class _AccountRecordDetailScreenState extends State<AccountRecordDetailScreen> {
  bool _expanded = true;

  @override
  Widget build(BuildContext context) {
    final record = widget.record;
    final roadside =
        record.reference.fulfilment == FulfilmentContext.roadsideBattery;
    final title = switch (record.reference.fulfilment) {
      FulfilmentContext.roadsideBattery => 'Order progress',
      FulfilmentContext.workshopBooking => 'Booking status',
      FulfilmentContext.marketplaceInstallation => 'Installation details',
      FulfilmentContext.marketplaceShipment => 'Order details',
    };
    return Scaffold(
      backgroundColor: BaterikuSemanticColors.surfaceCanvas,
      body: SafeArea(
        child: Column(
          children: [
            ColoredBox(
              color: roadside
                  ? BaterikuLightColors.surfaceBase
                  : BaterikuSemanticColors.surfaceCanvas,
              child: Padding(
                padding: const EdgeInsets.symmetric(
                  horizontal: BaterikuSpace.space8,
                  vertical: BaterikuSpace.space4,
                ),
                child: Row(
                  spacing: BaterikuSpace.space12,
                  children: [
                    BaterikuHeaderAction(
                      kind: BaterikuHeaderActionKind.back,
                      onPressed: widget.onBack,
                    ),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text(
                          title,
                          style: BaterikuTypography.headingSmall.toTextStyle(),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.all(BaterikuSpace.space16),
                children: [
                  AccountPanel(
                    radius: BaterikuRadius.radius12,
                    bordered: false,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      spacing: BaterikuSpace.space12,
                      children: [
                        Row(
                          spacing: BaterikuSpace.space12,
                          children: [
                            AccountIconTile(
                              extent: BaterikuComponentSizes
                                  .interfaceIconControlMinimum,
                              icon: roadside
                                  ? BaterikuAssets.batteryIcon
                                  : BaterikuAssets.clockIcon,
                            ),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    record.title,
                                    style: BaterikuTypography.headingSmall
                                        .toTextStyle(),
                                  ),
                                  Text(
                                    '${roadside ? "Battery order" : record.kind} · ${record.displayReference}',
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
                        if (record.statusMessage case final message?)
                          BaterikuNotice(
                            kind: BaterikuNoticeKind.info,
                            title: record.status,
                            message: message,
                          )
                        else
                          Align(
                            alignment: AlignmentDirectional.centerStart,
                            child: BaterikuStatusBadge(
                              kind: BaterikuStatusKind.info,
                              label: record.status,
                            ),
                          ),
                        if (record.updatedLabel case final updated?)
                          Text(
                            updated,
                            style: BaterikuTypography.captionDefault
                                .toTextStyle(
                                  color: BaterikuSemanticColors.textSecondary,
                                ),
                          ),
                      ],
                    ),
                  ),
                  const SizedBox(height: BaterikuSpace.space16),
                  if (roadside)
                    AccountPanel(
                      radius: BaterikuRadius.radius12,
                      bordered: false,
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          BaterikuControlAction(
                            onActivate: () =>
                                setState(() => _expanded = !_expanded),
                            builder: (context, _) => Semantics(
                              button: true,
                              expanded: _expanded,
                              onTap: () =>
                                  setState(() => _expanded = !_expanded),
                              excludeSemantics: true,
                              label: _expanded
                                  ? 'Hide progress'
                                  : 'Show progress',
                              child: ConstrainedBox(
                                constraints: const BoxConstraints(
                                  minHeight: BaterikuComponentSizes
                                      .fieldBaselineHeight,
                                ),
                                child: Row(
                                  spacing: BaterikuSpace.space8,
                                  children: [
                                    Expanded(
                                      child: Text(
                                        'Order timeline',
                                        style: BaterikuTypography.headingSmall
                                            .toTextStyle(),
                                      ),
                                    ),
                                    Flexible(
                                      child: Text(
                                        _expanded
                                            ? 'Hide progress'
                                            : 'Show progress',
                                        style: BaterikuTypography.labelSmall
                                            .toTextStyle(),
                                      ),
                                    ),
                                    RotatedBox(
                                      quarterTurns: _expanded ? 2 : 0,
                                      child: SvgPicture.asset(
                                        BaterikuAssets.chevronDownIcon,
                                        width: BaterikuSpace.space16,
                                        excludeFromSemantics: true,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                          if (_expanded)
                            BaterikuTimelineStep(
                              status: BaterikuTimelineStatus.current,
                              title: record.status,
                              statusLabel:
                                  record.updatedLabel ?? 'Latest update',
                              showConnector: false,
                            ),
                        ],
                      ),
                    )
                  else
                    const Text(
                      'Development fixture destination · detailed tracking and booking changes belong to the owning module.',
                    ),
                  if (widget.developmentControls != null) ...[
                    const SizedBox(height: BaterikuSpace.space24),
                    widget.developmentControls!,
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
