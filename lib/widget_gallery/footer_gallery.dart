import 'package:material_ui/material_ui.dart';

import '../design_system/tokens/bateriku_tokens.dart';
import '../design_system/widgets/bateriku_stacked_footer.dart';

enum _ActionState { enabled, disabled, loading }

class FooterGallery extends StatefulWidget {
  const FooterGallery({super.key});

  @override
  State<FooterGallery> createState() => _FooterGalleryState();
}

class _FooterGalleryState extends State<FooterGallery> {
  static const _keyboardPreviewColor = BaterikuSemanticColors.surfaceAssistance;

  bool _stacked = true;
  bool _longContent = false;
  _ActionState _primaryState = _ActionState.enabled;
  _ActionState _secondaryState = _ActionState.enabled;
  int _activations = 0;
  String? _lastAction;

  BaterikuFooterAction _action(String label, _ActionState state) {
    return BaterikuFooterAction(
      label: label,
      isLoading: state == _ActionState.loading,
      onPressed: state == _ActionState.disabled
          ? null
          : () => setState(() {
              _activations++;
              _lastAction = label;
            }),
    );
  }

  @override
  Widget build(BuildContext context) => CustomScrollView(
    slivers: [
      SliverPadding(
        padding: const EdgeInsets.all(BaterikuSpace.space16),
        sliver: SliverList.list(
          children: [
            Text(
              'BaterikuStackedFooter',
              style: Theme.of(context).textTheme.titleMedium,
            ),
            Wrap(
              spacing: BaterikuSpace.space8,
              children: [
                ChoiceChip(
                  label: const Text('Primary only'),
                  selected: !_stacked,
                  onSelected: (_) => setState(() => _stacked = false),
                ),
                ChoiceChip(
                  label: const Text('Stacked actions'),
                  selected: _stacked,
                  onSelected: (_) => setState(() => _stacked = true),
                ),
              ],
            ),
            _StateChoices(
              label: 'Primary',
              state: _primaryState,
              onChanged: (state) => setState(() => _primaryState = state),
            ),
            if (_stacked)
              _StateChoices(
                label: 'Secondary',
                state: _secondaryState,
                onChanged: (state) => setState(() => _secondaryState = state),
              ),
            SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Scrollable content'),
              thumbColor: WidgetStateProperty.resolveWith(
                (states) => states.contains(WidgetState.selected)
                    ? BaterikuLightColors.surfaceBase
                    : BaterikuSemanticColors.surfaceAssistance,
              ),
              value: _longContent,
              onChanged: (value) => setState(() => _longContent = value),
            ),
            Text(
              _lastAction == null
                  ? 'Activations: $_activations'
                  : 'Activations: $_activations · $_lastAction',
            ),
            if (_longContent)
              for (final label in const [
                'Service selection',
                'Vehicle details',
                'Service location',
                'Appointment time',
                'Contact information',
                'Booking summary',
              ])
                ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(label),
                  subtitle: const Text('Gallery fixture'),
                ),
            const Padding(
              padding: EdgeInsets.only(top: BaterikuSpace.space12),
              child: TextField(
                style: TextStyle(color: _keyboardPreviewColor),
                cursorColor: _keyboardPreviewColor,
                decoration: InputDecoration(
                  labelText: 'Keyboard preview',
                  floatingLabelStyle: TextStyle(color: _keyboardPreviewColor),
                  focusedBorder: UnderlineInputBorder(
                    borderSide: BorderSide(
                      color: _keyboardPreviewColor,
                      width: BaterikuStroke.stroke2,
                    ),
                  ),
                ),
              ),
            ),
          ],
        ),
      ),
      SliverFillRemaining(
        hasScrollBody: false,
        child: Align(
          alignment: Alignment.bottomCenter,
          child: BaterikuStackedFooter(
            primary: _action('Continue', _primaryState),
            secondary: _stacked ? _action('Cancel', _secondaryState) : null,
          ),
        ),
      ),
    ],
  );
}

class _StateChoices extends StatelessWidget {
  const _StateChoices({
    required this.label,
    required this.state,
    required this.onChanged,
  });

  final String label;
  final _ActionState state;
  final ValueChanged<_ActionState> onChanged;

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label),
      Wrap(
        spacing: BaterikuSpace.space8,
        children: [
          for (final (value, name) in const [
            (_ActionState.enabled, 'Enabled'),
            (_ActionState.disabled, 'Disabled'),
            (_ActionState.loading, 'Loading'),
          ])
            ChoiceChip(
              key: ValueKey('$label ${value.name}'),
              label: Text(name),
              selected: state == value,
              onSelected: (_) => onChanged(value),
            ),
        ],
      ),
    ],
  );
}
