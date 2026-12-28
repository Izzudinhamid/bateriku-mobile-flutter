import 'package:material_ui/material_ui.dart';

import '../../app/state/submission_state.dart';
import '../../design_system/widgets/bateriku_dropdown_field.dart';
import '../../design_system/widgets/bateriku_button.dart';
import '../../design_system/widgets/bateriku_cards.dart';
import '../../design_system/widgets/bateriku_option_row.dart';
import '../../design_system/tokens/bateriku_tokens.dart';
import '../../design_system/widgets/bateriku_feedback.dart';
import '../../design_system/widgets/bateriku_stacked_footer.dart';
import '../../design_system/widgets/bateriku_text_field.dart';
import 'garage_ui.dart';
import 'garage_vehicle_success_screen.dart';
import 'state/garage_controller.dart';

class GarageVehicleForm extends StatefulWidget {
  const GarageVehicleForm({
    super.key,
    required this.controller,
    this.existing,
    required this.onAuthenticate,
    required this.onSaved,
    required this.onChanged,
    required this.onOpenExisting,
  });
  final GarageController controller;
  final GarageVehicle? existing;
  final Future<bool> Function() onAuthenticate;
  final ValueChanged<GarageVehicle> onSaved;
  final VoidCallback onChanged;
  final ValueChanged<String> onOpenExisting;

  @override
  State<GarageVehicleForm> createState() => _GarageVehicleFormState();
}

class _GarageVehicleFormState extends State<GarageVehicleForm> {
  late final _catalogue = widget.controller.catalogue();
  late var _writes = widget.controller.writes();
  late final _plate = TextEditingController(text: widget.existing?.draft.plate);
  late final _mileage = TextEditingController(
    text: widget.existing?.draft.mileage?.toString(),
  );
  final _plateFocus = FocusNode();
  late String? _make = widget.existing?.draft.make,
      _model = widget.existing?.draft.model,
      _year = widget.existing?.draft.year,
      _variant = widget.existing?.draft.variant,
      _fuel = widget.existing?.draft.fuel,
      _colour = widget.existing?.draft.colour;
  late int _version;
  GarageAttempt? _attempt;
  int? _reportedAttempt;
  bool _authenticating = false, _review = false, _invalidated = false;
  bool _differentPlate = false;
  bool _completingSave = false;
  bool get _editing => widget.existing != null;

  @override
  void initState() {
    super.initState();
    _version = widget.controller.session.version;
    if (!_editing) widget.controller.events.record(GarageEvent.enteredForm);
    widget.controller.session.addListener(_sessionChanged);
    _catalogue.load('catalogue');
  }

  void _sessionChanged() {
    if (_authenticating && widget.controller.session.accountId != null) {
      _version = widget.controller.session.version;
      return;
    }
    if (_version != widget.controller.session.version) {
      _plate.clear();
      _mileage.clear();

      setState(() => _invalidated = true);
    }
  }

  void _startNewAttempt() {
    if (_attempt == null) return;
    _writes.dispose();
    _writes = widget.controller.writes();
    _attempt = null;
  }

  void _changed(VoidCallback change) => setState(() {
    _startNewAttempt();
    change();
  });

  VehicleDraft get _draft => (
    plate: _plate.text.trim(),
    make: _make ?? '',
    model: _model ?? '',
    year: _year ?? '',
    variant: _variant,
    fuel: _fuel,
    colour: _colour,
    mileage: int.tryParse(_mileage.text),
  );
  bool get _valid =>
      _plate.text.trim().isNotEmpty &&
      widget.controller.repository.plateError(_plate.text) == null &&
      _catalogue.state.currentData?.supports(_draft) == true &&
      (_mileage.text.isEmpty || (int.tryParse(_mileage.text) ?? -1) >= 0);

  bool get _hasChanges {
    final original = widget.existing?.draft;
    if (original == null) return true;
    final current = _draft;
    final normalizePlate = widget.controller.repository.normalizePlate;
    return normalizePlate(current.plate) != normalizePlate(original.plate) ||
        current.make != original.make ||
        current.model != original.model ||
        current.year != original.year ||
        current.variant != original.variant ||
        current.fuel != original.fuel ||
        current.colour != original.colour ||
        current.mileage != original.mileage;
  }

  bool get _canSave => _valid && _hasChanges;

