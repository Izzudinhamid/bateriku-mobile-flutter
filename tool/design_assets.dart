import 'dart:convert';
import 'dart:io';

const _inventoryPath = 'docs/design_system/asset_inventory.json';
const _tokenPath = 'docs/design_system/design_tokens.json';
const _dartPath = 'lib/design_system/assets/bateriku_assets.dart';
const _sharedBatch = 'shared_vectors_01';
const _folders = {
  'font': 'fonts',
  'icon': 'icons',
  'illustration': 'illustrations',
  'logo': 'logos',
  'galleryImage': 'widget_gallery',
};

typedef _Json = Map<String, Object?>;
typedef AssetInventorySummary = ({
  int sharedVectors,
  int logoCandidates,
  int fontFaces,
  int registered,
});

Never _invalid(String at, String reason) =>
    throw FormatException('$at: $reason');

_Json _object(Object? value, String at) =>
    value is _Json ? value : _invalid(at, 'expected an object');

List<Object?> _list(Object? value, String at) =>
    value is List<Object?> ? value : _invalid(at, 'expected a list');

String _string(Object? value, String at) => value is String && value.isNotEmpty
    ? value
    : _invalid(at, 'expected a nonempty string');

/// Validates Figma mappings and checks that recorded deliveries exist locally.
AssetInventorySummary validateAssetInventory({
  required String inventoryJson,
  required String tokenInventoryJson,
  required int? Function(String path) assetByteLength,
}) {
  final inventory = _object(jsonDecode(inventoryJson), 'asset inventory');
  if (inventory['schemaVersion'] != 1) {
    _invalid('schemaVersion', 'expected version 1');
  }
  final tokens = _object(
    jsonDecode(tokenInventoryJson),
    'UI-01 token inventory',
  );
  final tokenSource = _object(tokens['source'], 'UI-01 source');
  final fileKey = _string(tokenSource['fileKey'], 'UI-01 source.fileKey');
  final catalogue = _object(inventory['catalogue'], 'catalogue');
  final tokenAssets = _object(tokens['assets'], 'UI-01 assets');
  final expectedVectors = <String, _Json>{
    for (final category in ['icons', 'illustrations'])
      for (final entry in _object(tokenAssets[category], category).entries)
        '$category.${entry.key}': _object(entry.value, entry.key),
  };
  if (catalogue['verifiedFirstBatchCount'] != expectedVectors.length) {
    _invalid('catalogue', 'first-batch count differs from UI-01');
  }

  final tokenTypography = _object(tokens['typography'], 'UI-01 typography');
  final expectedFaces = <(Object?, Object?), _Json>{};
  for (final entry in _object(
    tokenTypography['styles'],
    'UI-01 styles',
  ).values) {
    final token = _object(entry, 'UI-01 style');
    final value = _object(token['value'], 'UI-01 style value');
    expectedFaces[(value['weight'], value['italic'])] = value;
  }

  final ids = <String>{};
  final paths = <String>{};
  final graphicsReferences = <String>{};
  final vectors = <String>{};
  final faces = <(Object?, Object?)>{};
  var logoCandidates = 0;
  var registered = 0;

  for (final value in _list(inventory['assets'], 'assets')) {
    final asset = _object(value, 'asset');
    final id = _string(asset['id'], 'asset.id');
    if (!ids.add(id)) _invalid(id, 'duplicate asset ID');
    _string(asset['name'], '$id.name');
    final category = _string(asset['category'], '$id.category');
    final folder = _folders[category];
    if (folder == null) _invalid(id, 'unknown asset category $category');
    final batch = _string(asset['batch'], '$id.batch');
    final source = _object(asset['source'], '$id.source');
    _validateSource(source, fileKey, id);

    final delivery = _object(asset['delivery'], '$id.delivery');
    final path = _string(delivery['path'], '$id.delivery.path');
    final format = _string(delivery['format'], '$id.delivery.format');
    final isFont = category == 'font';
    final formats = switch (category) {
      'font' => {'ttf', 'otf'},
      'galleryImage' => {'png', 'webp'},
      _ => {'svg', 'png', 'webp'},
    };
    if (!formats.contains(format) ||
        !path.startsWith('assets/$folder/') ||
        !path.endsWith('.$format') ||
        path.split('/').any((part) => !_safePathPart.hasMatch(part))) {
      _invalid(id, 'asset path must match its category and file format');
    }
    if (!paths.add(path)) _invalid(id, 'duplicate asset path $path');
    final reference = _string(
      delivery['flutterReference'],
      '$id.delivery.flutterReference',
    );
    if (!isFont) {
      if (!_assetReference.hasMatch(reference) ||
          _reservedNames.contains(reference.split('.').last)) {
        _invalid(id, 'expected a BaterikuAssets lower camel case reference');
      }
      if (!graphicsReferences.add(reference)) {
        _invalid(id, 'duplicate Flutter reference $reference');
      }
    }
    if (_validateStatus(
      asset['status'],
      path,
      delivery,
      source,
      isFont,
      assetByteLength,
      id,
    )) {
      registered++;
    }

    _list(asset['consumingWidgets'], '$id.consumingWidgets');
    if (batch == _sharedBatch) {
      final expected = expectedVectors[id];
      if (expected == null ||
          !id.startsWith('$folder.') ||
          (category != 'icon' && category != 'illustration')) {
        _invalid(id, 'asset is outside the verified shared vector batch');
      }
      final expectedSource = _object(expected['source'], '$id UI-01 source');
      if (source['nodeId'] != expectedSource['nodeId'] ||
          source['componentKey'] != expectedSource['componentKey'] ||
          source['width'] != expected['specimenWidth'] ||
          source['height'] != expected['specimenHeight'] ||
          asset['name'] != expectedSource['name']) {
        _invalid(id, 'Figma master or dimensions differ from UI-01');
      }
      vectors.add(id);
    } else if (isFont) {
      final face = _object(asset['face'], '$id.face');
      final style = face['style'];
      if (style != 'normal' && style != 'italic') {
        _invalid(id, 'font style must be normal or italic');
      }
      final key = (face['weight'], style == 'italic');
      final expected = expectedFaces[key];
      if (expected == null ||
          face['family'] != expected['family'] ||
          face['name'] != expected['face'] ||
          reference != expected['family']) {
        _invalid(id, 'face does not match the UI-01 Inter typography');
      }
      final axes = _object(face['figmaAxes'], '$id.face.figmaAxes');
      final expectedAxes = _object(expected['variationSettings'], 'UI-01 axes');
      if (axes.length != expectedAxes.length ||
          expectedAxes.entries.any((entry) => axes[entry.key] != entry.value)) {
        _invalid(id, 'font variation settings differ from UI-01');
      }
      if (!faces.add(key)) _invalid(id, 'duplicate Inter face');
    } else if (category == 'logo') {
      for (final field in ['masterNodeId', 'componentKey', 'componentSetKey']) {
        _string(source[field], '$id.source.$field');
      }
      if (_object(source['variant'], '$id.source.variant').isEmpty) {
        _invalid(id, 'missing Figma logo variant');
      }
      logoCandidates++;
    }
  }

  final missingVectors = expectedVectors.keys.toSet().difference(vectors);
  if (missingVectors.isNotEmpty) {
    _invalid(
      _sharedBatch,
      'missing verified components: ${missingVectors.join(', ')}',
    );
  }
  if (faces.length != expectedFaces.length) {
    _invalid('Inter', 'delivery plan is missing a Figma face');
  }
  return (
    sharedVectors: vectors.length,
    logoCandidates: logoCandidates,
    fontFaces: faces.length,
    registered: registered,
  );
}

