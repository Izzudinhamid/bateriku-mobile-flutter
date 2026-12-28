import 'package:bateriku_ui/design_system/assets/bateriku_assets.dart';
import 'package:bateriku_ui/design_system/theme/bateriku_theme.dart';
import 'package:bateriku_ui/design_system/tokens/bateriku_tokens.dart';
import 'package:bateriku_ui/design_system/widgets/bateriku_button.dart';
import 'package:bateriku_ui/features/onboarding/screens/onboarding_signed_in_screen.dart';
import 'package:flutter_svg/flutter_svg.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets(
    'signed-in original artwork retains its 120 px geometry in the 96 px instance',
    (tester) async {
      tester.view.physicalSize = const Size(360, 800);
      tester.view.devicePixelRatio = 1;
      tester.view.padding = const FakeViewPadding(top: 44, bottom: 34);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      addTearDown(tester.view.resetPadding);
      var continued = false;
      await tester.pumpWidget(
        MaterialApp(
          theme: BaterikuTheme.verifiedLight,
          home: OnboardingSignedInScreen(onContinue: () => continued = true),
        ),
      );
      await tester.pumpAndSettle();
      final artwork = find.byType(SvgPicture);
      final slot = find.ancestor(
        of: artwork,
        matching: find.byType(OverflowBox),
      );
      expect(tester.getSize(slot), const Size(96, 96));
      expect(tester.getSize(artwork), const Size(120, 120));
      expect(tester.getTopLeft(artwork), tester.getTopLeft(slot));
      expect(tester.getTopLeft(slot), const Offset(16, 168));
      expect(
        (tester.widget<SvgPicture>(artwork).bytesLoader as SvgAssetLoader)
            .assetName,
        BaterikuAssets.successIllustration,
      );
      final heading = find.text('You’re signed in');
      expect(
        tester.getTopLeft(heading).dy - tester.getBottomLeft(slot).dy,
        BaterikuSpace.space16,
      );
      expect(tester.widget<Text>(heading).style!.fontSize, 28);
      expect(
        tester
            .getBottomLeft(
              find.widgetWithText(BaterikuButton, 'Continue to Home'),
            )
            .dy,
        750,
      );
      await tester.tap(find.widgetWithText(BaterikuButton, 'Continue to Home'));
      expect(continued, isTrue);
    },
  );
}
