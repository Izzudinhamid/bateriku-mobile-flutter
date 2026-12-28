import 'dart:convert';
import 'dart:io';

const _inventoryPath = 'docs/design_system/design_tokens.json';
const _baselinePath = 'docs/design_system/design_token_baseline.json';
const _libraryPath = 'lib/design_system/tokens';
const _groups = [
  'primitives.color',
  'primitives.dimension',
  'semantic.color',
  'semantic.spacing',
  'semantic.radius',
  'semantic.stroke',
  'semantic.elevation',
  'typography.sizes',
  'typography.styles',
  'components.tokens',
];

typedef _Json = Map<String, Object?>;
typedef _Key = ({String path, String mode});

final _hexColor = RegExp(r'^#[0-9A-F]{6}([0-9A-F]{2})?$');
final _identifier = RegExp(r'^[a-z][a-zA-Z0-9]*$');
final _jsonStructure = RegExp(r'"(?:[^"\\]|\\.)*"|[{}\[\]:]');

Never _invalid(String location, String reason) =>
    throw FormatException('$location: $reason');

_Json _object(Object? value, String at) =>
    value is _Json ? value : _invalid(at, 'expected an object');

List<Object?> _list(Object? value, String at) =>
    value is List<Object?> ? value : _invalid(at, 'expected a list');

String _string(Object? value, String at) => value is String && value.isNotEmpty
    ? value
    : _invalid(at, 'expected a nonempty string');

num _number(Object? value, String at) => value is num && value.isFinite
    ? value
    : _invalid(at, 'expected a finite number');

void _fraction(Object? value, String at) {
  final channel = _number(value, at);
  if (channel < 0 || channel > 1) _invalid(at, 'expected a value within 0–1');
}

void _compareReviewed(Object? expected, Object? actual, String at) {
  if (expected is _Json && actual is _Json) {
    final reviewed = expected.keys.toSet();
    final current = actual.keys.toSet();
    final missing = reviewed.difference(current).toList()..sort();
    final added = current.difference(reviewed).toList()..sort();
    if (missing.isNotEmpty) {
      _invalid(at, 'missing reviewed entries: ${missing.join(', ')}');
    }
    if (added.isNotEmpty) {
      _invalid(at, 'unreviewed entries: ${added.join(', ')}');
    }
    for (final key in reviewed.toList()..sort()) {
      _compareReviewed(expected[key], actual[key], '$at.$key');
    }
  } else if (expected != actual) {
    _invalid(at, 'differs from the reviewed Figma mapping');
  }
}

void _color(Object? value, String at) {
  if (value is! String || !_hexColor.hasMatch(value)) {
    _invalid(at, 'expected #RRGGBB or #RRGGBBAA');
  }
}

void _rejectDuplicateKeys(String json) {
  // jsonDecode validates the syntax first. Check keys in the original text
  // because decoding an object silently keeps the last value for a repeated key.
  final scopes = <Set<String>?>[];
  String? previous;
  for (final match in _jsonStructure.allMatches(json)) {
    final token = match.group(0)!;
    switch (token) {
      case '{':
        scopes.add(<String>{});
      case '[':
        scopes.add(null);
      case '}' || ']':
        scopes.removeLast();
      case ':':
        final key = jsonDecode(previous!) as String;
        if (!scopes.last!.add(key)) {
          final line =
              '\n'.allMatches(json.substring(0, match.start)).length + 1;
          _invalid('line $line', 'duplicate JSON key "$key"');
        }
    }
    previous = token;
  }
}

class DesignTokenInventory {
  DesignTokenInventory._(this._root);

  factory DesignTokenInventory.parse(String json) {
    final inventory = DesignTokenInventory._(_object(jsonDecode(json), 'root'));
    _rejectDuplicateKeys(json);
    inventory._validate();
    return inventory;
  }

  final _Json _root;
  final _tokens = <String, _Token>{};
  final _values = <_Key, Object?>{};
  final _modes = <String, Map<String, String>>{};

  int get tokenCount => _tokens.length;

  Object? resolve(String path, String mode) {
    final key = (path: path, mode: mode);
    return _resolve(key, {});
  }

