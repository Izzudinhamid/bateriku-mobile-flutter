import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/navigation/app_route.dart';
import '../../app/state/screen_data.dart';
import '../../app/state/submission_state.dart';
import '../../design_system/assets/bateriku_assets.dart';
import '../../design_system/tokens/bateriku_tokens.dart';
import '../../design_system/theme/bateriku_theme.dart';
import '../../design_system/widgets/bateriku_button.dart';
import '../../design_system/widgets/bateriku_cards.dart';
import '../../design_system/widgets/bateriku_control_action.dart';
import '../../design_system/widgets/bateriku_dropdown_field.dart';
import '../../design_system/widgets/bateriku_feedback.dart';
import '../../design_system/widgets/bateriku_navigation.dart';
import '../../design_system/widgets/bateriku_navigation_rows.dart';
import '../../design_system/widgets/bateriku_stacked_footer.dart';
import '../../design_system/widgets/bateriku_text_field.dart';
import 'garage_reminder_screen.dart';
import 'garage_ui.dart';
import 'garage_vehicle_form.dart';
import 'state/garage_controller.dart';

class GarageFlow extends StatefulWidget {
  const GarageFlow({
    super.key,
    required this.controller,
    required this.onAuthenticate,
    required this.onSignIn,
    required this.onDestination,
    this.showBottomNavigation = true,
    required this.onChanged,
    required this.onBookBattery,
    required this.onHistoryRecord,
    this.initialAdd = false,
    this.initialVehicleId,
    this.serviceUnavailable = false,
  });
  final GarageController controller;
  final Future<bool> Function() onAuthenticate;
  final VoidCallback onSignIn, onChanged;
  final ValueChanged<BaterikuDestination> onDestination;
  final bool showBottomNavigation;
  final ValueChanged<String> onBookBattery;
  final ValueChanged<RecordReference> onHistoryRecord;
  final bool initialAdd, serviceUnavailable;
  final String? initialVehicleId;
  @override
  State<GarageFlow> createState() => _GarageFlowState();
}

class _GarageFlowState extends State<GarageFlow> {
  final _search = TextEditingController();
  final _listScroll = ScrollController();
  String? _registeredId;
  GlobalKey? _registeredCard;
  late bool _initialAdd = widget.initialAdd;
  late int _version = widget.controller.session.version;
  GarageController get _controller => widget.controller;

