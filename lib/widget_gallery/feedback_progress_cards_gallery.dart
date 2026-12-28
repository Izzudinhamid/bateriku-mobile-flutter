import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/assets/bateriku_assets.dart';
import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_app_header.dart';
import '../design_system/widgets/bateriku_button.dart';
import '../design_system/widgets/bateriku_cards.dart';
import '../design_system/widgets/bateriku_dropdown_field.dart';
import '../design_system/widgets/bateriku_feedback.dart';
import '../design_system/widgets/bateriku_feedback_state.dart';
import '../design_system/widgets/bateriku_navigation.dart';
import '../design_system/widgets/bateriku_progress.dart';
import '../design_system/widgets/bateriku_stacked_footer.dart';
import '../design_system/widgets/bateriku_toggle_controls.dart';
import 'feedback_progress_fixture.dart';

enum _PreviewGroup {
  feedback('Feedback'),
  progress('Progress'),
  cards('Cards');

  const _PreviewGroup(this.label);
  final String label;
}

typedef _PreviewOrder = ({
  String id,
  String reference,
  String category,
  BaterikuStatusKind status,
  String statusLabel,
});

class FeedbackProgressCardsGallery extends StatefulWidget {
  const FeedbackProgressCardsGallery({super.key});

  @override
  State<FeedbackProgressCardsGallery> createState() =>
      _FeedbackProgressCardsGalleryState();
}