  /// Checks the reviewed mappings independently of the generated Dart files.
  void validateBaseline(String json) {
    final baseline = _object(jsonDecode(json), 'baseline');
    _rejectDuplicateKeys(json);
    if (baseline['schemaVersion'] != 1 ||
        baseline['fileKey'] != _group('source')['fileKey']) {
      _invalid(
        'baseline',
        'does not match the inventory schema and Figma file',
      );
    }
    final aliases = <String, Object?>{};
    for (final token in _tokens.values) {
      final bindings = <String, Object?>{};
      for (final entry in token.values.entries) {
        final value = entry.value;
        if (value.figmaTargetId case final id?) {
          final reference = value.reference!;
          bindings[entry.key] = {
            'ref': reference.path,
            'mode': reference.mode,
            'variableId': id,
          };
        }
      }
      if (bindings.isNotEmpty) aliases[token.path] = bindings;
    }
    final variants = {
      for (final entry in _group('components.patterns').entries)
        entry.key: {
          for (final variant
              in (_object(entry.value, entry.key)['variants']! as List)
                  .cast<_Json>())
            variant['nodeId']! as String: {
              'name': variant['name'],
              'properties': variant['properties'] ?? <String, Object?>{},
            },
        },
    };
    final assets = {
      for (final kind in ['fonts', 'icons', 'illustrations'])
        kind: {
          for (final entry in _group('assets.$kind').entries)
            entry.key: _assetIdentity(entry.value, 'assets.$kind.${entry.key}'),
        },
    };
    _compareReviewed(baseline['aliases'], aliases, 'baseline.aliases');
    _compareReviewed(baseline['variants'], variants, 'baseline.variants');
    _compareReviewed(baseline['assets'], assets, 'baseline.assets');
  }

  _Json _assetIdentity(Object? value, String at) {
    final source = _object(_object(value, at)['source'], '$at.source');
    return {
      'nodeId': source['nodeId'],
      'componentKey': ?source['componentKey'],
    };
  }

  _Json _group(String path) {
    var current = _root;
    for (final key in path.split('.')) {
      current = _object(current[key], path);
    }
    return current;
  }

  void _validate() {
    if (_root['schemaVersion'] != 1) {
      _invalid('schemaVersion', 'only version 1 is supported');
    }
    final source = _group('source');
    for (final field in ['fileKey', 'designSystemNodeId', 'handoffNodeId']) {
      _string(source[field], 'source.$field');
    }

    for (final entry in _group('collections').entries) {
      final at = 'collections.${entry.key}';
      final collection = _object(entry.value, at);
      _string(collection['name'], '$at.name');
      final ids = <String>{};
      final modes = <String, String>{};
      for (final item in _list(collection['modes'], '$at.modes')) {
        final mode = _object(item, '$at.modes');
        final name = _string(mode['name'], '$at.modes.name');
        final id = _string(mode['modeId'], '$at.modes.modeId');
        if (modes.containsKey(name) || !ids.add(id)) {
          _invalid(at, 'duplicate mode name or ID');
        }
        modes[name] = id;
      }
      if (!ids.contains(collection['defaultModeId'])) {
        _invalid(at, 'default mode is missing');
      }
      _modes[entry.key] = modes;
    }

    final variableIds = <String>{};
    final styleIds = <String>{};
    final dartNames = <String>{};
    for (final group in _groups) {
      for (final entry in _group(group).entries) {
        final path = '$group.${entry.key}';
        if (!_identifier.hasMatch(entry.key)) {
          _invalid(path, 'expected a lower camel case token name');
        }
        final data = _object(entry.value, path);
        final token = _Token.parse(path, data, _modes);
        _tokens[path] = token;
        for (final (field, ids) in [
          ('variableId', variableIds),
          ('styleId', styleIds),
        ]) {
          final id = token.source[field];
          if (id is String && !ids.add(id)) {
            _invalid(path, 'duplicate Figma $field $id');
          }
        }
        for (final name in token.dartNames.values) {
          if (!dartNames.add(name)) _invalid(path, 'duplicate Dart name $name');
        }
      }
    }

    for (final token in _tokens.values) {
      for (final mode in token.values.keys) {
        _validateValue(token.type, resolve(token.path, mode), token.path);
      }
    }
    _validateComponents();
    _validateAssets();
  }