  @override
  void initState() {
    super.initState();
    _controller.session.addListener(_sessionChanged);
    // A hierarchical Garage entry can coexist with the retained root tab.
    // Start its shared controller read after the route is mounted.
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) unawaited(_load());
    });
  }

  Future<void> _load() async {
    await _controller.load();
    if (mounted &&
        widget.initialVehicleId != null &&
        _controller.vehicle(widget.initialVehicleId!) != null) {
      _detail(widget.initialVehicleId!);
    }
  }

  void _sessionChanged() {
    if (_version == _controller.session.version) return;
    _version = _controller.session.version;
    _search.clear();
    _registeredId = null;
    _registeredCard = null;
    if (mounted) setState(() {});
  }

  @override
  void dispose() {
    _controller.session.removeListener(_sessionChanged);
    _search.dispose();
    _listScroll.dispose();
    super.dispose();
  }

  void _push(WidgetBuilder builder) => unawaited(
    Navigator.of(context).push<void>(MaterialPageRoute(builder: builder)),
  );
  void _detail(String id) => _push(
    (_) => _GarageDetails(
      controller: _controller,
      vehicleId: id,
      onChanged: widget.onChanged,
      onBookBattery: widget.onBookBattery,
      onHistoryRecord: widget.onHistoryRecord,
      serviceUnavailable: widget.serviceUnavailable,
      onEdit: (vehicle) => _form(vehicle, false),
    ),
  );
  void _form([GarageVehicle? existing, bool showDetails = true]) => _push(
    (formContext) => GarageVehicleForm(
      controller: _controller,
      existing: existing,
      onAuthenticate: widget.onAuthenticate,
      onChanged: widget.onChanged,
      onSaved: (vehicle) {
        Navigator.of(formContext).pop();
        if (!mounted) return;
        if (existing == null) {
          _revealRegistration(vehicle.id);
        } else if (showDetails) {
          _detail(vehicle.id);
        }
      },
      onOpenExisting: (id) {
        Navigator.of(formContext).pop();
        if (mounted) _detail(id);
      },
    ),
  );

  void _revealRegistration(String id) {
    setState(() {
      _initialAdd = false;
      _search.clear();
      _registeredId = id;
      _registeredCard = GlobalKey();
    });
    final version = _version;
    final card = _registeredCard;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _version != version || card != _registeredCard) return;
      if (card?.currentContext case final target?) {
        unawaited(Scrollable.ensureVisible(target));
      } else if (_listScroll.hasClients &&
          _controller.currentVehicles.lastOrNull?.id == id) {
        // The fixture repository appends newly created records. Reach the
        // final card even if the lazy list has not laid it out yet.
        _listScroll.jumpTo(_listScroll.position.maxScrollExtent);
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (!mounted || _version != version || card != _registeredCard) {
            return;
          }
          if (card?.currentContext case final target?) {
            unawaited(Scrollable.ensureVisible(target));
          }
        });
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    if (_initialAdd) {
      return GarageVehicleForm(
        controller: _controller,
        onAuthenticate: widget.onAuthenticate,
        onChanged: widget.onChanged,
        onSaved: (vehicle) {
          _revealRegistration(vehicle.id);
        },
        onOpenExisting: (id) {
          setState(() => _initialAdd = false);
          _detail(id);
        },
      );
    }
    return ListenableBuilder(
      listenable: Listenable.merge([_controller.vehicles, _controller.session]),
      builder: (context, _) {
        final state = _controller.vehicles.state;
        final rows = _controller.isGuest
            ? const <GarageVehicle>[]
            : state.data ?? [];
        final query = _controller.repository.normalizePlate(_search.text);
        final filtered = rows
            .where(
              (vehicle) => _controller.repository
                  .normalizePlate(vehicle.draft.plate)
                  .contains(query),
            )
            .toList();
        final current = state.phase == ReadPhase.success;
        final empty = _controller.isGuest || state.phase == ReadPhase.empty;
        return Scaffold(
          backgroundColor: BaterikuSemanticColors.surfaceCanvas,
          bottomNavigationBar: widget.showBottomNavigation
              ? BaterikuBottomNavigation(
                  selected: BaterikuDestination.vehicle,
                  onSelected: widget.onDestination,
                )
              : null,
          body: SafeArea(
            bottom: false,
            child: RefreshIndicator(
              color: BaterikuSemanticColors.surfaceAssistance,
              onRefresh: _controller.load,
              child: ListView(
                controller: _listScroll,
                padding: const EdgeInsets.fromLTRB(
                  BaterikuSpace.space16,
                  BaterikuSpace.space8,
                  BaterikuSpace.space16,
                  BaterikuSpace.space16,
                ),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const GarageHeading('My Garage'),
                  const SizedBox(height: BaterikuSpace.space16),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final count = GarageSupportingText(
                        '${rows.length} ${rows.length == 1 ? 'vehicle' : 'vehicles'}',
                      );
                      final add = BaterikuButton(
                        label: '+ Add Vehicle',
                        variant: ButtonVariant.secondary,
                        onPressed: current || empty ? () => _form() : null,
                      );
                      if (MediaQuery.textScalerOf(context).scale(1) > 1.5 &&
                          constraints.maxWidth < 400) {
                        return Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          spacing: BaterikuSpace.space8,
                          children: [count, add],
                        );
                      }
                      return Row(
                        spacing: BaterikuSpace.space8,
                        children: [
                          Expanded(child: count),
                          add,
                        ],
                      );
                    },
                  ),
                  const SizedBox(height: BaterikuSpace.space12),
                  BaterikuTextField(
                    label: 'Search registration',
                    leading: const Padding(
                      padding: EdgeInsets.only(left: BaterikuSpace.space12),
                      child: _GarageSearchIcon(),
                    ),
                    controller: _search,
                    placeholder: 'Search by plate number',
                    onChanged: (_) => setState(() {}),
                  ),
                  const SizedBox(height: BaterikuSpace.space12),
                  if (empty && _search.text.isEmpty) const _EmptyGarage(),
                  if (_controller.isGuest) ...[
                    const SizedBox(height: BaterikuSpace.space12),
                    BaterikuButton(
                      label: 'Sign in',
                      variant: ButtonVariant.secondary,
                      onPressed: widget.onSignIn,
                    ),
                  ],
                  if (!empty && !current)
                    GarageReadMessage(
                      phase: state.phase,
                      subject: 'vehicles',
                      retained: state.isRetained,
                      onRetry: _controller.load,
                    ),
                  if ((current || empty) &&
                      _search.text.isNotEmpty &&
                      filtered.isEmpty) ...[
                    GaragePanel(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: BaterikuSpace.space12,
                        children: [
                          SvgPicture.asset(
                            BaterikuAssets.searchIcon,
                            excludeFromSemantics: true,
                          ),
                          const GarageHeading('No vehicle found', large: true),
                          const GarageSupportingText(
                            'No vehicles found. Try adjusting your search or keywords.',
                          ),
                        ],
                      ),
                    ),
                  ],
                  for (final vehicle in filtered)
                    Padding(
                      key: vehicle.id == _registeredId ? _registeredCard : null,
                      padding: const EdgeInsets.only(
                        bottom: BaterikuSpace.space12,
                      ),
                      child: _VehicleCard(
                        vehicle: vehicle,
                        onEdit: current ? () => _form(vehicle) : null,
                        onDetails: current ? () => _detail(vehicle.id) : null,
                        onBook: current
                            ? () => _push(
                                (_) => _GarageBooking(
                                  controller: _controller,
                                  initialId: vehicle.id,
                                  onChanged: widget.onChanged,
                                  onBookBattery: widget.onBookBattery,
                                  serviceUnavailable: widget.serviceUnavailable,
                                ),
                              )
                            : null,
                      ),
                    ),
                  if (_search.text.isNotEmpty)
                    BaterikuButton(
                      label: 'Clear search',
                      variant: ButtonVariant.ghost,
                      onPressed: () => setState(_search.clear),
                    ),
                  const SizedBox(height: BaterikuSpace.space12),
                  Text(
                    'Vehicle information helps us recommend compatible products and services.',
                    style: BaterikuTypography.captionDefault.toTextStyle(
                      color: BaterikuSemanticColors.textSecondary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

/// The shared 120 px Empty orders artwork is also the approved Garage empty
/// specimen (315:2380 and 315:2510). Creation remains available in Garage tools.
class _EmptyGarage extends StatelessWidget {
  const _EmptyGarage();

  @override
  Widget build(BuildContext context) => DecoratedBox(
    decoration: BoxDecoration(
      color: BaterikuLightColors.surfaceBase,
      borderRadius: BorderRadius.circular(BaterikuRadius.radius16),
    ),
    child: Padding(
      padding: const EdgeInsets.all(BaterikuSpace.space24),
      child: Column(
        spacing: BaterikuSpace.space12,
        children: [
          SvgPicture.asset(
            BaterikuAssets.emptyOrdersIllustration,
            width: 120,
            height: 120,
            excludeFromSemantics: true,
          ),
          Text(
            'Your vehicles, in one place',
            textAlign: TextAlign.center,
            style: BaterikuTypography.labelAction.toTextStyle(),
          ),
          Text(
            'Add a vehicle to manage its details, mileage and records.',
            textAlign: TextAlign.center,
            style: BaterikuTypography.captionDefault.toTextStyle(
              color: BaterikuSemanticColors.textSecondary,
            ),
          ),
        ],
      ),
    ),
  );
}

class _GarageSearchIcon extends StatelessWidget {
  const _GarageSearchIcon();
  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    BaterikuAssets.searchIcon,
    width: 18,
    height: 18,
    excludeFromSemantics: true,
  );
}

class _VehicleCard extends StatelessWidget {
  const _VehicleCard({
    required this.vehicle,
    required this.onDetails,
    required this.onBook,
    required this.onEdit,
  });
  final GarageVehicle vehicle;
  final VoidCallback? onDetails, onBook, onEdit;
  @override
  Widget build(BuildContext context) => GaragePanel(
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: BaterikuSpace.space12,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: BaterikuControlAction(
                onActivate: onDetails,
                builder: (context, focused) => Semantics(
                  label: 'Vehicle details, ${vehicle.title}',
                  button: true,
                  enabled: onDetails != null,
                  onTap: onDetails,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      border: focused
                          ? Border.all(
                              color: BaterikuSemanticColors.surfaceAssistance,
                              width: BaterikuStroke.stroke2,
                            )
                          : null,
                      borderRadius: BorderRadius.circular(
                        BaterikuRadius.radius8,
                      ),
                    ),
                    child: LayoutBuilder(
                      builder: (context, constraints) {
                        final photo = SizedBox(
                          width: 122,
                          height: 78,
                          child: GaragePhoto(vehicle: vehicle),
                        );
                        final identity = Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          spacing: BaterikuSpace.space4,
                          children: [
                            Text(
                              vehicle.draft.plate,
                              style: BaterikuTypography.labelAction
                                  .toTextStyle(),
                            ),
                            Text(
                              vehicle.modelName,
                              style: BaterikuTypography.extended13Regular145pct
                                  .toTextStyle(),
                            ),
                            if (vehicle.primary)
                              const BaterikuStatusBadge(
                                kind: BaterikuStatusKind.success,
                                label: 'Primary',
                              ),
                          ],
                        );
                        return constraints.maxWidth >= 210 &&
                                MediaQuery.textScalerOf(context).scale(1) <= 1.5
                            ? Row(
                                spacing: BaterikuSpace.space8,
                                children: [
                                  photo,
                                  Expanded(child: identity),
                                ],
                              )
                            : Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                spacing: BaterikuSpace.space8,
                                children: [photo, identity],
                              );
                      },
                    ),
                  ),
                ),
              ),
            ),
            BaterikuControlAction(
              onActivate: onEdit,
              builder: (context, focused) => Semantics(
                button: true,
                label: 'Edit vehicle, ${vehicle.draft.plate}',
                onTap: onEdit,
                enabled: onEdit != null,
                child: SizedBox(
                  width: 48,
                  height: 48,
                  child: Center(
                    child: Container(
                      width: 40,
                      height: 40,
                      alignment: Alignment.center,
                      decoration: BoxDecoration(
                        color: const Color(0xfff4f8e8),
                        borderRadius: BorderRadius.circular(
                          BaterikuRadius.radius12,
                        ),
                        border: Border.all(
                          color: focused
                              ? BaterikuSemanticColors.surfaceAssistance
                              : const Color(0xffe0e8d8),
                          width: focused ? 2 : 1,
                        ),
                      ),
                      child: SvgPicture.asset(
                        BaterikuAssets.garageEditIcon,
                        excludeFromSemantics: true,
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          spacing: BaterikuSpace.space4,
          children: [
            Expanded(
              child: _GarageStat(label: 'Year', value: vehicle.draft.year),
            ),
            Expanded(
              child: _GarageStat(
                label: 'Fuel',
                value: vehicle.draft.fuel ?? 'Not added',
              ),
            ),
            Expanded(
              child: _GarageStat(
                label: 'Mileage',
                value: garageMileage(vehicle.draft.mileage),
              ),
            ),
          ],
        ),
        _Renewals(vehicle: vehicle),
        BaterikuButton(label: 'Book a Service', onPressed: onBook),
      ],
    ),
  );
}

class _GarageStat extends StatelessWidget {
  const _GarageStat({required this.label, required this.value});
  final String label, value;
  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    spacing: BaterikuSpace.space4,
    children: [
      Text(
        value,
        style: BaterikuTypography.extended13SemiBold145pct.toTextStyle(
          color: BaterikuSemanticColors.textPrimary,
        ),
      ),
      Text(
        label,
        style: BaterikuTypography.captionDefault.toTextStyle(
          color: BaterikuSemanticColors.textSecondary,
        ),
      ),
    ],
  );
}

