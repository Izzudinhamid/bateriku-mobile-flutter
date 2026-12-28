import 'package:flutter/widgets.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../assets/bateriku_assets.dart';
import '../tokens/bateriku_tokens.dart';

/// The embedded Checkbox artwork also used by the Figma Dropdown option.
class BaterikuSelectionMark extends StatelessWidget {
  const BaterikuSelectionMark({super.key, this.color});

  final Color? color;

  @override
  Widget build(BuildContext context) => SvgPicture.asset(
    BaterikuAssets.checkboxSelectedMark,
    width: BaterikuComponentSizes.fieldIconExtent,
    height: BaterikuComponentSizes.fieldIconExtent,
    colorFilter: color == null
        ? null
        : ColorFilter.mode(color!, BlendMode.srcIn),
    excludeFromSemantics: true,
  );
}
