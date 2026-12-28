// Retain the SDK compatibility export until the project adopts the split Cupertino package.
// ignore: deprecated_member_use
import 'package:flutter/cupertino.dart' show CupertinoPicker;
import 'package:material_ui/material_ui.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../../app/state/submission_state.dart';
import '../../design_system/assets/bateriku_assets.dart';
import '../../design_system/tokens/bateriku_tokens.dart';
import '../../design_system/theme/bateriku_theme.dart';
import '../../design_system/widgets/bateriku_button.dart';
import '../../design_system/widgets/bateriku_cards.dart';
import '../../design_system/widgets/bateriku_control_action.dart';
import '../../design_system/widgets/bateriku_field_frame.dart';
import '../../design_system/widgets/bateriku_option_row.dart';
import '../../design_system/widgets/bateriku_feedback.dart';
import '../../design_system/widgets/bateriku_stacked_footer.dart';
import '../../design_system/widgets/bateriku_text_field.dart';
import 'garage_ui.dart';
import 'state/garage_controller.dart';

class GarageReminderScreen extends StatefulWidget {
  const GarageReminderScreen({
    super.key,
    required this.controller,
    required this.vehicle,
    required this.renewal,
    required this.onChanged,
    this.initialKind,
  });
  final GarageController controller;
  final GarageVehicle vehicle;
  final bool renewal;
  final GarageReminderKind? initialKind;
  final VoidCallback onChanged;
  @override
  State<GarageReminderScreen> createState() => _GarageReminderScreenState();
}

class _GarageReminderScreenState extends State<GarageReminderScreen> {
  late var _writes = widget.controller.writes();
  late GarageReminderKind _kind =
      widget.initialKind ??
      (widget.renewal
          ? GarageReminderKind.roadTax
          : GarageReminderKind.service);
  final _description = TextEditingController();
  final _mileage = TextEditingController();
  DateTime? _date;
  GarageAttempt? _attempt;
  late final int _version = widget.controller.session.version;

  @override
  void initState() {
    super.initState();
    _readReminder();
  }

  void _readReminder() {
    final saved = widget.vehicle.reminders[_kind];
    _description.text = saved?.description ?? '';
    _mileage.text = saved?.mileage?.toString() ?? '';
    _date = saved?.date;
  }

  void _edit(VoidCallback change) => setState(() {
    if (_attempt != null) {
      _writes.dispose();
      _writes = widget.controller.writes();
      _attempt = null;
    }
    change();
  });
  Future<void> _pick() async {
    final date = await Navigator.of(context).push<DateTime>(
      MaterialPageRoute(
        builder: (_) => GarageDatePicker(
          initial: _date ?? widget.controller.repository.fixtureToday,
        ),
      ),
    );
    if (mounted &&
        date != null &&
        widget.controller.session.version == _version) {
      _edit(() => _date = date);
    }
  }

  bool get _valid => widget.renewal
      ? _date != null
      : _description.text.trim().isNotEmpty &&
            (_date != null || (int.tryParse(_mileage.text) ?? 0) > 0) &&
            (_mileage.text.isEmpty || (int.tryParse(_mileage.text) ?? 0) > 0);

  Future<void> _save() async {
    if (!_valid ||
        !_writes.canSubmit ||
        widget.controller.session.version != _version) {
      return;
    }
    FocusScope.of(context).unfocus();
    _attempt ??= widget.controller.attempt(
      SaveGarageReminder(widget.vehicle.id, (
        kind: _kind,
        description: widget.renewal ? _kind.label : _description.text.trim(),
        date: _date,
        mileage: widget.renewal ? null : int.tryParse(_mileage.text),
      )),
    );
    await _writes.submit(_attempt!);
    await _afterWrite();
  }

  Future<void> _afterWrite() async {
    if (mounted && _writes.state.confirmedData is GarageSaved) {
      await widget.controller.load();
      if (mounted && widget.controller.session.version == _version) {
        widget.onChanged();
      }
    }
  }