  Object? _resolve(_Key key, Set<_Key> visiting) {
    if (_values.containsKey(key)) return _values[key];
    final at = '${key.path} [${key.mode}]';
    final token = _tokens[key.path];
    if (token == null) _invalid(at, 'unknown token');
    final value = token.values[key.mode];
    if (value == null) _invalid(at, 'unknown mode');
    if (!visiting.add(key)) _invalid(at, 'alias cycle');

    final targetKey = value.reference;
    final Object? resolved;
    if (targetKey == null) {
      resolved = value.literal;
    } else {
      final target = _tokens[targetKey.path];
      if (target == null) {
        _invalid(at, 'unknown alias target ${targetKey.path}');
      }
      if (target.type != token.type || target.unit != token.unit) {
        _invalid(at, 'alias must preserve token type and unit');
      }
      if (token.source.containsKey('variableId') &&
          value.figmaTargetId == null) {
        _invalid(at, 'Figma variable aliases require a target variable ID');
      }
      if (value.figmaTargetId != null &&
          value.figmaTargetId != target.source['variableId']) {
        _invalid(at, 'alias target differs from the Figma variable ID');
      }
      resolved = _resolve(targetKey, visiting);
    }
    visiting.remove(key);
    _values[key] = resolved;
    return resolved;
  }

  void _validateComponents() {
    final patterns = _group('components.patterns');
    final sourceNodes = <String>{};
    for (final entry in patterns.entries) {
      final at = 'components.patterns.${entry.key}';
      final pattern = _object(entry.value, at);
      _string(pattern['flutterWidget'], '$at.flutterWidget');
      _string(pattern['backlogId'], '$at.backlogId');
      final sources = _list(pattern['sources'], '$at.sources');
      if (sources.isEmpty) _invalid(at, 'missing Figma component source');
      final componentIds = <String>{};
      for (final source in sources) {
        final node = _object(source, '$at.sources');
        final id = _string(node['nodeId'], '$at.sources.nodeId');
        if (!componentIds.add(id)) {
          _invalid(at, 'duplicate component source $id');
        }
        _string(node['name'], '$at.sources.name');
      }
      _validateReferences(pattern, at);
      final variants = _list(pattern['variants'], '$at.variants');
      if (variants.isEmpty) _invalid(at, 'missing Figma variants');
      for (final item in variants) {
        final variant = _object(item, '$at.variants');
        final id = _string(variant['nodeId'], '$at.variants.nodeId');
        if (!sourceNodes.add(id)) _invalid(at, 'duplicate variant $id');
        componentIds.add(id);
        _string(variant['name'], '$at.variants.name');
        final variantAt = '$at [$id]';
        final declared = _validateReferences(variant, variantAt);
        for (final override in _object(
          variant['modeOverrides'] ?? <String, Object?>{},
          variantAt,
        ).entries) {
          if (!(_modes[override.key]?.containsValue(override.value) ?? false)) {
            _invalid(
              variantAt,
              'unknown Figma mode override ${override.value}',
            );
          }
        }
        final mapped = _validatePropertyMappings(variant, variantAt);
        if (!declared.containsAll(mapped) || !mapped.containsAll(declared)) {
          _invalid(
            variantAt,
            'variant token references differ from the property mappings',
          );
        }
      }
      _validateConsumers(pattern, componentIds, at);
    }
  }

  Set<String> _validateReferences(_Json data, String at) {
    final refs = <String>{};
    if (data['tokenReferences'] case final references?) {
      for (final item in _list(references, '$at.tokenReferences')) {
        final ref = _string(item, '$at.tokenReferences');
        if (!_tokens.containsKey(ref)) _invalid(at, 'unknown token $ref');
        if (!refs.add(ref)) _invalid(at, 'duplicate token reference $ref');
      }
    }
    return refs;
  }

