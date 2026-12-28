import 'package:material_ui/material_ui.dart';

import '../design_system/theme/bateriku_text_styles.dart';
import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_button.dart';
import '../design_system/widgets/bateriku_dropdown_field.dart';
import '../design_system/widgets/bateriku_option_row.dart';
import '../design_system/widgets/bateriku_stacked_footer.dart';
import '../design_system/widgets/bateriku_text_field.dart';
import '../design_system/widgets/bateriku_text_link.dart';
import '../design_system/widgets/bateriku_toggle_controls.dart';

const _vehicles = [
  BaterikuDropdownOption(value: 'city', label: 'Honda City'),
  BaterikuDropdownOption(value: 'myvi', label: 'Perodua Myvi'),
  BaterikuDropdownOption(value: 'saga', label: 'Proton Saga'),
  BaterikuDropdownOption(value: 'vios', label: 'Toyota Vios'),
];

class FormsGallery extends StatefulWidget {
  const FormsGallery({super.key});

  @override
  State<FormsGallery> createState() => _FormsGalleryState();
}

enum _FormPreview { states, onboarding, booking }

class _FormsGalleryState extends State<FormsGallery> {
  _FormPreview _preview = _FormPreview.states;

  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.all(BaterikuSpace.space16),
    children: [
      Text('Forms', style: Theme.of(context).textTheme.titleLarge),
      const SizedBox(height: BaterikuSpace.space8),
      Wrap(
        spacing: BaterikuSpace.space8,
        children: [
          for (final (mode, label) in const [
            (_FormPreview.states, 'Component states'),
            (_FormPreview.onboarding, 'Mock onboarding'),
            (_FormPreview.booking, 'Mock booking'),
          ])
            ChoiceChip(
              label: Text(label),
              selected: _preview == mode,
              selectedColor: BaterikuFormColors.dropdownSelectedSurface,
              backgroundColor: BaterikuLightColors.surfaceBase,
              checkmarkColor: BaterikuSemanticColors.textPrimary,
              labelStyle: BaterikuTypography.labelField.toTextStyle(
                color: BaterikuSemanticColors.textPrimary,
              ),
              side: const BorderSide(
                color: BaterikuSemanticColors.borderControl,
              ),
              onSelected: (_) => setState(() => _preview = mode),
            ),
        ],
      ),
      const SizedBox(height: BaterikuSpace.space16),
      // Keep fixture controllers and selection alive across preview changes.
      ExcludeFocus(
        excluding: _preview != _FormPreview.states,
        child: Offstage(
          offstage: _preview != _FormPreview.states,
          child: const _ComponentStates(),
        ),
      ),
      ExcludeFocus(
        excluding: _preview != _FormPreview.onboarding,
        child: Offstage(
          offstage: _preview != _FormPreview.onboarding,
          child: const _MockForm(),
        ),
      ),
      ExcludeFocus(
        excluding: _preview != _FormPreview.booking,
        child: Offstage(
          offstage: _preview != _FormPreview.booking,
          child: const _MockForm(booking: true),
        ),
      ),
    ],
  );
}

class _ComponentStates extends StatefulWidget {
  const _ComponentStates();

  @override
  State<_ComponentStates> createState() => _ComponentStatesState();
}

class _ComponentStatesState extends State<_ComponentStates> {
  final _filled = TextEditingController(text: 'Ahmad Firdaus');
  final _readOnly = TextEditingController(text: 'Ahmad Firdaus');
  String? _vehicle = 'city';
  String? _errorVehicle;
  int? _sampleYear;
  String? _contact = 'call';
  bool _checked = false;
  bool _alerts = true;