class _Renewals extends StatelessWidget {
  const _Renewals({required this.vehicle});
  final GarageVehicle vehicle;
  @override
  Widget build(BuildContext context) => Container(
    decoration: BoxDecoration(
      color: const Color(0xfff1f5fa),
      borderRadius: BorderRadius.circular(BaterikuRadius.radius12),
    ),
    padding: const EdgeInsets.all(BaterikuSpace.space12),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      spacing: BaterikuSpace.space8,
      children: [
        Expanded(
          child: _GarageStat(
            label: 'Road tax expiry',
            value: garageDate(
              vehicle.reminders[GarageReminderKind.roadTax]?.date,
            ),
          ),
        ),
        Expanded(
          child: _GarageStat(
            label: 'Insurance expiry',
            value: garageDate(
              vehicle.reminders[GarageReminderKind.insurance]?.date,
            ),
          ),
        ),
      ],
    ),
  );
}

class _GarageDetails extends StatefulWidget {
  const _GarageDetails({
    required this.controller,
    required this.vehicleId,
    required this.onEdit,
    required this.onChanged,
    required this.onBookBattery,
    required this.onHistoryRecord,
    required this.serviceUnavailable,
  });
  final GarageController controller;
  final String vehicleId;
  final ValueChanged<GarageVehicle> onEdit;
  final VoidCallback onChanged;
  final ValueChanged<String> onBookBattery;
  final ValueChanged<RecordReference> onHistoryRecord;
  final bool serviceUnavailable;
  @override
  State<_GarageDetails> createState() => _GarageDetailsState();
}

