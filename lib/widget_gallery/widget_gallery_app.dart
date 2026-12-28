import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../design_system/assets/bateriku_assets.dart';
import '../design_system/theme/bateriku_theme.dart';
import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_button.dart';
import 'booking_controls_gallery.dart';
import 'feedback_progress_cards_gallery.dart';
import 'footer_gallery.dart';
import 'forms_gallery.dart';
import 'navigation_gallery.dart';

enum GallerySection {
  buttons,
  footer,
  forms,
  navigation,
  sheets,
  bookingControls,
  feedbackProgressCards,
  tokens,
  typography,
  assets,
}

class WidgetGalleryApp extends StatelessWidget {
  const WidgetGalleryApp({
    super.key,
    this.openForms = false,
    this.initialSection,
  });

  final bool openForms;
  final GallerySection? initialSection;

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'Bateriku Widget Gallery',
    theme: BaterikuTheme.verifiedLight,
    home: DefaultTabController(
      length: GallerySection.values.length,
      initialIndex:
          (initialSection ??
                  (openForms ? GallerySection.forms : GallerySection.buttons))
              .index,
      child: const Scaffold(
        body: SafeArea(
          bottom: false,
          child: Column(
            children: [
              Padding(
                padding: EdgeInsets.all(BaterikuSpace.space16),
                child: Text('Bateriku Widget Gallery'),
              ),
              TabBar(
                isScrollable: true,
                tabs: [
                  Tab(text: 'Buttons'),
                  Tab(text: 'Footer'),
                  Tab(text: 'Forms'),
                  Tab(text: 'Navigation'),
                  Tab(text: 'Sheets'),
                  Tab(text: 'Booking Controls'),
                  Tab(text: 'Feedback, Progress and Cards'),
                  Tab(text: 'Tokens'),
                  Tab(text: 'Typography'),
                  Tab(text: 'Assets'),
                ],
              ),
              Expanded(
                child: TabBarView(
                  children: [
                    SafeArea(child: _Buttons()),
                    FooterGallery(),
                    SafeArea(child: FormsGallery()),
                    SafeArea(child: NavigationGallery()),
                    SafeArea(child: SheetsGallery()),
                    SafeArea(child: BookingControlsGallery()),
                    SafeArea(child: FeedbackProgressCardsGallery()),
                    SafeArea(child: _Tokens()),
                    SafeArea(child: _Typography()),
                    SafeArea(child: _Assets()),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );
}

extension on Enum {
  String get displayName => '${name[0].toUpperCase()}${name.substring(1)}';
}

enum _ButtonPreviewState { defaultState, pressed, focused, loading, disabled }

class _Buttons extends StatelessWidget {
  const _Buttons();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(BaterikuSpace.space16),
    children: [
      const _InteractiveButton(),
      for (final variant in ButtonVariant.values) ...[
        Padding(
          padding: const EdgeInsets.only(top: BaterikuSpace.space24),
          child: Text(
            'BaterikuButton · ${variant.displayName}',
            style: Theme.of(context).textTheme.titleMedium,
          ),
        ),
        for (final state in _ButtonPreviewState.values)
          _ButtonReference(variant: variant, state: state),
      ],
    ],
  );
}

class _InteractiveButton extends StatefulWidget {
  const _InteractiveButton();

  @override
  State<_InteractiveButton> createState() => _InteractiveButtonState();
}

class _InteractiveButtonState extends State<_InteractiveButton> {
  ButtonVariant _variant = ButtonVariant.primary;
  _ButtonPreviewState _state = _ButtonPreviewState.defaultState;
  int _activations = 0;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: BaterikuSpace.space8,
    children: [
      Text(
        'Interactive button',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      Wrap(
        spacing: BaterikuSpace.space8,
        children: [
          for (final variant in ButtonVariant.values)
            ChoiceChip(
              label: Text(variant.displayName),
              selected: _variant == variant,
              onSelected: (_) => setState(() => _variant = variant),
            ),
        ],
      ),
      Wrap(
        spacing: BaterikuSpace.space8,
        children: [
          for (final (state, label) in const [
            (_ButtonPreviewState.defaultState, 'Enabled'),
            (_ButtonPreviewState.disabled, 'Disabled'),
            (_ButtonPreviewState.loading, 'Loading'),
          ])
            ChoiceChip(
              label: Text(label),
              selected: _state == state,
              onSelected: (_) => setState(() => _state = state),
            ),
        ],
      ),
      BaterikuButton(
        label: 'Try button',
        variant: _variant,
        isLoading: _state == _ButtonPreviewState.loading,
        onPressed: _state == _ButtonPreviewState.disabled
            ? null
            : () => setState(() => _activations++),
      ),
      Text('Activations: $_activations'),
    ],
  );
}

class _ButtonReference extends StatefulWidget {
  const _ButtonReference({required this.variant, required this.state});

  final ButtonVariant variant;
  final _ButtonPreviewState state;

  @override
  State<_ButtonReference> createState() => _ButtonReferenceState();
}

class _ButtonReferenceState extends State<_ButtonReference> {
  late final _states = WidgetStatesController(switch (widget.state) {
    _ButtonPreviewState.pressed => {WidgetState.pressed},
    _ButtonPreviewState.focused => {WidgetState.focused},
    _ => {},
  });

  @override
  void dispose() {
    _states.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: BaterikuSpace.space12),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: BaterikuSpace.space4,
      children: [
        Text(
          widget.state == _ButtonPreviewState.defaultState
              ? 'Default'
              : widget.state.displayName,
        ),
        ExcludeFocus(
          child: IgnorePointer(
            child: BaterikuButton(
              label: 'Continue',
              variant: widget.variant,
              isLoading: widget.state == _ButtonPreviewState.loading,
              onPressed: widget.state == _ButtonPreviewState.disabled
                  ? null
                  : () {},
              statesController: _states,
            ),
          ),
        ),
      ],
    ),
  );
}

class _Tokens extends StatelessWidget {
  const _Tokens();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(BaterikuSpace.space16),
    children: [
      Text('Button colours', style: Theme.of(context).textTheme.titleMedium),
      for (final (label, color) in const [
        ('Brand/Primary', BaterikuLightColors.brandPrimary),
        ('Button/Primary/Pressed', BaterikuLightButtonColors.primaryPressed),
        ('Button/Primary/Disabled', BaterikuLightButtonColors.primaryDisabled),
        ('Surface/Base', BaterikuLightColors.surfaceBase),
        ('Surface/Soft', BaterikuSemanticColors.surfaceSoft),
        ('Text/Primary', BaterikuSemanticColors.textPrimary),
        ('Text/Secondary', BaterikuSemanticColors.textSecondary),
        ('Text/On brand', BaterikuLightColors.textOnBrand),
        ('Border/Control', BaterikuSemanticColors.borderControl),
        ('Border/Focus', BaterikuSemanticColors.borderFocus),
      ])
        ListTile(
          contentPadding: EdgeInsets.zero,
          leading: Container(
            width: BaterikuSpace.space32,
            height: BaterikuSpace.space32,
            decoration: BoxDecoration(
              color: color,
              border: Border.all(color: BaterikuSemanticColors.borderControl),
            ),
          ),
          title: Text(label),
          subtitle: Text(
            '#${color.toARGB32().toRadixString(16).substring(2).toUpperCase()}',
          ),
        ),
      Text('Dimensions', style: Theme.of(context).textTheme.titleMedium),
      for (final (label, size) in const [
        ('Spacing/8', BaterikuSpace.space8),
        ('Spacing/16', BaterikuSpace.space16),
        ('Spacing/20', BaterikuSpace.space20),
        ('Spacing/24', BaterikuSpace.space24),
        ('Radius/12', BaterikuRadius.radius12),
        ('Border/1', BaterikuStroke.stroke1),
        ('Border/2', BaterikuStroke.stroke2),
        ('Button baseline', BaterikuComponentSizes.buttonBaselineHeight),
      ])
        Padding(
          padding: const EdgeInsets.symmetric(vertical: BaterikuSpace.space4),
          child: Row(
            spacing: BaterikuSpace.space8,
            children: [
              SizedBox(
                width: size,
                height: BaterikuSpace.space8,
                child: const ColoredBox(
                  color: BaterikuLightColors.brandPrimary,
                ),
              ),
              Flexible(child: Text('$label · ${size.toInt()} px')),
            ],
          ),
        ),
    ],
  );
}

class _Typography extends StatelessWidget {
  const _Typography();

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(BaterikuSpace.space16),
    children: [
      const Text('Inter metrics · approved Inter font files pending'),
      for (final (label, style) in const [
        ('Display / Large', BaterikuTypography.displayLarge),
        ('Heading / Large', BaterikuTypography.headingLarge),
        ('Heading / Screen', BaterikuTypography.headingScreen),
        ('Heading / Section', BaterikuTypography.headingSection),
        ('Body / Comfortable', BaterikuTypography.bodyComfortable),
        ('Body / Default', BaterikuTypography.bodyDefault),
        ('Caption / Default', BaterikuTypography.captionDefault),
        ('Label / Action', BaterikuTypography.labelAction),
        ('Label / Field', BaterikuTypography.labelField),
        ('Label / Small', BaterikuTypography.labelSmall),
        (
          'Button label / Semi Bold',
          BaterikuTypography.extended13SemiBold145pct,
        ),
        (
          'Ghost Pressed label / Regular',
          BaterikuTypography.extended13Regular145pct,
        ),
      ])
        Padding(
          padding: const EdgeInsets.only(top: BaterikuSpace.space16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('$label · ${style.fontSize.toInt()} px'),
              Text('Bateriku · Continue', style: style.toTextStyle()),
            ],
          ),
        ),
    ],
  );
}

class _Assets extends StatelessWidget {
  const _Assets();