  Future<void> _save() async {
    if (!_canSave || _authenticating || _invalidated) return;
    FocusScope.of(context).unfocus();
    if (widget.controller.isGuest) {
      setState(() => _authenticating = true);
      final success = await widget.onAuthenticate();
      if (!mounted) return;
      setState(() {
        _authenticating = false;
        _review = success && !widget.controller.isGuest;
        if (_review) {
          _writes.dispose();
          _writes = widget.controller.writes();
        }
      });
      return;
    }
    if (!_writes.canSubmit) return;
    if (!_editing && _writes.state.phase == SubmissionPhase.retryAllowed) {
      widget.controller.events.record(GarageEvent.retry);
    }
    _attempt ??= widget.controller.attempt(
      SaveGarageVehicle(_draft, vehicleId: widget.existing?.id),
    );
    await _writes.submit(_attempt!);
    await _afterSave();
  }

  Future<void> _reconcile() async {
    await _writes.reconcile();
    await _afterSave();
  }

  Future<void> _afterSave() async {
    if (!mounted || _invalidated) return;
    final result = _writes.state.confirmedData;
    final attemptId = _attempt?.id;
    if (result == null || attemptId == null || _reportedAttempt == attemptId) {
      return;
    }
    _reportedAttempt = attemptId;
    if (!_editing && result is GarageDuplicate) {
      widget.controller.events.record(GarageEvent.duplicate);
    }
    if (result is GarageSaved) {
      if (!_editing) widget.controller.events.record(GarageEvent.confirmedSave);
      await widget.controller.load();
      if (mounted &&
          !_invalidated &&
          widget.controller.session.version == _version) {
        widget.onChanged();
      }
    }
  }

  Future<void> _completeSave(GarageVehicle vehicle) async {
    if (_completingSave ||
        _invalidated ||
        widget.controller.session.version != _version) {
      return;
    }
    setState(() => _completingSave = true);
    // If the post-save refresh failed, retry the read only. The confirmed
    // write and its stable record ID must never be submitted again.
    if (widget.controller.vehicle(vehicle.id) == null) {
      await widget.controller.load();
    }
    if (mounted &&
        !_invalidated &&
        widget.controller.session.version == _version) {
      widget.onSaved(vehicle);
    }
  }

  Widget _savedVehicle(GarageVehicle vehicle) => ListenableBuilder(
    listenable: widget.controller.vehicles,
    builder: (context, _) => GarageVehicleSuccessScreen(
      title: _editing ? 'Edit Car' : 'Add a vehicle',
      heading: _editing
          ? 'Vehicle details updated'
          : 'Vehicle added successfully',
      message: _editing
          ? 'Your changes have been saved successfully.'
          : 'Your vehicle is ready to use in My Garage.',
      vehicle: vehicle,
      pending: _completingSave || widget.controller.vehicles.state.isBusy,
      onDone: () => _completeSave(vehicle),
    ),
  );