  Set<String> _validatePropertyMappings(_Json variant, String at) {
    final layers = _list(variant['propertyMappings'], '$at.propertyMappings');
    if (layers.isEmpty) _invalid(at, 'missing Figma property mappings');
    final ids = <String>{};
    final refs = <String>{};
    for (final item in layers) {
      final layer = _object(item, '$at.propertyMappings');
      final id = _string(layer['nodeId'], '$at.propertyMappings.nodeId');
      if (!ids.add(id)) _invalid(at, 'duplicate property layer $id');
      final properties = _object(layer['properties'], '$at [$id].properties');
      if (properties.isEmpty) _invalid(at, 'empty property layer $id');
      for (final entry in properties.entries) {
        final location = '$at [$id].${entry.key}';
        final property = _object(entry.value, location);
        final isPaint =
            entry.key.startsWith('fills.') ||
            entry.key.startsWith('strokes.') ||
            entry.key.startsWith('backgrounds.');
        final encodings = ['ref', 'rgb', 'value', 'styleId', 'paintType'];
        final keys = encodings.where(property.containsKey).toList();
        if (keys.length != 1) _invalid(location, 'expected one property value');
        switch (keys.single) {
          case 'ref':
            final ref = _string(property['ref'], location);
            final token = _tokens[ref];
            if (token == null) _invalid(location, 'unknown token $ref');
            if ((isPaint && token.type != 'color') ||
                (entry.key == 'textStyle' && token.type != 'typography')) {
              _invalid(
                location,
                'token type does not match the Figma property',
              );
            }
            refs.add(ref);
          case 'rgb':
            final channels = _list(property['rgb'], '$location.rgb');
            if (!isPaint || channels.length != 3) {
              _invalid(location, 'expected three Figma paint channels');
            }
            for (final channel in channels) {
              _fraction(channel, '$location.rgb');
            }
          case 'value':
            if (entry.key == 'opacity') {
              _fraction(property['value'], location);
            } else {
              _number(property['value'], location);
            }
          case 'styleId':
            _string(property['styleId'], '$location.styleId');
          case 'paintType':
            if (!isPaint) _invalid(location, 'expected a paint property');
            _string(property['paintType'], '$location.paintType');
        }
        if (property.containsKey('opacity')) {
          if (!isPaint) _invalid(location, 'opacity metadata requires a paint');
          _fraction(property['opacity'], '$location.opacity');
        }
        if (property.containsKey('visible') &&
            (!isPaint || property['visible'] is! bool)) {
          _invalid(location, 'visibility metadata requires a paint boolean');
        }
      }
    }
    return refs;
  }

  void _validateConsumers(_Json pattern, Set<String> componentIds, String at) {
    final consumers = _object(pattern['consumers'], '$at.consumers');
    final verified = _list(consumers['verified'], '$at.consumers.verified');
    final contexts = _list(
      consumers['reviewContexts'],
      '$at.consumers.reviewContexts',
    );
    if (verified.isEmpty && contexts.isEmpty) {
      _invalid(at, 'missing consumer evidence or review context');
    }
    final modules = <String>{};
    for (final item in verified) {
      final evidence = _object(item, '$at.consumers.verified');
      final module = _string(evidence['module'], '$at.consumers.module');
      if (!modules.add(module)) _invalid(at, 'duplicate consumer $module');
      switch (evidence['type']) {
        case 'figmaInstance':
          _string(evidence['nodeId'], '$at.consumers.nodeId');
          _string(evidence['instanceId'], '$at.consumers.instanceId');
          if (!componentIds.contains(evidence['componentId'])) {
            _invalid(at, 'consumer evidence refers to a different component');
          }
        case 'backlog':
          _string(evidence['document'], '$at.consumers.document');
          _string(evidence['reference'], '$at.consumers.reference');
        default:
          _invalid(at, 'unknown consumer evidence type');
      }
    }
    for (final item in contexts) {
      final module = _string(item, '$at.consumers.reviewContexts');
      if (!modules.add(module)) _invalid(at, 'duplicate consumer $module');
    }
  }

  void _validateAssets() {
    for (final kind in ['fonts', 'icons', 'illustrations']) {
      for (final entry in _group('assets.$kind').entries) {
        final at = 'assets.$kind.${entry.key}';
        final asset = _object(entry.value, at);
        final source = _object(asset['source'], '$at.source');
        _string(source['nodeId'], '$at.source.nodeId');
        _string(source['name'], '$at.source.name');
        if (kind == 'fonts') {
          _string(asset['family'], '$at.family');
          if (_list(asset['faces'], '$at.faces').isEmpty) {
            _invalid(at, 'missing Figma font faces');
          }
        } else {
          _string(source['componentKey'], '$at.source.componentKey');
          for (final field in ['specimenWidth', 'specimenHeight']) {
            if (_number(asset[field], '$at.$field') <= 0) {
              _invalid(at, 'asset specimen must have positive dimensions');
            }
          }
        }
      }
    }
  }