  @override
  void dispose() {
    _writes.dispose();
    _description.dispose();
    _mileage.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: Listenable.merge([_writes, widget.controller.session]),
    builder: (context, _) {
      if (widget.controller.session.version != _version) {
        return const GaragePage(
          title: 'My Garage',
          children: [GarageHeading('Reminder unavailable')],
        );
      }
      final state = _writes.state;
      final locked = state.isBusy || state.phase == SubmissionPhase.uncertain;
      if (state.confirmedData case GarageSaved(:final vehicle)) {
        final saved = vehicle.reminders[_kind];
        return GaragePage(
          title: 'Reminder saved',
          primary: BaterikuFooterAction(
            label: 'Back to Vehicle Info',
            onPressed: () => Navigator.of(context).pop(),
          ),
          children: [
            BaterikuNotice(
              kind: BaterikuNoticeKind.success,
              title: 'Reminder saved',
              message: vehicle.title,
              liveRegion: true,
            ),
            if (saved != null)
              GaragePanel(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  spacing: BaterikuSpace.space8,
                  children: [
                    GarageHeading(saved.description),
                    if (saved.date != null)
                      BaterikuSummaryRow(
                        label: 'Scheduled date',
                        amount: garageDate(saved.date),
                      ),
                    if (saved.mileage != null)
                      BaterikuSummaryRow(
                        label: 'Mileage',
                        amount: garageMileage(saved.mileage),
                      ),
                  ],
                ),
              ),
          ],
        );
      }
      return GaragePage(
        title: widget.renewal ? 'Renewal reminder' : 'Service reminder',
        canPop: !locked,
        primary: BaterikuFooterAction(
          label: state.phase == SubmissionPhase.uncertain
              ? 'Check status'
              : state.phase == SubmissionPhase.retryAllowed
              ? 'Try again'
              : 'Save reminder',
          isLoading: state.isBusy,
          onPressed: state.phase == SubmissionPhase.uncertain
              ? () async {
                  await _writes.reconcile();
                  await _afterWrite();
                }
              : !locked && _valid
              ? _save
              : null,
        ),
        secondary: BaterikuFooterAction(
          label: 'Cancel',
          onPressed: locked ? null : () => Navigator.of(context).maybePop(),
        ),
        children: [
          GarageHeading(
            widget.renewal
                ? 'Set a renewal reminder'
                : 'Set a service reminder',
          ),
          GarageSupportingText(
            widget.renewal
                ? 'Choose what is expiring and enter the expiration date.'
                : 'Choose a date, mileage, or both. Fill in at least one schedule.',
          ),
          GarageVehicleName(widget.vehicle),
          if (widget.renewal)
            RadioGroup<GarageReminderKind>(
              groupValue: _kind,
              onChanged: (kind) {
                if (!locked && kind != null) {
                  _edit(() {
                    _kind = kind;
                    _readReminder();
                  });
                }
              },
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                spacing: BaterikuSpace.space8,
                children: [
                  const GarageSupportingText('Renewal type'),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final options = [
                        BaterikuOptionRow(
                          value: GarageReminderKind.roadTax,
                          title: 'Road tax',
                          enabled: !locked,
                        ),
                        BaterikuOptionRow(
                          value: GarageReminderKind.insurance,
                          title: 'Insurance',
                          enabled: !locked,
                        ),
                      ];
                      if (constraints.maxWidth < 320 ||
                          MediaQuery.textScalerOf(context).scale(1) > 1.25) {
                        return Column(
                          spacing: BaterikuSpace.space8,
                          children: options,
                        );
                      }
                      return Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        spacing: BaterikuSpace.space8,
                        children: [
                          for (final option in options) Expanded(child: option),
                        ],
                      );
                    },
                  ),
                ],
              ),
            ),
          if (!widget.renewal)
            BaterikuTextField(
              label: 'Service description',
              controller: _description,
              enabled: !locked,
              placeholder: 'Enter a service description',
              onChanged: (_) => _edit(() {}),
            ),
          GarageHeading(
            widget.renewal ? 'Renewal dates' : 'Date-based schedule',
          ),
          _GarageDateField(
            label: widget.renewal ? 'Expiration Date' : 'Next Service Date',
            date: _date,
            onSelect: locked ? null : _pick,
          ),
          if (_date != null)
            BaterikuButton(
              label: 'Clear date',
              variant: ButtonVariant.ghost,
              onPressed: locked ? null : () => _edit(() => _date = null),
            ),
          if (!widget.renewal) const GarageHeading('Mileage-based schedule'),
          if (!widget.renewal)
            BaterikuTextField(
              label: 'Service at mileage reading',
              controller: _mileage,
              enabled: !locked,
              keyboardType: TextInputType.number,
              placeholder: 'Enter odometer reading',
              errorText:
                  _mileage.text.isNotEmpty &&
                      (int.tryParse(_mileage.text) ?? 0) <= 0
                  ? 'Enter a valid mileage'
                  : null,
              onChanged: (_) => _edit(() {}),
            ),
          if (widget.renewal)
            const GarageSupportingText(
              'The reminder is set to 30 days before expiry, or today if it expires sooner.',
            ),
          if (widget.renewal && _date != null)
            GaragePanel(
              child: BaterikuSummaryRow(
                label: 'Reminder starts',
                amount: garageDate(
                  _reminderStart(
                    _date!,
                    widget.controller.repository.fixtureToday,
                  ),
                ),
              ),
            ),
          if (state.phase == SubmissionPhase.retryAllowed ||
              state.phase == SubmissionPhase.uncertain ||
              state.phase == SubmissionPhase.unauthorized)
            BaterikuNotice(
              kind: BaterikuNoticeKind.error,
              liveRegion: true,
              title: 'Couldn’t save reminder',
              message: locked
                  ? 'Check the status before trying again.'
                  : 'Your entries are retained. Try again.',
            ),
        ],
      );
    },
  );
}

