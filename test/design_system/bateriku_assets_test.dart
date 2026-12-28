import 'dart:convert';
import 'dart:io';
import 'dart:ui' as ui;

import 'package:bateriku_ui/design_system/assets/bateriku_assets.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';

typedef _Json = Map<String, Object?>;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final inventory = jsonDecode(
    File('docs/design_system/asset_inventory.json').readAsStringSync(),
  ) as _Json;
  final assets = (inventory['assets']! as List).cast<_Json>();
  final registered = assets.where((asset) {
    final status = asset['status']! as _Json;
    return status['implementation'] == 'registered';
  });
  final graphics = registered.where((asset) => asset['category'] != 'font');

  test(
    'only approved graphics are registered in the asset directories',
    () async {
      final manifest = await AssetManifest.loadFromAssetBundle(rootBundle);
      final registeredPaths = graphics.map((asset) {
        final delivery = asset['delivery']! as _Json;
        return delivery['path'];
      });
      expect(
        manifest.listAssets().where(
          (path) => const [
            'assets/icons/',
            'assets/illustrations/',
            'assets/logos/',
            'assets/widget_gallery/',
          ].any(path.startsWith),
        ),
        unorderedEquals(registeredPaths),
      );
    },
  );

  test(
    'the Flutter font manifest only lists approved Inter deliveries',
    () async {
      final manifest =
          jsonDecode(await rootBundle.loadString('FontManifest.json')) as List;
      final manifestPaths = manifest
          .cast<_Json>()
          .where((font) {
            return font['family'] == 'Inter';
          })
          .expand((font) => (font['fonts']! as List).cast<_Json>())
          .map((entry) => entry['asset']);
      final approvedPaths = registered
          .where((asset) => asset['category'] == 'font')
          .map((asset) => (asset['delivery']! as _Json)['path']);
      expect(manifestPaths, unorderedEquals(approvedPaths));
    },
  );

  for (final asset in graphics) {
    final delivery = asset['delivery']! as _Json;
    final source = asset['source']! as _Json;
    final path = delivery['path']! as String;
    test('$path loads and renders at its Figma bounds', () async {
      final data = await rootBundle.load(path);
      expect(data.lengthInBytes, delivery['sizeBytes']);

      final width = source['width']! as num;
      final height = source['height']! as num;
      if (delivery['format'] != 'svg') {
        final codec = await ui.instantiateImageCodec(
          data.buffer.asUint8List(data.offsetInBytes, data.lengthInBytes),
        );
        addTearDown(codec.dispose);
        final frame = await codec.getNextFrame();
        addTearDown(frame.image.dispose);
        final pixelWidth = delivery['pixelWidth'] ?? width;
        final pixelHeight = delivery['pixelHeight'] ?? height;
        if (asset['batch'] == 'home_dashboard') {
          expect(delivery['exportScale'], 3);
          expect(pixelWidth, (source['renderWidth']! as num) * 3);
          expect(pixelHeight, (source['renderHeight']! as num) * 3);
        }
        expect(frame.image.width, pixelWidth);
        expect(frame.image.height, pixelHeight);
        if (asset['batch'] == 'onboarding_entry' ||
            asset['batch'] == 'home_dashboard') {
          final rgba = (await frame.image.toByteData(
            format: ui.ImageByteFormat.rawRgba,
          ))!;
          final bytes = rgba.buffer.asUint8List(
            rgba.offsetInBytes,
            rgba.lengthInBytes,
          );
          var transparent = false;
          var visible = false;
          for (var i = 3; i < bytes.length; i += 4) {
            transparent |= bytes[i] == 0;
            visible |= bytes[i] > 0;
          }
          expect(
            transparent,
            isTrue,
            reason: 'Figma artwork must retain transparency',
          );
          expect(visible, isTrue);
        }
        return;
      }
      final picture = await vg.loadPicture(SvgAssetLoader(path), null);
      addTearDown(picture.picture.dispose);
      expect(picture.size.width, closeTo(width, 0.001));
      expect(picture.size.height, closeTo(height, 0.001));

      final image = await picture.picture.toImage(width.ceil(), height.ceil());
      addTearDown(image.dispose);
      final rgba = (await image.toByteData(
        format: ui.ImageByteFormat.rawRgba,
      ))!;
      final pixels = rgba.buffer.asUint8List(
        rgba.offsetInBytes,
        rgba.lengthInBytes,
      );
      var hasVisiblePixel = false;
      var hasTransparentPixel = false;
      for (var i = 3; i < pixels.length; i += 4) {
        hasVisiblePixel |= pixels[i] > 0;
        hasTransparentPixel |= pixels[i] == 0;
      }
      expect(hasVisiblePixel, isTrue);
      expect(hasTransparentPixel, isTrue);
    });
  }

  testWidgets('a consumer loads an SVG through a centralized path', (
    tester,
  ) async {
    await tester.runAsync(() async {
      await tester.pumpWidget(
        Directionality(
          textDirection: TextDirection.ltr,
          child: Center(child: SvgPicture.asset(BaterikuAssets.closeIcon)),
        ),
      );
      final picture = await vg.loadPicture(
        const SvgAssetLoader(BaterikuAssets.closeIcon),
        null,
      );
      picture.picture.dispose();
    });
    await tester.pumpAndSettle();
    expect(tester.getSize(find.byType(SvgPicture)), const Size(24, 24));
  });
}
