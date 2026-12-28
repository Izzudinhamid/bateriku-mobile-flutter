import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';

import '../../tool/design_assets.dart';

typedef _Json = Map<String, Object?>;

void main() {
  final source = File('docs/design_system/asset_inventory.json')
      .readAsStringSync();
  final tokens = File('docs/design_system/design_tokens.json')
      .readAsStringSync();

  _Json copyInventory() => jsonDecode(source) as _Json;
  List<_Json> assets(_Json inventory) =>
      (inventory['assets']! as List<Object?>).cast<_Json>();

  int? localByteLength(String path) {
    final file = File(path);
    return file.existsSync() ? file.lengthSync() : null;
  }

  AssetInventorySummary check(
    _Json inventory, {
    int? Function(String)? byteLength,
  }) => validateAssetInventory(
    inventoryJson: jsonEncode(inventory),
    tokenInventoryJson: tokens,
    assetByteLength: byteLength ?? localByteLength,
  );

  Matcher rejects(String reason) => throwsA(
    isA<FormatException>().having(
      (error) => error.message,
      'message',
      contains(reason),
    ),
  );

  test('the inventory registers 27 shared vectors and 3 canonical logos', () {
    final summary = check(copyInventory());
    expect(summary, (
      sharedVectors: 27,
      logoCandidates: 3,
      fontFaces: 5,
      registered: 84,
    ));
    expect((copyInventory()['catalogue']! as _Json)['reconciliation'], 'open');
  });

  test('the verified batch cannot silently lose a Figma component', () {
    final inventory = copyInventory();
    assets(inventory).removeWhere((asset) => asset['id'] == 'icons.close');
    expect(
      () => check(inventory),
      rejects('missing verified components: icons.close'),
    );
  });

  test('the source dimensions match the original vector master', () {
    final inventory = copyInventory();
    final close = assets(inventory)
        .singleWhere((asset) => asset['id'] == 'icons.close');
    (close['source']! as _Json)['width'] = 25;
    expect(
      () => check(inventory),
      rejects('Figma master or dimensions differ from UI-01'),
    );
  });

  test('asset paths stay within their approved category folder', () {
    final inventory = copyInventory();
    (assets(inventory).first['delivery']! as _Json)['path'] =
        'assets/icons/../logos/close.svg';
    expect(
      () => check(inventory),
      rejects('asset path must match its category'),
    );
  });

  test('file format must agree with the intended extension', () {
    final inventory = copyInventory();
    (assets(inventory).first['delivery']! as _Json)['format'] = 'png';
    expect(
      () => check(inventory),
      rejects('asset path must match its category and file format'),
    );
  });

  test('the Inter plan retains the approved typography variation settings', () {
    final inventory = copyInventory();
    final italic = assets(inventory)
        .firstWhere((asset) => asset['id'] == 'fonts.inter.extraBoldItalic');
    final face = italic['face']! as _Json;
    (face['figmaAxes']! as _Json)['slnt'] = 0;
    expect(
      () => check(inventory),
      rejects('font variation settings differ from UI-01'),
    );
  });

  test('delivery requires approval and cannot claim a missing file', () {
    final inventory = copyInventory();
    final status = assets(inventory).first['status']! as _Json;
    status['approval'] = 'pending';
    expect(
      () => check(inventory),
      rejects('delivery and registration require explicit approval'),
    );
    status['approval'] = 'approved';
    expect(
      () => check(
        inventory,
        byteLength: (path) {
          return path == 'assets/icons/close.svg'
              ? null
              : localByteLength(path);
        },
      ),
      rejects('delivered file is missing at assets/icons/close.svg'),
    );
  });

  test('registration requires a recorded delivery', () {
    final inventory = copyInventory();
    final status = assets(inventory).first['status']! as _Json;
    status['approval'] = 'approved';
    status['export'] = 'not_exported';
    expect(
      () => check(inventory),
      rejects('registration requires a delivered file'),
    );
  });

  test('a local file in a pending slot is flagged as unrecorded', () {
    expect(
      () => check(
        copyInventory(),
        byteLength: (path) => path == 'assets/fonts/inter/Inter-Regular.ttf'
            ? 1
            : localByteLength(path),
      ),
      rejects('unrecorded file at assets/fonts/inter/Inter-Regular.ttf'),
    );
  });

  test('a file with a different length is flagged', () {
    final inventory = copyInventory();
    (assets(inventory).first['delivery']! as _Json)['sizeBytes'] = 1;
    expect(() => check(inventory), rejects('file length differs'));
  });

  test('an exported logo must cite its canonical master', () {
    final inventory = copyInventory();
    final logo = assets(inventory)
        .firstWhere((asset) => asset['category'] == 'logo');
    (logo['delivery']! as _Json)['exportedFromNodeId'] =
        (logo['source']! as _Json)['nodeId'];
    expect(
      () => check(inventory),
      rejects('delivery must cite the approved Figma master'),
    );
  });

  test('asset references match the inventory and omit pending font paths', () {
    final generated = renderAssetReferences(source);
    expect(
      File('lib/design_system/assets/bateriku_assets.dart').readAsStringSync(),
      generated,
    );
    expect(generated, contains("closeIcon = 'assets/icons/close.svg'"));
    expect(generated, isNot(contains('assets/fonts/')));
  });
}