final _safePathPart = RegExp(r'^[A-Za-z0-9][A-Za-z0-9_.-]*$');
final _assetReference = RegExp(r'^BaterikuAssets\.[a-z][a-zA-Z0-9]*$');
const _reservedNames = {'hashCode', 'runtimeType', 'noSuchMethod', 'toString'};

void _validateSource(_Json source, String fileKey, String id) {
  final nodeId = _string(source['nodeId'], '$id.source.nodeId');
  final url = Uri.tryParse(_string(source['url'], '$id.source.url'));
  if (source['fileKey'] != fileKey ||
      url == null ||
      url.scheme != 'https' ||
      url.host != 'www.figma.com' ||
      url.pathSegments.length < 2 ||
      url.pathSegments[0] != 'design' ||
      url.pathSegments[1] != fileKey ||
      url.queryParameters['node-id'] != nodeId.replaceAll(':', '-')) {
    _invalid(id, 'Figma URL must resolve to the recorded file and node');
  }
}

bool _validateStatus(
  Object? value,
  String path,
  _Json delivery,
  _Json source,
  bool isFont,
  int? Function(String path) assetByteLength,
  String id,
) {
  final status = _object(value, '$id.status');
  final expectedVerification = isFont
      ? 'figma_spec_verified'
      : 'figma_source_verified';
  if (status['verification'] != expectedVerification) {
    _invalid(id, 'missing Figma source verification');
  }
  final approval = status['approval'];
  if (approval != 'pending' && approval != 'approved') {
    _invalid(id, 'unknown approval status');
  }
  final export = status['export'];
  final delivered = export == (isFont ? 'downloaded' : 'exported');
  if (!delivered && export != (isFont ? 'not_downloaded' : 'not_exported')) {
    _invalid(id, 'unknown delivery status');
  }
  final implementation = status['implementation'];
  final registered = implementation == 'registered';
  if (!registered && implementation != 'not_registered') {
    _invalid(id, 'unknown implementation status');
  }
  if ((delivered || registered) && approval != 'approved') {
    _invalid(id, 'delivery and registration require explicit approval');
  }
  if (registered && !delivered) {
    _invalid(id, 'registration requires a delivered file');
  }
  final byteLength = assetByteLength(path);
  if ((byteLength != null) != delivered) {
    _invalid(
      id,
      delivered
          ? 'delivered file is missing at $path'
          : 'unrecorded file at $path',
    );
  }
  if (delivered) {
    if (byteLength! <= 0 || delivery['sizeBytes'] != byteLength) {
      _invalid(id, 'file length differs from the recorded delivery');
    }
    if (!isFont &&
        delivery['exportedFromNodeId'] !=
            (source['masterNodeId'] ?? source['nodeId'])) {
      _invalid(id, 'delivery must cite the approved Figma master');
    }
  }
  return registered;
}