  Map<String, String> renderLibraries() {
    final declarations = <String, List<_Field>>{};
    final classLibraries = {
      for (final library in _libraries.entries)
        for (final className in library.value.classes) className: library.key,
    };
    final dependencies = {for (final file in _libraries.keys) file: <String>{}};
    for (final token in _tokens.values) {
      for (final entry in token.dartNames.entries) {
        final [className, fieldName] = entry.value.split('.');
        final reference = token.values[entry.key]!.reference;
        final alias = reference == null
            ? null
            : _tokens[reference.path]!.dartNames[reference.mode];
        if (alias != null) {
          final file = classLibraries[className]!;
          final target = classLibraries[alias.split('.').first]!;
          if (target != file) dependencies[file]!.add(target);
        }
        declarations.putIfAbsent(className, () => []).add((
          name: fieldName,
          code: alias ?? _dartLiteral(token, entry.key),
          type: token.type == 'dimension' ? 'double ' : '',
        ));
      }
    }
    _validateLibraryDependencies(dependencies);

    return {
      for (final entry in _libraries.entries)
        entry.key: _librarySource(
          entry.value,
          declarations,
          dependencies[entry.key]!,
        ),
    };
  }

  String _dartLiteral(_Token token, String mode) {
    final value = resolve(token.path, mode);
    return switch (token.type) {
      'color' => 'Color(0x${_argb(value as String)})',
      'dimension' => value.toString(),
      'typography' => _renderTextStyle(value as _Json),
      _ => _invalid(token.path, 'cannot generate ${token.type}'),
    };
  }
}

class _Token {
  _Token(
    this.path,
    this.type,
    this.unit,
    this.source,
    this.values,
    this.dartNames,
  );

  factory _Token.parse(
    String path,
    _Json data,
    Map<String, Map<String, String>> collections,
  ) {
    final type = _string(data['type'], '$path.type');
    if (!['color', 'dimension', 'typography'].contains(type)) {
      _invalid(path, 'unsupported type $type');
    }
    final unit = data['unit'];
    if ((type == 'dimension' && unit != 'logicalPx') ||
        (type != 'dimension' && unit != null)) {
      _invalid(path, 'dimension tokens use logicalPx');
    }

    final source = _object(data['source'], '$path.source');
    final values = <String, _TokenValue>{};
    if (data['values'] case final _Json entries) {
      _string(source['variableId'], '$path.source.variableId');
      _string(source['name'], '$path.source.name');
      _string(source['variableKey'], '$path.source.variableKey');
      final modes = collections[source['collectionId']];
      if (modes == null ||
          !entries.keys.toSet().containsAll(modes.keys) ||
          entries.length != modes.length) {
        _invalid(
          path,
          'variable values must cover the exact Figma collection modes',
        );
      }
      for (final entry in entries.entries) {
        values[entry.key] = _TokenValue.parse(
          _object(entry.value, path),
          '$path [${entry.key}]',
        );
      }
    } else {
      if (type == 'typography' && !source.containsKey('nodeId')) {
        for (final field in ['name', 'styleId', 'styleKey']) {
          _string(source[field], '$path.source.$field');
        }
      } else {
        _string(source['nodeId'], '$path.source.nodeId');
        _string(source['property'], '$path.source.property');
      }
      final value = data['value'];
      values['Specimen'] = value is _Json && value.containsKey('ref')
          ? _TokenValue.parse(value, path)
          : _TokenValue(literal: value);
    }

    final dartNames = <String, String>{};
    final names = data['dart'];
    if (names != null) {
      final entries = names is String
          ? {'Specimen': names}
          : _object(names, '$path.dart');
      for (final entry in entries.entries) {
        final name = _string(entry.value, '$path.dart');
        final segments = name.split('.');
        if (!values.containsKey(entry.key) ||
            segments.length != 2 ||
            !_libraries.values.any(
              (library) => library.classes.contains(segments.first),
            ) ||
            !_identifier.hasMatch(segments.last)) {
          _invalid(path, 'invalid Dart mapping $name [${entry.key}]');
        }
        dartNames[entry.key] = name;
      }
    }
    return _Token(path, type, unit as String?, source, values, dartNames);
  }