  @override
  void dispose() {
    _filled.dispose();
    _readOnly.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: BaterikuSpace.space16,
    children: [
      Text('BaterikuTextField', style: Theme.of(context).textTheme.titleMedium),
      const BaterikuTextField(
        label: 'Default · Field label',
        placeholder: 'Enter a value',
        helperText: 'Use the details registered to your vehicle.',
      ),
      const BaterikuTextField(
        label: 'Focus with tap or Tab',
        placeholder: 'Enter a value',
      ),
      BaterikuTextField(label: 'Filled · Name', controller: _filled),
      const BaterikuTextField(
        label: 'Error · Vehicle registration',
        placeholder: 'Enter a registration',
        errorText: 'Enter a valid vehicle registration.',
      ),
      BaterikuTextField(
        label: 'Read only · Registered owner',
        controller: _readOnly,
        readOnly: true,
        helperText: 'You can select and copy this value.',
      ),
      const BaterikuTextField(
        label: 'Disabled · Field label',
        placeholder: 'Enter a value',
        enabled: false,
      ),
      Text(
        'BaterikuDropdownField',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      const BaterikuDropdownField<String>(
        label: 'Disabled · Vehicle model',
        options: _vehicles,
        value: null,
        onChanged: null,
        placeholder: 'Select a vehicle',
      ),
      BaterikuDropdownField<String>(
        label: 'Interactive · Vehicle model',
        options: _vehicles,
        value: _vehicle,
        onChanged: (value) => setState(() => _vehicle = value),
        placeholder: 'Select a vehicle',
        helperText: 'The floating list leaves the field below in place.',
      ),
      BaterikuDropdownField<String>(
        label: 'Error · Another vehicle',
        options: _vehicles,
        value: _errorVehicle,
        onChanged: (value) => setState(() => _errorVehicle = value),
        placeholder: 'Select a vehicle',
        errorText: _errorVehicle == null
            ? 'Select a vehicle to continue.'
            : null,
      ),
      BaterikuDropdownField<int>(
        label: 'Long list · Sample year',
        options: [
          for (var year = 2026; year >= 2000; year--)
            BaterikuDropdownOption(value: year, label: '$year'),
        ],
        value: _sampleYear,
        onChanged: (year) => setState(() => _sampleYear = year),
        placeholder: 'Select a sample year',
        helperText: 'Scroll inside the menu to reach older years.',
      ),
      Text('BaterikuOptionRow', style: Theme.of(context).textTheme.titleMedium),
      RadioGroup<String>(
        groupValue: _contact,
        onChanged: (value) => setState(() => _contact = value),
        child: const Column(
          spacing: BaterikuSpace.space8,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            BaterikuOptionRow(
              value: 'call',
              title: 'Phone call',
              detail: 'Speak to a technician.',
            ),
            BaterikuOptionRow(
              value: 'message',
              title: 'Text message',
              detail: 'Receive an update in writing.',
            ),
            BaterikuOptionRow(value: 'email', title: 'Email', enabled: false),
          ],
        ),
      ),
      RadioGroup<String>(
        groupValue: 'email',
        onChanged: (_) {},
        child: const BaterikuOptionRow(
          value: 'email',
          title: 'Email · Selected and disabled',
          enabled: false,
        ),
      ),
      Text(
        'BaterikuCheckbox and BaterikuSwitch',
        style: Theme.of(context).textTheme.titleMedium,
      ),
      BaterikuCheckbox(
        label: 'Share vehicle details',
        value: _checked,
        onChanged: (value) => setState(() => _checked = value),
      ),
      const BaterikuCheckbox(
        label: 'Disabled checked example',
        value: true,
        onChanged: null,
      ),
      const BaterikuCheckbox(
        label: 'Disabled unchecked example',
        value: false,
        onChanged: null,
      ),
      BaterikuSwitch(
        label: 'Booking updates',
        value: _alerts,
        onChanged: (value) => setState(() => _alerts = value),
      ),
      const BaterikuSwitch(
        label: 'Disabled on example',
        value: true,
        onChanged: null,
      ),
      const BaterikuSwitch(
        label: 'Disabled off example',
        value: false,
        onChanged: null,
      ),
      Align(
        alignment: AlignmentDirectional.centerStart,
        child: BaterikuTextLink(
          label: 'Edit vehicle details',
          onPressed: () => showDialog<void>(
            context: context,
            builder: (context) => AlertDialog(
              title: const Text('Vehicle details'),
              content: const Text('This Gallery example has no customer data.'),
              actions: [
                BaterikuButton(
                  label: 'Back',
                  onPressed: () => Navigator.pop(context),
                ),
              ],
            ),
          ),
        ),
      ),
    ],
  );
}

class _MockForm extends StatefulWidget {
  const _MockForm({this.booking = false});

  final bool booking;

  @override
  State<_MockForm> createState() => _MockFormState();
}

class _MockFormState extends State<_MockForm> {
  final _name = TextEditingController(text: 'Ahmad Firdaus');
  final _phone = TextEditingController();
  final _phoneFocus = FocusNode();
  String? _choice;
  bool _showErrors = false;
  bool _saved = false;

  @override
  void dispose() {
    _name.dispose();
    _phone.dispose();
    _phoneFocus.dispose();
    super.dispose();
  }

  bool get _phoneValid => _phone.text.trim().isNotEmpty;

  void _submit() {
    setState(() {
      _showErrors = true;
      _saved = _phoneValid && _choice != null;
    });
    if (!_phoneValid) _phoneFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final booking = widget.booking;
    final options = booking
        ? _vehicles
        : const [
            BaterikuDropdownOption(value: 'my', label: 'Malaysia (+60)'),
            BaterikuDropdownOption(value: 'sg', label: 'Singapore (+65)'),
          ];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      spacing: BaterikuSpace.space16,
      children: [
        Text(
          booking ? 'Booking contact' : 'Onboarding phone entry',
          style: Theme.of(context).textTheme.titleMedium,
        ),
        if (booking)
          BaterikuTextField(label: 'Contact name', controller: _name),
        BaterikuDropdownField<String>(
          label: booking ? 'Vehicle model' : 'Country code',
          placeholder: booking ? 'Select a vehicle' : 'Select a country code',
          options: options,
          value: _choice,
          onChanged: (value) => setState(() {
            _choice = value;
            _saved = false;
          }),
          errorText: _showErrors && _choice == null
              ? booking
                    ? 'Select a vehicle to continue.'
                    : 'Select a country code to continue.'
              : null,
        ),
        BaterikuTextField(
          label: 'Phone number',
          controller: _phone,
          focusNode: _phoneFocus,
          placeholder: 'Enter a phone number',
          keyboardType: TextInputType.phone,
          textInputAction: TextInputAction.done,
          errorText: _showErrors && !_phoneValid
              ? 'Enter a phone number to continue.'
              : null,
          onChanged: (_) => setState(() => _saved = false),
          onSubmitted: (_) => _submit(),
        ),
        if (_saved)
          Semantics(liveRegion: true, child: const Text('Example accepted')),
        if (booking)
          BaterikuStackedFooter(
            primary: BaterikuFooterAction(
              label: 'Continue',
              onPressed: _submit,
            ),
            secondary: BaterikuFooterAction(
              label: 'Hide keyboard',
              onPressed: () => FocusManager.instance.primaryFocus?.unfocus(),
            ),
          )
        else
          BaterikuButton(label: 'Continue', onPressed: _submit),
      ],
    );
  }
}