class _GarageDetailsState extends State<_GarageDetails> {
  late final _history = widget.controller.history();
  late final _version = widget.controller.session.version;
  int _tab = 0;
  bool _removing = false;
  @override
  void dispose() {
    _history.dispose();
    super.dispose();
  }

  void _push(WidgetBuilder builder) => unawaited(
    Navigator.of(context).push<void>(MaterialPageRoute(builder: builder)),
  );
  Future<void> _remove(GarageVehicle vehicle) async {
    if (_removing) return;
    _removing = true;
    final removed = await showDialog<bool>(
      context: context,
      barrierDismissible: false,
      builder: (_) =>
          _RemoveVehicleDialog(controller: widget.controller, vehicle: vehicle),
    );
    _removing = false;
    if (mounted &&
        removed == true &&
        widget.controller.session.version == _version) {
      await widget.controller.load();
      if (mounted && widget.controller.session.version == _version) {
        widget.onChanged();
        Navigator.of(context).pop();
      }
    }
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      widget.controller.vehicles,
      widget.controller.session,
      _history,
    ]),
    builder: (context, _) {
      final vehicle = widget.controller.session.version == _version
          ? widget.controller.vehicle(widget.vehicleId)
          : null;
      if (vehicle == null) {
        return GaragePage(
          title: 'Vehicle Details',
          children: [
            GarageReadMessage(
              phase: widget.controller.vehicles.state.phase,
              subject: 'vehicle',
              onRetry: widget.controller.load,
            ),
          ],
        );
      }
      return GaragePage(
        title: 'Vehicle Details',
        children: [
          SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
              spacing: BaterikuSpace.space8,
              children: [
                BaterikuTab(
                  label: 'Vehicle Info',
                  selected: _tab == 0,
                  onSelected: () => setState(() => _tab = 0),
                ),
                const BaterikuTab(
                  label: 'Owner',
                  selected: false,
                  onSelected: null,
                ),
                BaterikuTab(
                  label: 'Booking History',
                  selected: _tab == 1,
                  onSelected: () {
                    setState(() => _tab = 1);
                    if (_history.state.phase == ReadPhase.initial) {
                      _history.load(vehicle.id);
                    }
                  },
                ),
              ],
            ),
          ),
          GaragePanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              spacing: BaterikuSpace.space12,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  spacing: BaterikuSpace.space8,
                  children: [
                    Expanded(child: GarageVehicleName(vehicle)),
                    if (vehicle.primary)
                      Text(
                        'Active',
                        style: BaterikuTypography.captionDefault.toTextStyle(
                          color: BaterikuLightColors.statusSuccessText,
                        ),
                      ),
                  ],
                ),
                AspectRatio(
                  aspectRatio: 300 / 138,
                  child: GaragePhoto(vehicle: vehicle, hero: true),
                ),
                BaterikuSummaryRow(
                  label: 'Road tax expiry',
                  amount: garageDate(
                    vehicle.reminders[GarageReminderKind.roadTax]?.date,
                  ),
                ),
                const Divider(
                  color: BaterikuNavigationColors.navigationDivider,
                  height: BaterikuStroke.stroke1,
                ),
                BaterikuSummaryRow(
                  label: 'Insurance expiry',
                  amount: garageDate(
                    vehicle.reminders[GarageReminderKind.insurance]?.date,
                  ),
                ),
              ],
            ),
          ),
          if (_tab == 0) ...[
            BaterikuShortcutRow(
              title: 'Battery warranty',
              detail: 'Check coverage and expiry',
              icon: BaterikuAssets.batteryIcon,
              onPressed: () => _push(
                (_) => _WarrantyScreen(
                  controller: widget.controller,
                  vehicle: vehicle,
                ),
              ),
            ),
            const GarageHeading('Maintenance'),
            BaterikuSettingsRow(
              title: 'Service Reminder',
              detail: 'By date, mileage or both',
              icon: BaterikuAssets.carIcon,
              onPressed: () => _push(
                (_) => GarageReminderScreen(
                  controller: widget.controller,
                  vehicle: vehicle,
                  renewal: false,
                  onChanged: widget.onChanged,
                ),
              ),
            ),
            BaterikuSettingsRow(
              title: 'Renewal Reminder',
              detail: 'For road tax or insurance',
              icon: BaterikuAssets.carIcon,
              onPressed: () => _push(
                (_) => GarageReminderScreen(
                  controller: widget.controller,
                  vehicle: vehicle,
                  renewal: true,
                  onChanged: widget.onChanged,
                ),
              ),
            ),
            BaterikuSettingsRow(
              title: 'Saved reminders',
              detail: 'Review service, road tax and insurance reminders',
              icon: BaterikuAssets.carIcon,
              onPressed: () => _push(
                (_) => _SavedReminders(
                  controller: widget.controller,
                  id: vehicle.id,
                  version: _version,
                  onChanged: widget.onChanged,
                ),
              ),
            ),
            BaterikuButton(
              label: 'Book a Service',
              onPressed: () => _push(
                (_) => _GarageBooking(
                  controller: widget.controller,
                  initialId: vehicle.id,
                  onChanged: widget.onChanged,
                  onBookBattery: widget.onBookBattery,
                  serviceUnavailable: widget.serviceUnavailable,
                ),
              ),
            ),
            GaragePanel(
              child: Column(
                spacing: BaterikuSpace.space8,
                children: [
                  BaterikuSummaryRow(
                    label: 'Plate number',
                    amount: vehicle.draft.plate,
                  ),
                  BaterikuSummaryRow(label: 'Make', amount: vehicle.draft.make),
                  BaterikuSummaryRow(
                    label: 'Model',
                    amount: vehicle.draft.model,
                  ),
                  BaterikuSummaryRow(label: 'Year', amount: vehicle.draft.year),
                  BaterikuSummaryRow(
                    label: 'Variant',
                    amount: vehicle.draft.variant ?? 'Not added',
                  ),
                  BaterikuSummaryRow(
                    label: 'Fuel type',
                    amount: vehicle.draft.fuel ?? 'Not added',
                  ),
                  BaterikuSummaryRow(
                    label: 'Colour',
                    amount: vehicle.draft.colour ?? 'Not added',
                  ),
                  BaterikuSummaryRow(
                    label: 'Mileage',
                    amount: garageMileage(vehicle.draft.mileage),
                  ),
                ],
              ),
            ),
            BaterikuButton(
              label: 'Edit vehicle',
              variant: ButtonVariant.secondary,
              onPressed: () => widget.onEdit(vehicle),
            ),
            BaterikuButton(
              label: 'Remove vehicle',
              variant: ButtonVariant.ghost,
              onPressed: () => _remove(vehicle),
            ),
            const GarageSupportingText(
              'Owner details require approved privacy and access rules.',
            ),
          ] else if (_history.state.phase == ReadPhase.empty)
            const GaragePanel(child: GarageHeading('No booking history yet'))
          else if (_history.state.currentData case final items?)
            for (final item in items)
              GaragePanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: BaterikuSpace.space8,
                  children: [
                    GarageHeading(item.title),
                    GarageSupportingText(item.detail),
                    BaterikuStatusBadge(
                      kind: item.status == 'Completed'
                          ? BaterikuStatusKind.success
                          : BaterikuStatusKind.info,
                      label: item.status,
                    ),
                    BaterikuButton(
                      label: 'View details',
                      variant: ButtonVariant.secondary,
                      onPressed: () => widget.onHistoryRecord(item.reference),
                    ),
                  ],
                ),
              )
          else
            GarageReadMessage(
              phase: _history.state.phase,
              subject: 'booking history',
              onRetry: () => _history.load(vehicle.id),
            ),
        ],
      );
    },
  );
}