/// Both reminder types use the same field-shaped date picker trigger. The
/// date wheel owns the draft; cancelling never changes the selected value.
class _GarageDateField extends StatelessWidget {
  const _GarageDateField({
    required this.label,
    required this.date,
    required this.onSelect,
  });

  final String label;
  final DateTime? date;
  final VoidCallback? onSelect;

  @override
  Widget build(BuildContext context) {
    final value = date == null ? 'Select a date' : garageDate(date);
    final enabled = onSelect != null;
    return BaterikuControlAction(
      onActivate: onSelect,
      builder: (context, focused) => BaterikuFieldFrame(
        label: label,
        enabled: enabled,
        focused: focused,
        control: Semantics(
          button: true,
          enabled: enabled,
          label: '$label, $value',
          onTap: onSelect,
          excludeSemantics: true,
          child: Container(
            constraints: const BoxConstraints(
              minHeight: BaterikuComponentSizes.fieldBaselineHeight,
            ),
            padding: const EdgeInsets.symmetric(
              horizontal: BaterikuSpace.space16,
              vertical: BaterikuSpace.space12,
            ),
            decoration: BoxDecoration(
              color: enabled
                  ? BaterikuLightColors.surfaceBase
                  : BaterikuSemanticColors.surfaceSoft,
              borderRadius: BorderRadius.circular(BaterikuRadius.radius12),
              border: Border.all(
                color: focused
                    ? BaterikuSemanticColors.surfaceAssistance
                    : BaterikuSemanticColors.borderControl,
                width: focused
                    ? BaterikuStroke.stroke2
                    : BaterikuStroke.stroke1,
              ),
            ),
            child: Row(
              spacing: BaterikuSpace.space12,
              children: [
                Expanded(
                  child: Text(
                    value,
                    style: BaterikuTypography.bodyInput.toTextStyle(
                      color: enabled && date != null
                          ? BaterikuSemanticColors.surfaceAssistance
                          : BaterikuSemanticColors.textSecondary,
                    ),
                  ),
                ),
                SvgPicture.asset(
                  BaterikuAssets.calendarIcon,
                  width: BaterikuComponentSizes.fieldIconExtent,
                  height: BaterikuComponentSizes.fieldIconExtent,
                  excludeFromSemantics: true,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

DateTime _reminderStart(DateTime expiry, DateTime today) {
  final start = expiry.subtract(const Duration(days: 30));
  return start.isBefore(today) ? today : start;
}

class GarageDatePicker extends StatefulWidget {
  const GarageDatePicker({super.key, required this.initial});
  final DateTime initial;
  @override
  State<GarageDatePicker> createState() => _GarageDatePickerState();
}

class _GarageDatePickerState extends State<GarageDatePicker> {
  late int _year = widget.initial.year.clamp(2026, 2031),
      _month = widget.initial.month,
      _day = widget.initial.day;
  int get _lastDay => DateTime(_year, _month + 1, 0).day;
  DateTime get _date => DateTime(_year, _month, _day.clamp(1, _lastDay));
  void _change(VoidCallback change) => setState(() {
    change();
    _day = _day.clamp(1, _lastDay);
  });
  @override
  Widget build(BuildContext context) => GaragePage(
    title: 'Select date',
    primary: BaterikuFooterAction(
      label: 'Confirm date',
      onPressed: () => Navigator.of(context).pop(_date),
    ),
    secondary: BaterikuFooterAction(
      label: 'Cancel',
      onPressed: () => Navigator.of(context).pop(),
    ),
    children: [
      GaragePanel(child: GarageHeading(garageDate(_date))),
      Row(
        children: [
          _wheel(
            'Day',
            [for (var n = 1; n <= _lastDay; n++) n.toString().padLeft(2, '0')],
            _day - 1,
            (i) => _change(() => _day = i + 1),
          ),
          _wheel(
            'Month',
            const [
              'Jan',
              'Feb',
              'Mar',
              'Apr',
              'May',
              'Jun',
              'Jul',
              'Aug',
              'Sep',
              'Oct',
              'Nov',
              'Dec',
            ],
            _month - 1,
            (i) => _change(() => _month = i + 1),
          ),
          _wheel(
            'Year',
            [for (var n = 2026; n <= 2031; n++) '$n'],
            _year - 2026,
            (i) => _change(() => _year = i + 2026),
          ),
        ],
      ),
    ],
  );

  Widget _wheel(
    String label,
    List<String> values,
    int initial,
    ValueChanged<int> onChanged,
  ) => Expanded(
    child: Column(
      children: [
        GarageSupportingText(label),
        SizedBox(
          height: 180,
          child: _DateWheel(
            key: ValueKey('$label-${values.length}'),
            label: label,
            values: values,
            initial: initial,
            onChanged: onChanged,
          ),
        ),
      ],
    ),
  );
}

class _DateWheel extends StatefulWidget {
  const _DateWheel({
    super.key,
    required this.label,
    required this.values,
    required this.initial,
    required this.onChanged,
  });
  final String label;
  final List<String> values;
  final int initial;
  final ValueChanged<int> onChanged;
  @override
  State<_DateWheel> createState() => _DateWheelState();
}

class _DateWheelState extends State<_DateWheel> {
  late final _scroll = FixedExtentScrollController(initialItem: widget.initial);
  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Semantics(
    label: widget.label,
    child: CupertinoPicker(
      scrollController: _scroll,
      itemExtent: MediaQuery.textScalerOf(context).scale(48),
      onSelectedItemChanged: widget.onChanged,
      children: [
        for (final value in widget.values)
          Center(
            child: Text(
              value,
              style: BaterikuTypography.bodyInput.toTextStyle(),
            ),
          ),
      ],
    ),
  );
}