  @override
  void dispose() {
    widget.controller.session.removeListener(_sessionChanged);
    _catalogue.dispose();
    _writes.dispose();
    _plate.dispose();
    _mileage.dispose();
    _plateFocus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_catalogue, _writes]),
    builder: (context, _) {
      if (_invalidated) {
        return const GaragePage(
          title: 'My Garage',
          children: [GarageHeading('Vehicle details unavailable')],
        );
      }
      final state = _writes.state;
      final locked =
          _authenticating ||
          state.isBusy ||
          state.phase == SubmissionPhase.uncertain;
      if (state.confirmedData case GarageSaved(:final vehicle)) {
        return _savedVehicle(vehicle);
      }
      final duplicate = state.confirmedData is GarageDuplicate
          ? state.confirmedData as GarageDuplicate
          : null;
      final review = _review && duplicate == null;
      final isCancelAction = duplicate == null && !review;
      final catalogue = _catalogue.state.currentData;
      final canEdit = !locked && !review;
      final correctPlate =
          !_editing &&
          widget.controller.repository.plateError(_plate.text) != null;
      Widget dropdown(
        String label,
        String placeholder,
        String? value,
        List<String> options,
        ValueChanged<String> changed,
      ) => BaterikuDropdownField<String>(
        label: label,
        placeholder: placeholder,
        options: garageOptions(options),
        value: options.contains(value) ? value : null,
        onChanged: canEdit && options.isNotEmpty
            ? (value) => _changed(() => changed(value))
            : null,
      );
      return GaragePage(
        title: review
            ? 'Review vehicle draft'
            : _editing
            ? 'Edit Car'
            : 'Add a vehicle',
        canPop: !locked,
        actionMessage: duplicate == null
            ? null
            : const BaterikuFeedbackBanner(
                tone: BaterikuBannerTone.negative,
                title: 'This plate is already in My Garage.',
                message: '',
                liveRegion: true,
              ),
        primary: BaterikuFooterAction(
          label: duplicate != null
              ? 'View existing vehicle'
              : state.phase == SubmissionPhase.uncertain
              ? 'Check status'
              : state.phase == SubmissionPhase.retryAllowed
              ? 'Try again'
              : correctPlate
              ? 'Correct plate'
              : _editing
              ? 'Save changes'
              : 'Save Vehicle',
          isLoading: state.isBusy || _authenticating,
          onPressed: duplicate != null
              ? () => widget.onOpenExisting(duplicate.existingId)
              : state.phase == SubmissionPhase.uncertain
              ? _reconcile
              : correctPlate && !locked
              ? () {
                  widget.controller.events.record(GarageEvent.invalidInput);
                  _plateFocus.requestFocus();
                }
              : _canSave && !locked
              ? _save
              : null,
        ),
        secondary: BaterikuFooterAction(
          label: duplicate != null
              ? 'Use a different plate'
              : review
              ? 'Keep as draft'
              : 'Cancel',
          variant: isCancelAction ? ButtonVariant.ghost : null,
          labelColor: isCancelAction
              ? BaterikuSemanticColors.surfaceAssistance
              : null,
          showArrow: !isCancelAction,
          onPressed: locked
              ? null
              : duplicate != null
              ? () {
                  _changed(() {
                    _plate.clear();
                    _review = false;
                    _differentPlate = true;
                  });
                  _plateFocus.requestFocus();
                }
              : review
              ? () => setState(() => _review = false)
              : () => Navigator.of(context).maybePop(),
        ),
        children: [
          if (review) ...[
            const BaterikuNotice(
              kind: BaterikuNoticeKind.success,
              title: 'Signed in',
              message: 'Your vehicle details are ready to save.',
              liveRegion: true,
            ),
            GaragePanel(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: BaterikuSpace.space12,
                children: [
                  GarageHeading('${_draft.make} ${_draft.model}'),
                  BaterikuSummaryRow(
                    label: 'Registration',
                    amount: _draft.plate,
                  ),
                  BaterikuSummaryRow(label: 'Make', amount: _draft.make),
                  BaterikuSummaryRow(label: 'Model', amount: _draft.model),
                  BaterikuSummaryRow(label: 'Year', amount: _draft.year),
                  if (_draft.variant case final variant?)
                    BaterikuSummaryRow(label: 'Variant', amount: variant),
                  if (_draft.fuel case final fuel?)
                    BaterikuSummaryRow(label: 'Fuel type', amount: fuel),
                  if (_draft.colour case final colour?)
                    BaterikuSummaryRow(label: 'Colour', amount: colour),
                ],
              ),
            ),
            if (catalogue == null)
              GarageReadMessage(
                phase: _catalogue.state.phase,
                subject: 'vehicle options',
                onRetry: () => _catalogue.load('catalogue'),
              ),
          ] else ...[
            if (!_editing)
              const GarageSupportingText(
                'Required fields are marked with an asterisk (*).',
              )
            else
              const GarageSupportingText(
                'Update your vehicle details for future services.',
              ),
            if (catalogue == null)
              GarageReadMessage(
                phase: _catalogue.state.phase,
                subject: 'vehicle options',
                onRetry: () => _catalogue.load('catalogue'),
              ),
            BaterikuTextField(
              label: 'Plate number *',
              controller: _plate,
              focusNode: _plateFocus,
              enabled: canEdit,
              placeholder: _differentPlate
                  ? 'Enter a different plate number'
                  : 'Enter plate number',
              errorText: duplicate != null
                  ? 'This plate is already in My Garage.'
                  : widget.controller.repository.plateError(_plate.text),
              onChanged: (_) => _changed(() {}),
            ),
            dropdown(
              'Manufacturer *',
              'Select manufacturer',
              _make,
              catalogue?.models.keys.toList() ?? [],
              (value) {
                if (_make != value) {
                  _make = value;
                  _model = _year = _variant = _fuel = null;
                }
              },
            ),
            dropdown(
              'Model *',
              _make == null ? 'Choose a manufacturer first' : 'Select model',
              _model,
              catalogue?.models[_make] ?? [],
              (value) {
                if (_model != value) {
                  _model = value;
                  _year = _variant = _fuel = null;
                }
              },
            ),
            dropdown(
              'Year *',
              _model == null ? 'Choose a model first' : 'Select year',
              _year,
              catalogue?.years[_model] ?? [],
              (value) => _year = value,
            ),
            dropdown(
              'Variant (optional)',
              'Select variant',
              _variant,
              catalogue?.variants[_model] ?? [],
              (value) => _variant = value,
            ),
            dropdown(
              'Fuel Type (optional)',
              'Select a fuel type',
              _fuel,
              catalogue?.fuels[_model] ?? [],
              (value) => _fuel = value,
            ),
            GarageSupportingText('Colour (optional)'),
            BaterikuButton(
              label: _colour ?? 'No colour selected',
              variant: ButtonVariant.secondary,
              onPressed: canEdit && catalogue != null
                  ? () async {
                      final choice = await Navigator.of(context)
                          .push<(String?,)>(
                            MaterialPageRoute(
                              builder: (_) => _GarageColourPicker(
                                colours: catalogue.colours,
                                initial: _colour,
                              ),
                            ),
                          );
                      if (mounted && !_invalidated && choice != null) {
                        _changed(() => _colour = choice.$1);
                      }
                    }
                  : null,
            ),
            if (_editing)
              BaterikuTextField(
                label: 'Mileage (optional)',
                controller: _mileage,
                enabled: canEdit,
                keyboardType: TextInputType.number,
                onChanged: (_) => _changed(() {}),
              ),
          ],
          if (state.phase == SubmissionPhase.retryAllowed ||
              state.phase == SubmissionPhase.uncertain ||
              state.phase == SubmissionPhase.unauthorized)
            BaterikuNotice(
              kind: BaterikuNoticeKind.error,
              liveRegion: true,
              title: 'Couldn’t save vehicle',
              message: state.phase == SubmissionPhase.uncertain
                  ? 'Check the status of this save before trying again.'
                  : 'Your entries are retained. Try again when available.',
            ),
        ],
      );
    },
  );
}