  final String path;
  final String type;
  final String? unit;
  final _Json source;
  final Map<String, _TokenValue> values;
  final Map<String, String> dartNames;
}

class _TokenValue {
  _TokenValue({this.literal, this.reference, this.figmaTargetId});

  factory _TokenValue.parse(_Json data, String at) {
    if (data.containsKey('ref') == data.containsKey('value')) {
      _invalid(at, 'expected exactly one value or reference');
    }
    if (data.containsKey('ref')) {
      return _TokenValue(
        reference: (
          path: _string(data['ref'], '$at.ref'),
          mode: _string(data['mode'], '$at.mode'),
        ),
        figmaTargetId: data['variableId'] == null
            ? null
            : _string(data['variableId'], '$at.variableId'),
      );
    }
    return _TokenValue(literal: data['value']);
  }

  final Object? literal;
  final _Key? reference;
  final String? figmaTargetId;
}

void _validateValue(String type, Object? value, String at) {
  switch (type) {
    case 'color':
      _color(value, at);
    case 'dimension':
      if (_number(value, at) < 0) _invalid(at, 'dimension cannot be negative');
    case 'typography':
      final spec = _object(value, at);
      final weight = _number(spec['weight'], '$at.weight');
      if (weight < 100 || weight > 900 || weight % 100 != 0) {
        _invalid(at, 'weight has no Flutter FontWeight');
      }
      _string(spec['family'], '$at.family');
      _string(spec['face'], '$at.face');
      if (_number(spec['fontSize'], '$at.fontSize') <= 0 ||
          spec['italic'] is! bool ||
          !_decorations.containsKey(spec['decoration'])) {
        _invalid(at, 'invalid typography attributes');
      }
      _validateMetric(spec['lineHeight'], '$at.lineHeight', allowAuto: true);
      _validateMetric(
        spec['letterSpacing'],
        '$at.letterSpacing',
        allowAuto: false,
      );
  }
}

void _validateMetric(Object? value, String at, {required bool allowAuto}) {
  final metric = _object(value, at);
  switch (metric['unit']) {
    case 'auto':
      if (!allowAuto || metric.containsKey('value')) {
        _invalid(at, 'Auto does not take a number');
      }
    case 'px' || 'percent':
      final magnitude = _number(metric['value'], '$at.value');
      if (allowAuto && magnitude <= 0) {
        _invalid(at, 'line height must be positive');
      }
    default:
      _invalid(at, 'expected px, percent, or Auto line height');
  }
}

const _decorations = {
  'NONE': 'none',
  'UNDERLINE': 'underline',
  'STRIKETHROUGH': 'lineThrough',
};

typedef _Library = ({List<String> imports, List<String> classes});
typedef _Field = ({String name, String code, String type});

const _libraries = <String, _Library>{
  'bateriku_colors.dart': (
    imports: ['dart:ui'],
    classes: [
      'BaterikuPrimitiveColors',
      'BaterikuSemanticColors',
      'BaterikuLightColors',
    ],
  ),
  'bateriku_dimensions.dart': (
    imports: [],
    classes: [
      'BaterikuPrimitiveDimensions',
      'BaterikuSpace',
      'BaterikuRadius',
      'BaterikuStroke',
    ],
  ),
  'bateriku_component_tokens.dart': (
    imports: ['dart:ui'],
    classes: [
      'BaterikuComponentSizes',
      'BaterikuLightButtonColors',
      'BaterikuBookingColors',
      'BaterikuFeedbackColors',
      'BaterikuFormColors',
      'BaterikuNavigationColors',
      'BaterikuOnboardingColors',
    ],
  ),
  'bateriku_typography.dart': (
    imports: ['dart:ui', 'bateriku_text_style_token.dart'],
    classes: ['BaterikuTypeSizes', 'BaterikuTypography'],
  ),
};