/// Generates Flutter paths for registered graphics in inventory order.
/// Call after validating the inventory.
String renderAssetReferences(String inventoryJson) {
  final inventory = jsonDecode(inventoryJson) as _Json;
  final output = StringBuffer()
    ..writeln('// Generated by tool/design_assets.dart. Do not edit by hand.')
    ..writeln()
    ..writeln('/// Approved Bateriku graphics bundled with the app.')
    ..writeln('abstract final class BaterikuAssets {');
  for (final asset in (inventory['assets']! as List).cast<_Json>()) {
    final status = asset['status']! as _Json;
    if (asset['category'] == 'font' ||
        status['implementation'] != 'registered') {
      continue;
    }
    final delivery = asset['delivery']! as _Json;
    final name = (delivery['flutterReference']! as String).split('.').last;
    final path = delivery['path']! as String;
    final line = "  static const $name = '$path';";
    if (line.length <= 80) {
      output.writeln(line);
    } else {
      output.writeln("  static const $name =\n      '$path';");
    }
  }
  output.writeln('}');
  return output.toString();
}

void main(List<String> args) {
  if (args.length != 1 || !{'--check', '--write'}.contains(args.single)) {
    stderr.writeln('Usage: dart tool/design_assets.dart [--check|--write]');
    exitCode = 64;
    return;
  }
  try {
    final inventoryJson = File(_inventoryPath).readAsStringSync();
    final summary = validateAssetInventory(
      inventoryJson: inventoryJson,
      tokenInventoryJson: File(_tokenPath).readAsStringSync(),
      assetByteLength: (path) {
        final file = File(path);
        return file.existsSync() ? file.lengthSync() : null;
      },
    );
    final dartFile = File(_dartPath);
    final expected = renderAssetReferences(inventoryJson);
    if (!dartFile.existsSync() || dartFile.readAsStringSync() != expected) {
      if (args.single == '--check') {
        _invalid(_dartPath, 'missing or stale; run with --write');
      }
      dartFile.createSync(recursive: true);
      dartFile.writeAsStringSync(expected);
    }
    stdout.writeln(
      'Validated ${summary.sharedVectors} shared vector entries, '
      '${summary.logoCandidates} logo candidates, and ${summary.fontFaces} Inter face entries. '
      '${summary.registered} entries marked registered. Flutter paths verified.',
    );
  } on FormatException catch (error) {
    stderr.writeln(error.message);
    exitCode = 1;
  } on FileSystemException catch (error) {
    stderr.writeln(error);
    exitCode = 1;
  }
}