class _FeedbackProgressCardsGalleryState
    extends State<FeedbackProgressCardsGallery> {
  static const _scales = [
    BaterikuDropdownOption(value: 1.0, label: '1.0x'),
    BaterikuDropdownOption(value: 1.25, label: '1.25x'),
    BaterikuDropdownOption(value: 1.5, label: '1.5x'),
    BaterikuDropdownOption(value: 2.0, label: '2.0x'),
  ];
  static const _milestones = [
    'Order confirmed',
    'Assigned',
    'On the way',
    'Completed',
  ];
  static const _orders = <_PreviewOrder>[
    (
      id: 'demo-001',
      reference: 'BTK102481',
      category: 'BShop purchase',
      status: BaterikuStatusKind.warning,
      statusLabel: 'In progress',
    ),
    (
      id: 'demo-002',
      reference: 'BTK102482',
      category: 'Service booking',
      status: BaterikuStatusKind.success,
      statusLabel: 'Completed',
    ),
  ];

  final _orderFocus = {for (final order in _orders) order.id: FocusNode()};
  final _feed = DemoTrackingFeed(orderId: 'demo-001')
    ..record(demoProgressEvents.first);

  _PreviewGroup _group = _PreviewGroup.feedback;
  bool _compact = false;
  double _scale = 1.0;
  int _step = 1;
  BaterikuFeedbackVariant _retry = BaterikuFeedbackVariant.error;
  bool _showBanner = true;
  String? _eventResult;
  String? _lastOrder;

  @override
  void dispose() {
    for (final node in _orderFocus.values) {
      node.dispose();
    }
    super.dispose();
  }

  Future<void> _openOrder(_PreviewOrder order) async {
    await _open(
      'Order #${order.reference}',
      Semantics(
        container: true,
        label: 'Selected record ${order.id}',
        child: Text('Selected record ${order.id}'),
      ),
    );
    if (!mounted) return;
    setState(() => _lastOrder = order.reference);
    _orderFocus[order.id]?.requestFocus();
  }

  Future<void> _open(String title, Widget body) =>
      Navigator.of(context).push<void>(
        MaterialPageRoute(
          builder: (context) => Scaffold(
            body: SafeArea(
              child: Column(
                children: [
                  BaterikuAppHeader(
                    title: title,
                    leading: BaterikuHeaderAction(
                      kind: BaterikuHeaderActionKind.back,
                      onPressed: () => Navigator.of(context).pop(),
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.all(BaterikuSpace.space16),
                    child: body,
                  ),
                ],
              ),
            ),
          ),
        ),
      );

  void _deliver(DemoProgressEvent event) => setState(() {
    _eventResult = switch (_feed.record(event)) {
      DemoEventResult.applied => 'New current status',
      DemoEventResult.historical => 'Late event added to history',
      DemoEventResult.repeated => 'Repeated event ignored',
      DemoEventResult.differentOrder => 'Another order’s event ignored',
    };
  });

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(BaterikuSpace.space16),
    children: [
      Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        spacing: BaterikuSpace.space12,
        children: [
          Text(
            'Feedback, Progress and Cards',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          BaterikuSwitch(
            label: 'Compact layout',
            value: _compact,
            onChanged: (value) => setState(() => _compact = value),
          ),
          BaterikuDropdownField<double>(
            label: 'Text scaling',
            options: _scales,
            value: _scale,
            onChanged: (value) => setState(() => _scale = value),
          ),
          BaterikuButton(
            label: 'Reset preview settings',
            variant: ButtonVariant.secondary,
            onPressed: () => setState(() {
              _compact = false;
              _scale = 1.0;
            }),
          ),
          Wrap(
            spacing: BaterikuSpace.space8,
            runSpacing: BaterikuSpace.space8,
            children: [
              for (final group in _PreviewGroup.values)
                BaterikuTab(
                  label: group.label,
                  selected: group == _group,
                  onSelected: () => setState(() => _group = group),
                ),
            ],
          ),
          Align(
            alignment: Alignment.topCenter,
            child: ConstrainedBox(
              constraints: BoxConstraints(
                maxWidth: _compact ? 320 : double.infinity,
              ),
              child: MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.linear(_scale)),
                child: Column(
                  key: const ValueKey('ui09-preview'),
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: BaterikuSpace.space16,
                  children: switch (_group) {
                    _PreviewGroup.feedback => _feedbackPreviews(),
                    _PreviewGroup.progress => _progressPreviews(),
                    _PreviewGroup.cards => _cardPreviews(),
                  },
                ),
              ),
            ),
          ),
        ],
      ),
    ],
  );

  Widget _heading(String text) => Semantics(
    header: true,
    child: Text(text, style: Theme.of(context).textTheme.titleMedium),
  );

  List<Widget> _feedbackPreviews() => [
    _heading('Feedback states'),
    switch (_retry) {
      BaterikuFeedbackVariant.loading => BaterikuFeedbackState(
        variant: _retry,
        title: 'Loading products',
        message: 'Waiting for the mock response.',
        liveRegion: true,
      ),
      BaterikuFeedbackVariant.success => BaterikuFeedbackState(
        variant: _retry,
        title: 'Products loaded',
        message: 'The mock retry completed successfully.',
        liveRegion: true,
        actionLabel: 'Reset retry example',
        onAction: () => setState(() => _retry = BaterikuFeedbackVariant.error),
      ),
      _ => BaterikuFeedbackState(
        variant: BaterikuFeedbackVariant.error,
        title: 'Couldn’t load products',
        message: 'Try again to recover this example.',
        symbolAsset: BaterikuAssets.feedbackErrorMark,
        actionLabel: 'Retry',
        onAction: () =>
            setState(() => _retry = BaterikuFeedbackVariant.loading),
        liveRegion: true,
      ),
    },
    if (_retry == BaterikuFeedbackVariant.loading)
      BaterikuButton(
        label: 'Deliver mock response',
        onPressed: () =>
            setState(() => _retry = BaterikuFeedbackVariant.success),
      ),
    BaterikuFeedbackState(
      variant: BaterikuFeedbackVariant.emptyOrders,
      title: 'No orders yet',
      message: 'Purchases and service bookings will appear here.',
      symbolAsset: BaterikuAssets.feedbackEmptyOrdersMark,
      actionLabel: 'Explore BShop',
      onAction: () => setState(() => _group = _PreviewGroup.cards),
    ),
    BaterikuFeedbackState(
      variant: BaterikuFeedbackVariant.noResults,
      title: 'No matching results',
      message: 'Try another search or browse the product specimens.',
      symbolAsset: BaterikuAssets.feedbackNoResultsMark,
      actionLabel: 'Browse examples',
      onAction: () => setState(() => _group = _PreviewGroup.cards),
    ),
    BaterikuFeedbackState(
      variant: BaterikuFeedbackVariant.disabledAction,
      title: 'Currently unavailable',
      message: 'This fixture cannot be ordered.',
      statusLabel: 'Out of stock',
      actionLabel: 'Add to cart',
      alternativeLabel: 'Browse products',
      onAlternative: () => setState(() => _group = _PreviewGroup.cards),
    ),
    _heading('Banners'),
    if (_showBanner)
      BaterikuFeedbackBanner(
        tone: BaterikuBannerTone.negative,
        title: 'Connection lost',
        message: 'Changes will appear after the connection is restored.',
        onDismiss: () => setState(() => _showBanner = false),
      )
    else
      BaterikuButton(
        label: 'Show negative banner',
        variant: ButtonVariant.secondary,
        onPressed: () => setState(() => _showBanner = true),
      ),
    const BaterikuFeedbackBanner(
      tone: BaterikuBannerTone.informative,
      title: 'Booking information',
      message: 'Available appointments are listed in your service time zone.',
    ),
    const BaterikuFeedbackBanner(
      tone: BaterikuBannerTone.positive,
      title: 'Details saved',
      message: 'Your updated details are ready to use.',
    ),
    _heading('Notices and badges'),
    for (final kind in BaterikuNoticeKind.values)
      BaterikuNotice(
        kind: kind,
        title: switch (kind) {
          BaterikuNoticeKind.info => 'Information',
          BaterikuNoticeKind.warning => 'Slot no longer available',
          BaterikuNoticeKind.error => 'Error',
          BaterikuNoticeKind.success => 'Success',
          BaterikuNoticeKind.neutral => 'Booking note',
        },
        message: kind == BaterikuNoticeKind.warning
            ? 'Choose another time. Your other details are kept.'
            : 'This specimen shows how a message wraps at larger text sizes.',
      ),
    Wrap(
      spacing: BaterikuSpace.space8,
      runSpacing: BaterikuSpace.space8,
      children: [
        for (final (kind, label) in [
          (BaterikuStatusKind.success, 'Completed'),
          (BaterikuStatusKind.warning, 'In progress'),
          (BaterikuStatusKind.error, 'Action required'),
          (BaterikuStatusKind.info, 'Order received'),
        ])
          BaterikuStatusBadge(kind: kind, label: label),
      ],
    ),
  ];

  List<Widget> _progressPreviews() {
    final current = _feed.current!;
    return [
      _heading('Step indicator'),
      BaterikuStepIndicator(currentStep: _step, liveRegion: true),
      BaterikuStackedFooter(
        primary: BaterikuFooterAction(
          label: 'Next step',
          onPressed: _step < 5 ? () => setState(() => _step++) : null,
        ),
        secondary: BaterikuFooterAction(
          label: 'Previous step',
          onPressed: _step > 1 ? () => setState(() => _step--) : null,
        ),
      ),
      _heading('Service progress'),
      BaterikuServiceProgress(
        milestones: _milestones,
        currentIndex: current.milestone,
        liveRegion: true,
      ),
      _heading('Timeline'),
      for (final event in _feed.events)
        BaterikuTimelineStep(
          status: event.eventId == current.eventId
              ? BaterikuTimelineStatus.current
              : BaterikuTimelineStatus.done,
          title: _milestones[event.milestone],
          detail: event.time,
          showConnector: event.milestone < 3,
        ),
      if (current.milestone < 3)
        BaterikuTimelineStep(
          status: BaterikuTimelineStatus.upcoming,
          title: _milestones[current.milestone + 1],
          showConnector: false,
        ),
      const BaterikuTimelineStep(
        status: BaterikuTimelineStatus.issue,
        title: 'Delivery issue example',
        showConnector: false,
      ),
      if (_eventResult case final result?)
        Semantics(liveRegion: true, child: Text(result)),
      for (final (label, event) in [
        ('Deliver new event', demoProgressEvents[2]),
        ('Deliver late event', demoProgressEvents[1]),
        ('Repeat latest event', current),
        ('Deliver completion', demoProgressEvents[3]),
      ])
        BaterikuButton(
          label: label,
          variant: ButtonVariant.secondary,
          onPressed: () => _deliver(event),
        ),
    ];
  }

  List<Widget> _cardPreviews() => [
    _heading('Service tiles'),
    Wrap(
      spacing: BaterikuSpace.space12,
      runSpacing: BaterikuSpace.space8,
      children: [
        BaterikuServiceTile(
          label: 'Car Services',
          icon: const _PreviewWrench(),
          onOpen: () =>
              _open('Car Services', const Text('Mock service destination')),
        ),
        const BaterikuServiceTile(
          label: 'Car Services',
          icon: _PreviewWrench(),
          availabilityReason: 'Unavailable in this example',
          onOpen: null,
        ),
      ],
    ),
    _heading('Orders'),
    for (final order in _orders)
      BaterikuOrderCard(
        category: order.category,
        reference: 'Order #${order.reference}',
        status: order.status,
        statusLabel: order.statusLabel,
        item: 'AMARON GO NS40ZL',
        metadata: '5 Nov 2026 · 1 item',
        delivery: 'Delivery: 6–7 Nov 2026',
        amount: 'RM245',
        image: Image.asset(
          BaterikuAssets.galleryAmaronPhoto,
          fit: BoxFit.cover,
        ),
        focusNode: _orderFocus[order.id],
        onOpen: () => _openOrder(order),
      ),
    if (_lastOrder case final order?) Text('Returned from $order'),
    _heading('Compact products'),
    LayoutBuilder(
      builder: (context, constraints) {
        const gap = BaterikuSpace.space12;
        final width = (constraints.maxWidth - gap) / 2;
        return Wrap(
          spacing: gap,
          runSpacing: gap,
          children: [
            for (final (category, brand, name, price, rating, image, enabled)
                in [
                  (
                    'Amaron specimen',
                    'AMARON',
                    'GO NS40ZL',
                    'RM245',
                    '4.9',
                    BaterikuAssets.galleryAmaronPhoto,
                    true,
                  ),
                  (
                    'Century specimen',
                    'CENTURY',
                    'Marathoner',
                    'RM229',
                    '4.8',
                    BaterikuAssets.galleryCenturyPhoto,
                    true,
                  ),
                  (
                    'Astra source specimen',
                    'AMARON',
                    'GO NS40ZL',
                    'RM245',
                    '4.9',
                    BaterikuAssets.galleryAstraPhoto,
                    true,
                  ),
                  (
                    'Amaron HI-LIFE source specimen',
                    'CENTURY',
                    'Marathoner',
                    'RM229',
                    '4.8',
                    BaterikuAssets.galleryAmaronPhoto,
                    false,
                  ),
                ])
              SizedBox(
                width: width,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: BaterikuSpace.space4,
                  children: [
                    Text(category),
                    BaterikuCompactProduct(
                      brand: brand,
                      product: name,
                      amount: price,
                      merchandisingLabel: brand == 'AMARON' ? 'Popular' : null,
                      rating: '★ $rating',
                      image: Image.asset(image, fit: BoxFit.cover),
                      onOpen: enabled
                          ? () => _open(category, Text(name))
                          : null,
                      availabilityReason: enabled
                          ? null
                          : 'Details unavailable',
                    ),
                  ],
                ),
              ),
          ],
        );
      },
    ),
    _heading('Summary rows'),
    const BaterikuSummaryRow(label: 'Subtotal', amount: 'RM245.00'),
    const BaterikuSummaryRow(
      label: 'Voucher discount',
      amount: '−RM10.00',
      kind: BaterikuSummaryKind.discount,
    ),
    const BaterikuSummaryRow(
      label: 'Total',
      amount: 'RM235.00',
      kind: BaterikuSummaryKind.total,
    ),
  ];
}

// Uses the same exported Wrench master at the size supplied by the tile.
class _PreviewWrench extends StatelessWidget {
  const _PreviewWrench();

  @override
  Widget build(BuildContext context) =>
      SvgPicture.asset(BaterikuAssets.wrenchIcon, excludeFromSemantics: true);
}
