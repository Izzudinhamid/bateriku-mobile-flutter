import 'dart:convert';
import 'dart:io';
import 'dart:ui';

import 'package:bateriku_ui/design_system/tokens/bateriku_tokens.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../tool/design_tokens.dart';

typedef _Json = Map<String, Object?>;

_Json _objectAt(_Json root, String path) =>
    path.split('.').fold(root, (object, part) => object[part]! as _Json);

List<_Json> _variants(_Json root, String pattern) =>
    (_objectAt(root, 'components.patterns.$pattern')['variants']! as List)
        .cast<_Json>();

void _pointAlias(_Json inventory, String path, String mode, String target) {
  _objectAt(inventory, '$path.values')[mode] = {
    'ref': target,
    'mode': mode,
    'variableId': _objectAt(inventory, '$target.source')['variableId'],
  };
}

Matcher _validationError(String reason) => throwsA(
  isA<FormatException>().having(
    (error) => error.message,
    'message',
    contains(reason),
  ),
);

void main() {
  final source = File('docs/design_system/design_tokens.json')
      .readAsStringSync();
  final baseline = File('docs/design_system/design_token_baseline.json')
      .readAsStringSync();
  final inventory = DesignTokenInventory.parse(source);

  _Json copyInventory() => jsonDecode(source) as _Json;

  void rejects(_Json json, String reason) {
    expect(
      () => DesignTokenInventory.parse(jsonEncode(json)),
      _validationError(reason),
    );
  }

  void rejectsBaseline(_Json json, String reason) {
    final candidate = DesignTokenInventory.parse(jsonEncode(json));
    expect(
      () => candidate.validateBaseline(baseline),
      _validationError(reason),
    );
  }

  test('the checked-in inventory matches the reviewed Figma baseline', () {
    expect(() => inventory.validateBaseline(baseline), returnsNormally);
  });

  test('Figma aliases resolve to their source values in each mode', () {
    expect(
      inventory.resolve('semantic.color.textSecondary', 'Default'),
      inventory.resolve('primitives.color.hex687073', 'Default'),
    );
    expect(
      inventory.resolve('semantic.color.surfaceBase', 'Light'),
      inventory.resolve('primitives.color.white', 'Light'),
    );
    expect(
      inventory.resolve('semantic.color.surfaceBase', 'Dark'),
      inventory.resolve('primitives.color.nearBlack', 'Dark'),
    );
    expect(
      inventory.resolve('components.tokens.bannerGap6', 'TER Theme'),
      inventory.resolve('primitives.dimension.importedMeasurement6', 'Mode 1'),
    );
    expect(BaterikuLightColors.brandPrimary, BaterikuPrimitiveColors.green500);
  });

  test('generated values keep Flutter dimensions and Figma text units', () {
    const double footerHeight = BaterikuComponentSizes.footerActionHeight;
    expect(footerHeight, BaterikuComponentSizes.buttonBaselineHeight);
    expect(
      footerHeight,
      inventory.resolve('components.tokens.footerActionHeight', 'Specimen'),
    );
    expect(BaterikuComponentSizes.footerActionGap, BaterikuSpace.space16);
    expect(
      inventory.resolve('components.tokens.footerActionGap', 'Specimen'),
      16,
    );
    expect(BaterikuComponentSizes.footerHorizontalInset, 16);
    expect(BaterikuBookingColors.selectedFill, const Color(0xFFEEF7D9));
    final action = BaterikuTypography.labelAction;
    expect(action.fontFamily, 'Inter');
    expect(action.fontWeight, FontWeight.w600);
    expect(action.lineHeight.unit, BaterikuTextUnit.pixels);
    expect(action.lineHeight.value, 20);
    expect(
      BaterikuTypography.bodyDefault.lineHeight.unit,
      BaterikuTextUnit.percent,
    );
    expect(BaterikuTypography.bodyInput.lineHeight.unit, BaterikuTextUnit.auto);
    expect(BaterikuTypography.bodyInput.lineHeight.value, isNull);
  });

  test('the inventory maps the twenty required button combinations', () {
    final json = copyInventory();
    final pattern = _objectAt(json, 'components.patterns.button');
    final variants = (pattern['variants']! as List<Object?>).cast<_Json>();
    final pairs = variants.map((item) {
      final properties = item['properties']! as _Json;
      return (properties['Variant'], properties['State']);
    });
    expect(
      pairs,
      unorderedEquals([
        for (final variant in ['Primary', 'Secondary', 'Ghost', 'Tertiary'])
          for (final state in [
            'Default',
            'Pressed',
            'Focused',
            'Loading',
            'Disabled',
          ])
            (variant, state),
      ]),
    );
  });

  test('approved button label mapping preserves the original Figma styles', () {
    final json = copyInventory();
    final pattern = _objectAt(json, 'components.patterns.button');
    final approved = _objectAt(pattern, 'approvedFlutterTypography');
    const labelStyle = 'typography.styles.labelAction';
    expect(_objectAt(approved, 'labelStyle')['ref'], labelStyle);
    expect(pattern['tokenReferences'], contains(labelStyle));
    expect(
      _objectAt(approved, 'stateOverrides')['Variant=Ghost, State=Pressed'],
      {'fontWeight': 400},
    );
    expect(BaterikuTypography.labelAction.fontSize, 16);
    expect(BaterikuTypography.labelAction.lineHeight.value, 20);
    expect(BaterikuTypography.extended13SemiBold145pct.fontSize, 13);
    expect(BaterikuTypography.extended13Regular145pct.fontSize, 13);

    for (final variant in _variants(json, 'button')) {
      final labelBindings = (variant['propertyMappings']! as List)
          .cast<_Json>()
          .map((layer) {
            final style =
                (layer['properties']! as _Json)['textStyle'] as _Json?;
            return style?['ref'];
          })
          .where(
            (ref) =>
                ref is String && ref.startsWith('typography.styles.extended13'),
          );
      expect(labelBindings, [
        variant['name'] == 'Variant=Ghost, State=Pressed'
            ? 'typography.styles.extended13Regular145pct'
            : 'typography.styles.extended13SemiBold145pct',
      ]);
    }
  });

  test('dangling alias names are rejected', () {
    final json = copyInventory();
    _objectAt(json, 'semantic.color.textSecondary.values.Default')['ref'] =
        'primitives.color.missing';
    rejects(json, 'unknown alias target primitives.color.missing');
  });

  test('duplicate JSON keys cannot silently replace a value', () {
    final invalid = source.replaceFirst(
      '"schemaVersion": 1,',
      '"schemaVersion": 1, "schemaVersion": 1,',
    );
    expect(
      () => DesignTokenInventory.parse(invalid),
      throwsA(
        isA<FormatException>().having(
          (error) => error.message,
          'message',
          contains('duplicate JSON key "schemaVersion"'),
        ),
      ),
    );
  });

  test('cycles are rejected even when all referenced tokens exist', () {
    final json = copyInventory();
    _pointAlias(
      json,
      'primitives.color.hex687073',
      'Default',
      'semantic.color.textSecondary',
    );
    rejects(json, 'alias cycle');
  });

  test('aliases cannot change token type', () {
    final json = copyInventory();
    _objectAt(json, 'semantic.color.textSecondary.values.Default')['ref'] =
        'primitives.dimension.size6';
    rejects(json, 'alias must preserve token type and unit');
  });

  test('aliases require an existing target mode', () {
    final json = copyInventory();
    _objectAt(json, 'semantic.color.textSecondary.values.Default')['mode'] =
        'Dark';
    rejects(json, 'primitives.color.hex687073 [Dark]: unknown mode');
  });

  test('Figma variable IDs prevent redirecting aliases to unrelated roles', () {
    final json = copyInventory();
    _objectAt(json, 'semantic.color.textSecondary.values.Default')['ref'] =
        'primitives.color.hex181c1d';
    rejects(json, 'alias target differs from the Figma variable ID');
  });

  test('a Figma alias cannot lose its target variable ID', () {
    final json = copyInventory();
    _objectAt(
      json,
      'semantic.color.textSecondary.values.Default',
    ).remove('variableId');
    rejects(json, 'Figma variable aliases require a target variable ID');
  });

  test('an equal literal cannot replace a reviewed Figma alias', () {
    final json = copyInventory();
    _objectAt(json, 'semantic.color.textSecondary.values')['Default'] = {
      'value': inventory.resolve('semantic.color.textSecondary', 'Default'),
    };
    rejectsBaseline(
      json,
      'baseline.aliases: missing reviewed entries: semantic.color.textSecondary',
    );
  });

  test('the baseline catches a missing focused dropdown variant', () {
    final json = copyInventory();
    _variants(json, 'dropdownField').removeWhere(
      (variant) => (variant['properties']! as _Json)['State'] == 'Focused',
    );
    rejectsBaseline(
      json,
      'baseline.variants.dropdownField: missing reviewed entries',
    );
  });

  test('the baseline catches a removed reusable icon', () {
    final json = copyInventory();
    _objectAt(json, 'assets.icons').remove('close');
    rejectsBaseline(
      json,
      'baseline.assets.icons: missing reviewed entries: close',
    );
  });

  test('a linked variable must retain all of its published source modes', () {
    final json = copyInventory();
    _objectAt(json, 'semantic.color.surfaceBase.values').remove('Dark');
    rejects(
      json,
      'variable values must cover the exact Figma collection modes',
    );
  });

  test('typography must retain a supported line-height unit', () {
    final json = copyInventory();
    _objectAt(json, 'typography.styles.labelAction.value.lineHeight')['unit'] =
        'logicalPx';
    rejects(json, 'expected px, percent, or Auto line height');
  });

  test('a component cannot reference a missing token', () {
    final json = copyInventory();
    _objectAt(json, 'components.patterns.stackedFooter')['tokenReferences'] = [
      'components.tokens.missing',
    ];
    rejects(json, 'unknown token components.tokens.missing');
  });

  test('variant references must match the property evidence', () {
    final json = copyInventory();
    final variant = _variants(json, 'feedbackBanner').first;
    (variant['tokenReferences']! as List).remove(
      'semantic.color.statusErrorText',
    );
    rejects(json, 'variant token references differ from the property mappings');
  });

  test('verified consumer instances must refer to the mapped component', () {
    final json = copyInventory();
    final consumers = _objectAt(json, 'components.patterns.button.consumers');
    final evidence = (consumers['verified']! as List).cast<_Json>().first;
    evidence['componentId'] = '14:22738';
    rejects(json, 'consumer evidence refers to a different component');
  });

  test('the Negative banner retains its unbound fill and opacity', () {
    final banner = _variants(
      copyInventory(),
      'feedbackBanner',
    ).firstWhere((variant) => variant['nodeId'] == '197:2618');
    final layers = (banner['propertyMappings']! as List).cast<_Json>();
    final root = layers.firstWhere((layer) => layer['nodeId'] == '197:2618');
    final fill = (root['properties']! as _Json)['fills.0']! as _Json;
    expect(fill['ref'], isNull);
    expect(fill['rgb'], hasLength(3));
    expect(fill['opacity'], closeTo(0.95, 0.000001));
  });

  test('valid cross-library aliases generate the needed import', () {
    final json = copyInventory();
    _pointAlias(
      json,
      'semantic.spacing.space4',
      'Default',
      'typography.sizes.size12',
    );
    final files = DesignTokenInventory.parse(jsonEncode(json))
        .renderLibraries();
    expect(
      files['bateriku_dimensions.dart'],
      contains("import 'bateriku_typography.dart';"),
    );
    expect(
      files['bateriku_dimensions.dart'],
      contains('space4 = BaterikuTypeSizes.size12;'),
    );
  });

  test('aliases cannot create a cycle between generated Dart libraries', () {
    final json = copyInventory();
    _pointAlias(
      json,
      'semantic.spacing.space4',
      'Default',
      'typography.sizes.size12',
    );
    _pointAlias(
      json,
      'typography.sizes.size14',
      'Default',
      'semantic.spacing.space6',
    );
    final candidate = DesignTokenInventory.parse(jsonEncode(json));
    expect(
      candidate.renderLibraries,
      _validationError('generated Dart libraries would form an import cycle'),
    );
  });

  test('rendering is independent of inventory object order', () {
    Object? reverseKeys(Object? value) => switch (value) {
      _Json object => {
        for (final entry in object.entries.toList().reversed)
          entry.key: reverseKeys(entry.value),
      },
      List<Object?> list => list.map(reverseKeys).toList(),
      _ => value,
    };
    final reordered = DesignTokenInventory.parse(
      jsonEncode(reverseKeys(copyInventory())),
    );
    reordered.validateBaseline(baseline);
    expect(reordered.renderLibraries(), inventory.renderLibraries());
  });
}