  static const _icons = [
    ('Close', BaterikuAssets.closeIcon),
    ('Chevron down', BaterikuAssets.chevronDownIcon),
    ('Add', BaterikuAssets.addIcon),
    ('Minus', BaterikuAssets.minusIcon),
    ('Search', BaterikuAssets.searchIcon),
    ('Check', BaterikuAssets.checkIcon),
    ('Info', BaterikuAssets.infoIcon),
    ('Check circle', BaterikuAssets.checkCircleIcon),
    ('Help', BaterikuAssets.helpIcon),
    ('Car', BaterikuAssets.carIcon),
    ('Battery', BaterikuAssets.batteryIcon),
    ('Wrench', BaterikuAssets.wrenchIcon),
    ('Location', BaterikuAssets.locationIcon),
    ('Clock', BaterikuAssets.clockIcon),
    ('Shop', BaterikuAssets.shopIcon),
    ('Calendar', BaterikuAssets.calendarIcon),
    ('Rewards', BaterikuAssets.rewardsIcon),
    ('Upload image/file', BaterikuAssets.fileIcon),
    ('Take photo', BaterikuAssets.takePhotoIcon),
  ];

  static const _illustrations = [
    ('Success', BaterikuAssets.successIllustration),
    ('Failed', BaterikuAssets.failedIllustration),
    ('Empty orders', BaterikuAssets.emptyOrdersIllustration),
    ('No results', BaterikuAssets.noResultsIllustration),
    ('Offline', BaterikuAssets.offlineIllustration),
    ('Warning', BaterikuAssets.warningIllustration),
    ('Processing', BaterikuAssets.processingIllustration),
    ('Protected', BaterikuAssets.protectedIllustration),
  ];

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(BaterikuSpace.space16),
    children: [
      for (final (heading, assets, size) in const [
        ('Icons', _icons, BaterikuComponentSizes.interfaceIconSize),
        (
          'Illustrations',
          _illustrations,
          BaterikuComponentSizes.statusIllustrationMinimum,
        ),
      ]) ...[
        Text(heading, style: Theme.of(context).textTheme.titleMedium),
        for (final (name, path) in assets)
          ListTile(
            contentPadding: EdgeInsets.zero,
            leading: SvgPicture.asset(
              path,
              width: size,
              height: size,
              excludeFromSemantics: true,
            ),
            title: Text(name),
            minTileHeight: size + BaterikuSpace.space16,
          ),
      ],
      Text('Logos', style: Theme.of(context).textTheme.titleMedium),
      for (final (name, path, background) in const [
        (
          'Primary B mark',
          BaterikuAssets.baterikuMarkPrimary,
          BaterikuLightColors.surfaceBase,
        ),
        (
          'Green + Light wordmark',
          BaterikuAssets.baterikuWordmarkGreenLight,
          BaterikuSemanticColors.surfaceAssistance,
        ),
        (
          'Green + Dark wordmark',
          BaterikuAssets.baterikuWordmarkGreenDark,
          BaterikuLightColors.surfaceBase,
        ),
      ])
        Padding(
          padding: const EdgeInsets.only(top: BaterikuSpace.space12),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            spacing: BaterikuSpace.space4,
            children: [
              Text(name),
              ColoredBox(
                color: background,
                child: Padding(
                  padding: const EdgeInsets.all(BaterikuSpace.space8),
                  child: SvgPicture.asset(path, excludeFromSemantics: true),
                ),
              ),
            ],
          ),
        ),
    ],
  );
}
