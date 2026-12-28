import 'package:flutter_svg/flutter_svg.dart';
import 'package:material_ui/material_ui.dart';

import '../../design_system/assets/bateriku_assets.dart';
import '../../design_system/theme/bateriku_text_styles.dart';
import '../../design_system/tokens/bateriku_tokens.dart';
import '../../design_system/widgets/bateriku_cards.dart';
import '../../design_system/widgets/bateriku_stacked_footer.dart';
import 'garage_ui.dart';
import 'state/garage_controller.dart';

/// Presents an acknowledged vehicle registration or update.
class GarageVehicleSuccessScreen extends StatelessWidget {
  const GarageVehicleSuccessScreen({
    super.key,
    required this.title,
    required this.heading,
    required this.message,
    required this.vehicle,
    required this.pending,
    required this.onDone,
  });

  final String title, heading, message;
  final GarageVehicle vehicle;
  final bool pending;
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final draft = vehicle.draft;
    return GaragePage(
      title: title,
      canPop: !pending,
      onBack: onDone,
      primary: BaterikuFooterAction(
        label: 'Done',
        onPressed: pending ? null : onDone,
        isLoading: pending,
      ),
      children: [
        const SizedBox(height: BaterikuSpace.space24),
        Center(
          child: SvgPicture.asset(
            BaterikuAssets.successIllustration,
            width: BaterikuComponentSizes.statusIllustrationMinimum,
            height: BaterikuComponentSizes.statusIllustrationMinimum,
            excludeFromSemantics: true,
          ),
        ),
        Semantics(
          header: true,
          liveRegion: true,
          child: Text(
            heading,
            textAlign: TextAlign.center,
            style: BaterikuTypography.headingScreen.toTextStyle(
              color: BaterikuSemanticColors.textPrimary,
            ),
          ),
        ),
        Text(
          message,
          textAlign: TextAlign.center,
          style: BaterikuTypography.bodyDefault.toTextStyle(
            color: BaterikuSemanticColors.textSecondary,
          ),
        ),
        const SizedBox(height: BaterikuSpace.space4),
        GaragePanel(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: BaterikuSpace.space12,
            children: [
              const GarageHeading('Vehicle details'),
              BaterikuSummaryRow(
                label: 'Registration number',
                amount: draft.plate,
              ),
              BaterikuSummaryRow(label: 'Manufacturer', amount: draft.make),
              BaterikuSummaryRow(label: 'Model', amount: draft.model),
              BaterikuSummaryRow(label: 'Year', amount: draft.year),
              if (draft.variant case final variant?)
                BaterikuSummaryRow(label: 'Variant', amount: variant),
              if (draft.fuel case final fuel?)
                BaterikuSummaryRow(label: 'Fuel type', amount: fuel),
              if (draft.colour case final colour?)
                BaterikuSummaryRow(label: 'Colour', amount: colour),
              if (draft.mileage case final mileage?)
                BaterikuSummaryRow(
                  label: 'Mileage',
                  amount: garageMileage(mileage),
                ),
            ],
          ),
        ),
      ],
    );
  }
}
