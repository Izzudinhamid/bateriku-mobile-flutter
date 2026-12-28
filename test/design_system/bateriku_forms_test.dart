import 'dart:ui'
    show CheckedState, SemanticsAction, SemanticsValidationResult, Tristate;

import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/tokens/bateriku_tokens.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_dropdown_field.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_option_row.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_text_field.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_text_link.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_toggle_controls.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

const _options = [
  BaterikuDropdownOption(value: 'city', label: 'Honda City'),
  BaterikuDropdownOption(value: 'myvi', label: 'Perodua Myvi'),
  BaterikuDropdownOption(value: 'saga', label: 'Proton Saga'),
];

Widget _host(Widget child, {double width = 356, double scale = 1}) =>
    MaterialApp(
      theme: BaterikuTheme.verifiedLight,
      home: Builder(
        builder: (context) => MediaQuery(
          data: MediaQuery.of(context)
              .copyWith(textScaler: TextScaler.linear(scale)),
          child: Scaffold(
            body: SafeArea(
              child: SingleChildScrollView(
                child: Center(
                  child: SizedBox(width: width, child: child),
                ),
              ),
            ),
          ),
        ),
      ),
    );

void main() {
  testWidgets('field draws the Figma baseline and the approved focus colors', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const BaterikuTextField(
          label: 'Phone',
          placeholder: 'Enter a value',
          helperText: 'Optional',
        ),
      ),
    );
    final field = find.byType(TextField);
    final defaultBorder =
        tester.widget<TextField>(field).decoration!.enabledBorder!
            as OutlineInputBorder;
    expect(tester.getSize(field).height, 48);
    expect(defaultBorder.borderRadius, BorderRadius.circular(12));
    expect(
      defaultBorder.borderSide.color,
      BaterikuSemanticColors.borderControl,
    );
    await tester.tap(field);
    await tester.pumpAndSettle();
    final input = tester.widget<TextField>(field);
    final focusedBorder =
        input.decoration!.focusedBorder! as OutlineInputBorder;
    expect(
      focusedBorder.borderSide.color,
      BaterikuSemanticColors.surfaceAssistance,
    );
    expect(focusedBorder.borderSide.width, 2);
    expect(input.style!.color, BaterikuSemanticColors.surfaceAssistance);
    expect(input.cursorColor, BaterikuSemanticColors.surfaceAssistance);
    expect(
      tester.widget<Text>(find.text('Phone')).style!.color,
      BaterikuSemanticColors.surfaceAssistance,
    );
  });

  testWidgets(
    'field-specific errors announce recovery and retain other input and focus',
    (tester) async {
      final controller = TextEditingController();
      final focus = FocusNode();
      addTearDown(controller.dispose);
      addTearDown(focus.dispose);
      final error = ValueNotifier<String?>('Enter a name to continue.');
      addTearDown(error.dispose);
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              const BaterikuTextField(label: 'Phone'),
              ValueListenableBuilder(
                valueListenable: error,
                builder: (context, value, _) => BaterikuTextField(
                  label: 'Name',
                  controller: controller,
                  focusNode: focus,
                  errorText: value,
                ),
              ),
            ],
          ),
        ),
      );
      final phone = find.byType(TextField).first;
      final name = find.byType(TextField).last;
      await tester.enterText(phone, '5550123');
      await tester.tap(name);
      await tester.pumpAndSettle();
      expect(
        find.bySemanticsLabel('Name: Enter a name to continue.'),
        findsOneWidget,
      );
      expect(
        tester
            .getSemantics(find.bySemanticsLabel('Name'))
            .getSemanticsData()
            .validationResult,
        SemanticsValidationResult.invalid,
      );
      final focusedBorder =
          tester.widget<TextField>(name).decoration!.focusedBorder!
              as OutlineInputBorder;
      expect(
        focusedBorder.borderSide.color,
        BaterikuLightColors.statusErrorText,
      );
      await tester.enterText(name, 'Ahmad');
      error.value = null;
      await tester.pumpAndSettle();
      expect(focus.hasFocus, isTrue);
      expect(controller.text, 'Ahmad');
      expect(find.text('5550123'), findsOneWidget);
      expect(find.text('Enter a name to continue.'), findsNothing);
    },
  );

  testWidgets(
    'read-only input can focus and disabled input cannot edit or focus',
    (tester) async {
      final readOnly = TextEditingController(text: 'Copied value');
      final focus = FocusNode();
      addTearDown(readOnly.dispose);
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        _host(
          Column(
            children: [
              BaterikuTextField(
                label: 'Read-only',
                controller: readOnly,
                readOnly: true,
                helperText: 'Available to copy',
              ),
              BaterikuTextField(
                label: 'Disabled input',
                controller: readOnly,
                focusNode: focus,
                enabled: false,
              ),
            ],
          ),
          width: 220,
          scale: 2,
        ),
      );
      final fields = find.byType(EditableText);
      expect(tester.widget<EditableText>(fields.first).readOnly, isTrue);
      await tester.tap(fields.first);
      await tester.pumpAndSettle();
      expect(
        tester.widget<EditableText>(fields.first).focusNode.hasFocus,
        isTrue,
      );
      await tester.tap(fields.last, warnIfMissed: false);
      expect(focus.canRequestFocus, isFalse);
      expect(readOnly.text, 'Copied value');
      expect(
        tester.widget<Text>(find.text('Available to copy')).style!.color,
        BaterikuSemanticColors.textPrimary,
      );
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('dropdown keyboard selection and dismissal restore focus', (
    tester,
  ) async {
    final trigger = FocusNode();
    addTearDown(trigger.dispose);
    String? selected = 'city';
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => Column(
            children: [
              BaterikuDropdownField<String>(
                label: 'Vehicle',
                options: _options,
                value: selected,
                focusNode: trigger,
                onChanged: (value) => setState(() => selected = value),
              ),
              const SizedBox(height: 220),
              const Text('Outside the field'),
            ],
          ),
        ),
      ),
    );
    trigger.requestFocus();
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(find.text('Perodua Myvi'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(selected, 'myvi');
    expect(trigger.hasPrimaryFocus, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(find.text('Proton Saga'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(find.text('Proton Saga'), findsNothing);
    expect(selected, 'myvi');
    await tester.tap(find.text('Perodua Myvi'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Proton Saga'));
    await tester.pumpAndSettle();
    expect(selected, 'saga');
    expect(trigger.hasPrimaryFocus, isTrue);
    await tester.tap(find.text('Proton Saga'));
    await tester.pumpAndSettle();
    await tester.binding.handlePopRoute();
    await tester.pumpAndSettle();
    expect(find.text('Honda City'), findsNothing);
    expect(selected, 'saga');
    expect(trigger.hasPrimaryFocus, isTrue);
    await tester.tap(find.text('Proton Saga'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Outside the field'));
    await tester.pumpAndSettle();
    expect(find.text('Honda City'), findsNothing);
    expect(selected, 'saga');
  });

  testWidgets(
    'floating dropdown matches input width and keeps following field and footer stationary',
    (tester) async {
      String? value;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => Column(
              children: [
                BaterikuDropdownField<String>(
                  label: 'Vehicle',
                  options: _options,
                  value: value,
                  placeholder: 'Choose a vehicle',
                  helperText: 'Helper stays here',
                  onChanged: (next) => setState(() => value = next),
                ),
                const BaterikuTextField(
                  label: 'Registration',
                  placeholder: 'Following field',
                ),
                const SizedBox(height: 220),
                const Text('Footer action'),
              ],
            ),
          ),
        ),
      );
      final anchor = find.byType(RawMenuAnchor);
      final menu = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Vehicle options',
      );
      final helper = find.text('Helper stays here');
      final following = find.byType(BaterikuTextField);
      final footer = find.text('Footer action');
      final before = [
        for (final finder in [anchor, helper, following, footer])
          tester.getRect(finder),
      ];
      await tester.tap(anchor);
      await tester.pumpAndSettle();
      expect(menu, findsOneWidget);
      final rect = tester.getRect(menu);
      expect(rect.left, before[0].left);
      expect(rect.width, before[0].width);
      expect(rect.top, before[0].bottom + BaterikuSpace.space8);
      expect([
        for (final finder in [anchor, helper, following, footer])
          tester.getRect(finder),
      ], before);
      await tester.tap(find.text('Perodua Myvi'));
      await tester.pumpAndSettle();
      expect(value, 'myvi');
      expect(menu, findsNothing);
      expect(tester.getRect(following), before[2]);
      expect(tester.getRect(footer), before[3]);
    },
  );

  testWidgets(
    'long dropdown opens above within safe area and scrolls independently at 2x',
    (tester) async {
      tester.view.physicalSize = const Size(360, 640);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 24, left: 12, right: 12);
      tester.view.viewInsets = const FakeViewPadding(bottom: 200);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      addTearDown(tester.view.resetViewInsets);
      final formScroll = ScrollController();
      addTearDown(formScroll.dispose);
      int? selected;
      await tester.pumpWidget(
        MaterialApp(
          theme: BaterikuTheme.verifiedLight,
          home: Builder(
            builder: (context) => MediaQuery(
              data: MediaQuery.of(context)
                  .copyWith(textScaler: TextScaler.linear(2)),
              child: Scaffold(
                body: SafeArea(
                  child: SingleChildScrollView(
                    controller: formScroll,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: Column(
                        children: [
                          const SizedBox(height: 220),
                          StatefulBuilder(
                            builder: (context, setState) =>
                                BaterikuDropdownField<int>(
                                  label: 'Year',
                                  options: [
                                    for (var year = 2026; year >= 2000; year--)
                                      BaterikuDropdownOption(
                                        value: year,
                                        label: '$year',
                                      ),
                                  ],
                                  value: selected,
                                  placeholder: 'Select year',
                                  onChanged: (year) =>
                                      setState(() => selected = year),
                                ),
                          ),
                          const SizedBox(height: 350),
                        ],
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      );
      final anchor = find.byType(RawMenuAnchor);
      await tester.pumpAndSettle();
      final anchorRect = tester.getRect(anchor);
      final originalOffset = formScroll.offset;
      await tester.tap(anchor);
      await tester.pumpAndSettle();
      final menu = find.byWidgetPredicate(
        (w) => w is Semantics && w.properties.label == 'Year options',
      );
      final rect = tester.getRect(menu);
      expect(rect.width, anchorRect.width);
      expect(rect.left, anchorRect.left);
      expect(rect.bottom, closeTo(anchorRect.top - BaterikuSpace.space8, .5));
      expect(rect.top, greaterThanOrEqualTo(24));
      expect(rect.bottom, lessThanOrEqualTo(440));
      final menuScrollable = find.descendant(
        of: menu,
        matching: find.byType(Scrollable),
      );
      final menuPosition = tester
          .state<ScrollableState>(menuScrollable)
          .position;
      expect(menuPosition.maxScrollExtent, greaterThan(0));
      for (
        var attempt = 0;
        attempt < 8 && find.text('2000').hitTestable().evaluate().isEmpty;
        attempt++
      ) {
        await tester.drag(menuScrollable, const Offset(0, -350));
        await tester.pumpAndSettle();
      }
      expect(find.text('2000').hitTestable(), findsOneWidget);
      expect(formScroll.offset, originalOffset);
      expect(tester.getRect(anchor), anchorRect);
      await tester.tap(find.text('2000'));
      await tester.pumpAndSettle();
      expect(selected, 2000);
      expect(menu, findsNothing);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'disabling an open picker removes its overlay without selecting',
    (tester) async {
      final enabled = ValueNotifier(true);
      addTearDown(enabled.dispose);
      String? selected;
      await tester.pumpWidget(
        _host(
          ValueListenableBuilder<bool>(
            valueListenable: enabled,
            builder: (context, active, _) => BaterikuDropdownField<String>(
              label: 'Vehicle',
              options: active ? _options : const [],
              value: selected,
              placeholder: 'Select vehicle',
              onChanged: active ? (value) => selected = value : null,
            ),
          ),
        ),
      );
      await tester.tap(find.byType(RawMenuAnchor));
      await tester.pumpAndSettle();
      expect(find.text('Honda City'), findsOneWidget);
      enabled.value = false;
      await tester.pumpAndSettle();
      expect(find.text('Honda City'), findsNothing);
      expect(selected, isNull);
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('disabled dropdown and toggle controls expose no tap action', (
    tester,
  ) async {
    await tester.pumpWidget(
      _host(
        const Column(
          children: [
            BaterikuDropdownField<String>(
              label: 'Disabled picker',
              options: _options,
              value: null,
              onChanged: null,
              placeholder: 'Pick a vehicle',
            ),
            BaterikuCheckbox(
              label: 'Disabled checkbox',
              value: true,
              onChanged: null,
            ),
            BaterikuSwitch(
              label: 'Disabled switch',
              value: false,
              onChanged: null,
            ),
          ],
        ),
      ),
    );
    for (final label in [
      'Disabled picker',
      'Disabled checkbox',
      'Disabled switch',
    ]) {
      expect(
        tester
            .getSemantics(find.bySemanticsLabel(label))
            .getSemanticsData()
            .hasAction(SemanticsAction.tap),
        isFalse,
      );
    }
    await tester.tap(find.text('Pick a vehicle'));
    await tester.pumpAndSettle();
    expect(find.text('Honda City'), findsNothing);
    expect(find.text('Off · Unavailable'), findsOneWidget);
    expect(find.text('Checked · Unavailable'), findsOneWidget);
  });

  testWidgets(
    'radio navigation skips disabled options and updates selection text',
    (tester) async {
      final a = FocusNode();
      final b = FocusNode();
      final c = FocusNode();
      for (final node in [a, b, c]) {
        addTearDown(node.dispose);
      }
      String? choice = 'call';
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => RadioGroup<String>(
              groupValue: choice,
              onChanged: (value) => setState(() => choice = value),
              child: Column(
                children: [
                  BaterikuOptionRow(
                    value: 'call',
                    title: 'Phone call',
                    focusNode: a,
                  ),
                  BaterikuOptionRow(
                    value: 'email',
                    title: 'Email',
                    enabled: false,
                    focusNode: b,
                  ),
                  BaterikuOptionRow(
                    value: 'message',
                    title: 'Text message',
                    focusNode: c,
                  ),
                ],
              ),
            ),
          ),
          width: 240,
          scale: 2,
        ),
      );
      a.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
      await tester.pumpAndSettle();
      expect(choice, 'message');
      expect(c.hasFocus, isTrue);
      expect(b.hasFocus, isFalse);
      final selected = tester
          .getSemantics(find.bySemanticsLabel('Text message'))
          .getSemanticsData();
      expect(selected.flagsCollection.isChecked, CheckedState.isTrue);
      expect(find.text('Not selected · Unavailable'), findsOneWidget);
      await tester.tap(find.text('Email'));
      expect(choice, 'message');
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets(
    'toggle responds to keyboard and uses the approved thumb colors',
    (tester) async {
      final focus = FocusNode();
      addTearDown(focus.dispose);
      bool value = false;
      await tester.pumpWidget(
        _host(
          StatefulBuilder(
            builder: (context, setState) => BaterikuSwitch(
              label: 'Updates',
              value: value,
              focusNode: focus,
              onChanged: (next) => setState(() => value = next),
            ),
          ),
        ),
      );
      bool hasThumb(Color color) => tester
          .widgetList<DecoratedBox>(
            find.descendant(
              of: find.byType(BaterikuSwitch),
              matching: find.byType(DecoratedBox),
            ),
          )
          .any((widget) {
            final decoration = widget.decoration;
            return decoration is BoxDecoration &&
                decoration.shape == BoxShape.circle &&
                decoration.color == color;
          });
      expect(hasThumb(BaterikuSemanticColors.surfaceAssistance), isTrue);
      focus.requestFocus();
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(value, isTrue);
      expect(hasThumb(BaterikuLightColors.surfaceBase), isTrue);
      expect(find.text('On'), findsOneWidget);
      final switchNode = tester
          .getSemantics(find.bySemanticsLabel('Updates'))
          .getSemanticsData();
      expect(switchNode.flagsCollection.isToggled, Tristate.isTrue);
    },
  );

  testWidgets(
    'text link uses the approved token and an accessible tap target',
    (tester) async {
      var activations = 0;
      await tester.pumpWidget(
        _host(
          Builder(
            builder: (context) => Align(
              alignment: Alignment.centerLeft,
              child: BaterikuTextLink(
                label: 'Edit',
                onPressed: () {
                  activations++;
                  Navigator.of(context).push<void>(
                    MaterialPageRoute(
                      builder: (_) =>
                          const Scaffold(body: Text('Edit destination')),
                    ),
                  );
                },
              ),
            ),
          ),
        ),
      );
      final textButton = find.byType(TextButton);
      expect(tester.getSize(textButton).width, greaterThanOrEqualTo(44));
      expect(tester.getSize(textButton).height, greaterThanOrEqualTo(44));
      expect(
        tester
            .widget<TextButton>(textButton)
            .style!
            .foregroundColor!
            .resolve({}),
        BaterikuLightColors.statusInfoText,
      );
      await tester.tap(find.text('Edit'));
      await tester.pumpAndSettle();
      expect(activations, 1);
      expect(find.text('Edit destination'), findsOneWidget);
      await tester.binding.handlePopRoute();
      await tester.pumpAndSettle();
      expect(find.text('Edit'), findsOneWidget);
    },
  );
}