void _validateLibraryDependencies(Map<String, Set<String>> dependencies) {
  final visiting = <String>{};
  final checked = <String>{};

  void visit(String file) {
    if (checked.contains(file)) return;
    if (!visiting.add(file)) {
      _invalid(file, 'generated Dart libraries would form an import cycle');
    }
    for (final target in dependencies[file]!.toList()..sort()) {
      visit(target);
    }
    visiting.remove(file);
    checked.add(file);
  }

  for (final file in dependencies.keys) {
    visit(file);
  }
}

String _librarySource(
  _Library library,
  Map<String, List<_Field>> declarations,
  Set<String> dependencies,
) {
  final out = StringBuffer(
    '// Generated by tool/design_tokens.dart from $_inventoryPath.\n',
  );
  final imports = {...library.imports, ...dependencies}.toList()..sort();
  for (final import in imports) {
    out.writeln("import '$import';");
  }
  for (final className in library.classes) {
    out.writeln('\nabstract final class $className {');
    final fields = declarations[className] ?? <_Field>[];
    fields.sort((a, b) => a.name.compareTo(b.name));
    for (final field in fields) {
      out.writeln('static const ${field.type}${field.name} = ${field.code};');
    }
    out.writeln('}');
  }
  return out.toString();
}

String _argb(String hex) => hex.length == 7
    ? 'FF${hex.substring(1)}'
    : '${hex.substring(7)}${hex.substring(1, 7)}';

String _renderTextStyle(_Json value) {
  String metric(String key) {
    final spec = value[key]! as _Json;
    return switch (spec['unit']) {
      'auto' => 'BaterikuTextMetric.auto()',
      'px' => 'BaterikuTextMetric.pixels(${spec['value']})',
      _ => 'BaterikuTextMetric.percent(${spec['value']})',
    };
  }

  final weight = (value['weight']! as num).toInt();
  final style = value['italic'] == true ? 'italic' : 'normal';
  return '''
BaterikuTextStyleToken(
  fontFamily: ${jsonEncode(value['family'])},
  fontSize: ${value['fontSize']},
  fontWeight: FontWeight.w$weight,
  fontStyle: FontStyle.$style,
  lineHeight: ${metric('lineHeight')},
  letterSpacing: ${metric('letterSpacing')},
  decoration: TextDecoration.${_decorations[value['decoration']]},
)''';
}

Future<String> _format(String source) async {
  final formatter = await Process.start(Platform.resolvedExecutable, [
    'format',
    '--output=show',
    '--summary=none',
  ]);
  final result = formatter.stdout.transform(utf8.decoder).join();
  final errors = formatter.stderr.transform(utf8.decoder).join();
  formatter.stdin.write(source);
  await formatter.stdin.close();
  if (await formatter.exitCode != 0) {
    _invalid('Dart formatter', await errors);
  }
  return result;
}

Future<void> main(List<String> arguments) async {
  if (arguments.length != 1 ||
      !['--check', '--write'].contains(arguments.single)) {
    stderr.writeln('Usage: dart tool/design_tokens.dart --check | --write');
    exitCode = 64;
    return;
  }

  try {
    final inventory = DesignTokenInventory.parse(
      File(_inventoryPath).readAsStringSync(),
    );
    inventory.validateBaseline(File(_baselinePath).readAsStringSync());
    final rendered = inventory.renderLibraries();
    final formatted = <String, String>{};
    for (final library in rendered.entries) {
      formatted[library.key] = await _format(library.value);
    }
    final stale = <String>[];
    for (final library in formatted.entries) {
      final file = File('$_libraryPath/${library.key}');
      if (file.existsSync() && file.readAsStringSync() == library.value) {
        continue;
      }
      if (arguments.single == '--write') {
        file.writeAsStringSync(library.value);
      } else {
        stale.add(file.path);
      }
    }
    if (stale.isNotEmpty) {
      _invalid(
        stale.join(', '),
        'out of date. Run dart tool/design_tokens.dart --write',
      );
    }
    stdout.writeln(
      'Validated ${inventory.tokenCount} token entries and ${formatted.length} Dart libraries.',
    );
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    exitCode = 1;
  } on FileSystemException catch (error) {
    stderr.writeln(error);
    exitCode = 1;
  }
}