/// The source colour selection is a separate confirmation screen; clearing
/// is an acknowledged choice and dismissing leaves the previous colour intact.
class _GarageColourPicker extends StatefulWidget {
  const _GarageColourPicker({required this.colours, required this.initial});
  final List<String> colours;
  final String? initial;
  @override
  State<_GarageColourPicker> createState() => _GarageColourPickerState();
}

class _GarageColourPickerState extends State<_GarageColourPicker> {
  late String? _selected =
      widget.initial == null || widget.colours.contains(widget.initial)
      ? widget.initial
      : 'Custom';
  late final _custom = TextEditingController(
    text: _selected == 'Custom' && widget.initial != 'Custom'
        ? widget.initial
        : '',
  );
  @override
  void dispose() {
    _custom.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => GaragePage(
    title: 'Choose colour',
    primary: BaterikuFooterAction(
      label: 'Apply colour',
      onPressed:
          _selected == null ||
              (_selected == 'Custom' && _custom.text.trim().isEmpty)
          ? null
          : () => Navigator.of(
              context,
            ).pop((_selected == 'Custom' ? _custom.text.trim() : _selected,)),
    ),
    secondary: BaterikuFooterAction(
      label: 'Cancel',
      onPressed: () => Navigator.of(context).pop(),
    ),
    children: [
      RadioGroup<String>(
        groupValue: _selected,
        onChanged: (value) => setState(() => _selected = value),
        child: Column(
          spacing: BaterikuSpace.space8,
          children: [
            for (final colour in widget.colours)
              BaterikuOptionRow(value: colour, title: colour),
          ],
        ),
      ),
      if (_selected == 'Custom')
        BaterikuTextField(
          label: 'Custom colour',
          controller: _custom,
          onChanged: (_) => setState(() {}),
        ),
      BaterikuButton(
        label: 'Clear colour',
        variant: ButtonVariant.ghost,
        onPressed: () => Navigator.of(context).pop(const (null,)),
      ),
    ],
  );
}