class _SavedReminders extends StatelessWidget {
  const _SavedReminders({
    required this.controller,
    required this.id,
    required this.version,
    required this.onChanged,
  });
  final GarageController controller;
  final String id;
  final int version;
  final VoidCallback onChanged;
  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([controller.vehicles, controller.session]),
    builder: (context, _) {
      final vehicle = controller.session.version == version
          ? controller.vehicle(id)
          : null;
      return GaragePage(
        title: 'Saved reminders',
        primary: BaterikuFooterAction(
          label: 'Back to Vehicle Info',
          onPressed: () => Navigator.of(context).pop(),
        ),
        children: [
          if (vehicle == null)
            const GarageHeading('Reminders unavailable')
          else ...[
            GarageVehicleName(vehicle),
            for (final kind in GarageReminderKind.values)
              GaragePanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: BaterikuSpace.space8,
                  children: [
                    GarageHeading(kind.label),
                    if (vehicle.reminders[kind] case final reminder?) ...[
                      GarageSupportingText(reminder.description),
                      if (reminder.date != null)
                        GarageSupportingText(garageDate(reminder.date)),
                      if (reminder.mileage != null)
                        GarageSupportingText(garageMileage(reminder.mileage)),
                    ] else
                      const GarageSupportingText('No reminder set'),
                    BaterikuButton(
                      label: vehicle.reminders.containsKey(kind)
                          ? 'Edit reminder'
                          : 'Set reminder',
                      variant: ButtonVariant.secondary,
                      onPressed: () => Navigator.of(context).push<void>(
                        MaterialPageRoute(
                          builder: (_) => GarageReminderScreen(
                            controller: controller,
                            vehicle: vehicle,
                            renewal: kind != GarageReminderKind.service,
                            initialKind: kind,
                            onChanged: onChanged,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      );
    },
  );
}

class _RemoveVehicleDialog extends StatefulWidget {
  const _RemoveVehicleDialog({required this.controller, required this.vehicle});
  final GarageController controller;
  final GarageVehicle vehicle;
  @override
  State<_RemoveVehicleDialog> createState() => _RemoveVehicleDialogState();
}

class _RemoveVehicleDialogState extends State<_RemoveVehicleDialog> {
  late final _writes = widget.controller.writes();
  late final _attempt = widget.controller.attempt(
    RemoveGarageVehicle(widget.vehicle.id),
  );
  late final _version = widget.controller.session.version;
  Future<void> _remove() async {
    if (_writes.canReconcile) {
      await _writes.reconcile();
    } else {
      await _writes.submit(_attempt);
    }
    if (mounted &&
        _writes.state.confirmedData is GarageRemoved &&
        widget.controller.session.version == _version) {
      Navigator.of(context).pop(true);
    }
  }

  @override
  void dispose() {
    _writes.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_writes, widget.controller.session]),
    builder: (context, _) {
      final state = _writes.state;
      final valid = widget.controller.session.version == _version;
      final locked = state.isBusy || state.phase == SubmissionPhase.uncertain;
      return PopScope(
        canPop: !locked,
        child: Dialog(
          backgroundColor: BaterikuLightColors.surfaceBase,
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(BaterikuRadius.radius16),
          ),
          child: SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.all(BaterikuSpace.space16),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: BaterikuSpace.space16,
                children: [
                  const GarageHeading('Remove this vehicle from your Garage?'),
                  if (valid) GarageVehicleName(widget.vehicle),
                  const GarageSupportingText(
                    'This clears its service and renewal reminders. Past service and purchase records are kept.',
                  ),
                  if (state.phase == SubmissionPhase.retryAllowed ||
                      state.phase == SubmissionPhase.uncertain)
                    const BaterikuNotice(
                      kind: BaterikuNoticeKind.error,
                      title: 'Couldn’t remove vehicle',
                      message: 'Check the status or try again.',
                      liveRegion: true,
                    ),
                  TextButton(
                    onPressed:
                        valid &&
                            !state.isBusy &&
                            (_writes.canSubmit || _writes.canReconcile)
                        ? _remove
                        : null,
                    style: TextButton.styleFrom(
                      backgroundColor: BaterikuLightColors.statusErrorText,
                      foregroundColor: BaterikuLightColors.surfaceBase,
                      minimumSize: const Size(
                        0,
                        BaterikuComponentSizes.buttonBaselineHeight,
                      ),
                      padding: const EdgeInsets.symmetric(
                        vertical: BaterikuSpace.space16,
                        horizontal: BaterikuSpace.space24,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(
                          BaterikuRadius.radius12,
                        ),
                      ),
                      textStyle: BaterikuTypography.labelAction.toTextStyle(),
                    ),
                    child: Text(
                      state.isBusy
                          ? 'Removing…'
                          : state.phase == SubmissionPhase.uncertain
                          ? 'Check status'
                          : state.phase == SubmissionPhase.retryAllowed
                          ? 'Try again'
                          : 'Remove vehicle',
                    ),
                  ),
                  BaterikuButton(
                    label: 'Cancel',
                    variant: ButtonVariant.secondary,
                    onPressed: locked
                        ? null
                        : () => Navigator.of(context).pop(false),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
    },
  );
}

class _GarageBooking extends StatefulWidget {
  const _GarageBooking({
    required this.controller,
    required this.initialId,
    required this.onBookBattery,
    required this.serviceUnavailable,
    required this.onChanged,
  });
  final GarageController controller;
  final String initialId;
  final ValueChanged<String> onBookBattery;
  final bool serviceUnavailable;
  final VoidCallback onChanged;
  @override
  State<_GarageBooking> createState() => _GarageBookingState();
}

class _GarageBookingState extends State<_GarageBooking> {
  late String _id = widget.initialId;
  late final _version = widget.controller.session.version;
  String? _service;
  bool _unavailable = false, _step = false;
  static const services = [
    'Battery replacement',
    'Jump start',
    'Fuel Top Up',
    'Car Locksmith',
    'Tyre Repair and Replacement',
    'Towing',
    'Vehicle Diagnostic',
    'Periodical Service',
    'Aircond Service',
  ];

  void _addVehicle() {
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (formContext) => GarageVehicleForm(
          controller: widget.controller,
          onAuthenticate: () async => !widget.controller.isGuest,
          onChanged: widget.onChanged,
          onSaved: (vehicle) {
            if (!mounted || widget.controller.session.version != _version) {
              return;
            }
            Navigator.of(formContext).pop();
            setState(() {
              _id = vehicle.id;
              _unavailable = false;
            });
          },
          onOpenExisting: (id) {
            Navigator.of(formContext).pop();
            if (mounted && widget.controller.session.version == _version) {
              setState(() => _id = id);
            }
          },
        ),
      ),
    );
  }

  void _handoff(GarageVehicle vehicle) {
    if (_service == services.first) {
      widget.onBookBattery(vehicle.id);
      return;
    }
    final service = _service!;
    Navigator.of(context).push<void>(
      MaterialPageRoute(
        builder: (_) => ListenableBuilder(
          listenable: Listenable.merge([
            widget.controller.session,
            widget.controller.vehicles,
          ]),
          builder: (context, _) => GaragePage(
            title: service,
            primary: BaterikuFooterAction(
              label: 'Back',
              onPressed: () => Navigator.of(context).pop(),
            ),
            children: [
              if (widget.controller.session.version == _version &&
                  widget.controller.vehicle(vehicle.id) != null) ...[
                GaragePanel(child: GarageVehicleName(vehicle)),
                const GarageSupportingText(
                  'Development fixture destination · contact, location, schedule and pricing belong to the corresponding service module.',
                ),
              ] else
                const GarageHeading('Service unavailable'),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([
      widget.controller.vehicles,
      widget.controller.session,
    ]),
    builder: (context, _) {
      final available = widget.controller.session.version == _version;
      final vehicle = available ? widget.controller.vehicle(_id) : null;
      if (_step && vehicle != null) {
        return GaragePage(
          title: _service!,
          primary: BaterikuFooterAction(
            label: 'Continue to service',
            onPressed: () => _handoff(vehicle),
          ),
          secondary: BaterikuFooterAction(
            label: 'Cancel booking',
            onPressed: () => Navigator.of(context).pop(),
          ),
          children: [
            const GarageSupportingText('Step 1 · Vehicle'),
            const GarageHeading('Vehicle details'),
            GaragePanel(
              child: Column(
                spacing: BaterikuSpace.space8,
                children: [
                  BaterikuSummaryRow(
                    label: 'Plate number',
                    amount: vehicle.draft.plate,
                  ),
                  BaterikuSummaryRow(
                    label: 'Vehicle',
                    amount: vehicle.modelName,
                  ),
                  BaterikuSummaryRow(label: 'Year', amount: vehicle.draft.year),
                  BaterikuSummaryRow(
                    label: 'Fuel',
                    amount: vehicle.draft.fuel ?? 'Not added',
                  ),
                  BaterikuSummaryRow(
                    label: 'Mileage',
                    amount: garageMileage(vehicle.draft.mileage),
                  ),
                  BaterikuButton(
                    label: 'Change vehicle',
                    variant: ButtonVariant.ghost,
                    onPressed: () => setState(() => _step = false),
                  ),
                ],
              ),
            ),
            const GarageSupportingText('Next · Contact and location'),
          ],
        );
      }
      return GaragePage(
        title: 'Book a service',
        primary: BaterikuFooterAction(
          label: 'Continue',
          onPressed: vehicle == null || _service == null || _unavailable
              ? null
              : () {
                  if (widget.serviceUnavailable && _service == services.first) {
                    setState(() => _unavailable = true);
                    return;
                  }
                  setState(() => _step = true);
                },
        ),
        secondary: BaterikuFooterAction(
          label: 'Cancel',
          onPressed: () => Navigator.of(context).pop(),
        ),
        children: [
          if (!available)
            const GarageHeading('Vehicle unavailable')
          else ...[
            const GarageSupportingText(
              'Choose your vehicle and service. We’ll keep your vehicle details as you start the booking.',
            ),
            if (vehicle == null)
              const BaterikuNotice(
                kind: BaterikuNoticeKind.warning,
                title: 'Vehicle unavailable',
                message: 'Choose an available vehicle to continue.',
                liveRegion: true,
              ),
            BaterikuDropdownField<String>(
              label: 'Vehicle',
              options: [
                for (final row in widget.controller.currentVehicles)
                  BaterikuDropdownOption(value: row.id, label: row.title),
              ],
              value: vehicle?.id,
              onChanged: (id) => setState(() {
                _id = id;
                _unavailable = false;
              }),
            ),
            BaterikuButton(
              label: 'Add new vehicle',
              variant: ButtonVariant.ghost,
              onPressed: _addVehicle,
            ),
            BaterikuDropdownField<String>(
              label: 'Service',
              options: garageOptions(services),
              value: _service,
              placeholder: 'Choose a service',
              onChanged: (service) => setState(() {
                _service = service;
                _unavailable = false;
              }),
            ),
            const GarageSupportingText(
              'This starts a new request. You’ll confirm the location, schedule and current pricing before submitting.',
            ),
            if (_unavailable)
              const BaterikuNotice(
                kind: BaterikuNoticeKind.warning,
                title: 'Service unavailable',
                message: 'Choose another service or return to your vehicle.',
                liveRegion: true,
              ),
          ],
        ],
      );
    },
  );
}

class _WarrantyScreen extends StatefulWidget {
  const _WarrantyScreen({required this.controller, required this.vehicle});
  final GarageController controller;
  final GarageVehicle vehicle;
  @override
  State<_WarrantyScreen> createState() => _WarrantyScreenState();
}

class _WarrantyScreenState extends State<_WarrantyScreen> {
  late final _read = widget.controller.warranty();
  late final _version = widget.controller.session.version;
  @override
  void initState() {
    super.initState();
    _read.load(widget.vehicle.id);
  }

  @override
  void dispose() {
    _read.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_read, widget.controller.session]),
    builder: (context, _) {
      final valid = widget.controller.session.version == _version;
      final outcome = valid ? _read.state.currentData : null;
      return GaragePage(
        title: 'Battery warranty',
        primary: BaterikuFooterAction(
          label: 'Back to vehicle',
          onPressed: () => Navigator.of(context).pop(),
        ),
        children: [
          if (valid) GaragePanel(child: GarageVehicleName(widget.vehicle)),
          if (!valid)
            const GarageHeading('Warranty unavailable')
          else if (outcome == null)
            GarageReadMessage(
              phase: _read.state.phase,
              subject: 'warranty',
              onRetry: () => _read.load(widget.vehicle.id),
            )
          else
            GaragePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: BaterikuSpace.space12,
                children: [
                  GarageHeading(switch (outcome) {
                    GarageWarrantyOutcome.active => 'Active warranty',
                    GarageWarrantyOutcome.expired => 'Warranty expired',
                    GarageWarrantyOutcome.noRecord =>
                      'No warranty record found',
                    GarageWarrantyOutcome.unavailable => 'Warranty unavailable',
                  }),
                  const GarageSupportingText(
                    'Development fixture · full warranty details and inspection require the Battery Warranty module.',
                  ),
                  if (outcome == GarageWarrantyOutcome.unavailable)
                    BaterikuButton(
                      label: 'Try again',
                      variant: ButtonVariant.secondary,
                      onPressed: () => _read.load(widget.vehicle.id),
                    ),
                ],
              ),
            ),
        ],
      );
    },
  );
}
