import 'dart:math' as math;
import 'dart:ui' show SemanticsRole;

import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../theme/bateriku_theme.dart';
import '../tokens/bateriku_tokens.dart';
import 'bateriku_app_header.dart';
import 'bateriku_control_action.dart';
import 'bateriku_stacked_footer.dart';

enum BaterikuSheetExtent {
  compact(BaterikuComponentSizes.sheetCompactHeight),
  medium(BaterikuComponentSizes.sheetMediumHeight),
  expanded(BaterikuComponentSizes.sheetExpandedHeight);

  const BaterikuSheetExtent(this.referenceHeight);

  final double referenceHeight;
}

/// A shared informational sheet. The caller supplies the scrim paint and owns
/// any action that opens another destination. Secondary dismisses the sheet.
class BaterikuBottomSheet extends StatefulWidget {
  const BaterikuBottomSheet({
    super.key,
    required this.title,
    this.subtitle,
    this.summary,
    this.content,
    this.illustration,
    this.primary,
    this.secondaryLabel,
    this.initialExtent = BaterikuSheetExtent.compact,
    this.showHandle = true,
    this.closeLabel = 'Close',
    this.expandLabel = 'Expand sheet',
    this.reduceLabel = 'Reduce sheet',
  }) : assert(secondaryLabel == null || primary != null);

  final String title;
  final String? subtitle;
  final String? summary;
  final Widget? content;
  final Widget? illustration;
  final BaterikuFooterAction? primary;
  final String? secondaryLabel;
  final BaterikuSheetExtent initialExtent;
  final bool showHandle;
  final String closeLabel;
  final String expandLabel;
  final String reduceLabel;

  static Future<T?> show<T>(
    BuildContext context, {
    required Widget sheet,
    required Color barrierColor,
    FocusNode? opener,
    bool isDismissible = true,
  }) async {
    final navigator = Navigator.of(context);
    final returnFocus = opener ?? FocusManager.instance.primaryFocus;
    final localizations = MaterialLocalizations.of(context);
    final route = ModalBottomSheetRoute<T>(
      builder: (_) => sheet,
      capturedThemes: InheritedTheme.capture(
        from: context,
        to: navigator.context,
      ),
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: false,
      enableDrag: false,
      isDismissible: isDismissible,
      requestFocus: true,
      backgroundColor: Colors.transparent,
      elevation: 0,
      shape: const RoundedRectangleBorder(),
      constraints: const BoxConstraints(),
      modalBarrierColor: barrierColor,
      barrierLabel: localizations.scrimLabel,
      barrierOnTapHint: localizations.scrimOnTapHint(
        localizations.bottomSheetLabel,
      ),
    );
    final result = await navigator.push(route);
    await route.completed;
    if (returnFocus?.context?.mounted ?? false) returnFocus!.requestFocus();
    return result;
  }

  @override
  State<BaterikuBottomSheet> createState() => _BaterikuBottomSheetState();
}

class _BaterikuBottomSheetState extends State<BaterikuBottomSheet> {
  late var _extent = widget.initialExtent;
  final _focusScope = FocusScopeNode(
    traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
  );

  @override
  void dispose() {
    _focusScope.dispose();
    super.dispose();
  }

  void _dismiss() => Navigator.of(context).maybePop();

  void _resize() => setState(() {
    _extent = switch (_extent) {
      BaterikuSheetExtent.compact ||
      BaterikuSheetExtent.expanded => BaterikuSheetExtent.medium,
      BaterikuSheetExtent.medium => BaterikuSheetExtent.expanded,
    };
  });

  @override
  Widget build(BuildContext context) {
    final keyboard = MediaQuery.viewInsetsOf(context).bottom;
    return Padding(
      padding: EdgeInsets.only(bottom: keyboard),
      child: MediaQuery.removeViewInsets(
        context: context,
        removeBottom: true,
        child: LayoutBuilder(
          builder: (context, constraints) => SizedBox(
            width: double.infinity,
            height: math.min(_extent.referenceHeight, constraints.maxHeight),
            child: Material(
              color: BaterikuLightColors.surfaceBase,
              clipBehavior: Clip.antiAlias,
              shape: const RoundedRectangleBorder(
                side: BorderSide(
                  color: BaterikuNavigationColors.navigationDivider,
                ),
                borderRadius: BorderRadius.vertical(
                  top: Radius.circular(BaterikuComponentSizes.sheetTopRadius),
                ),
              ),
              child: _dialog(),
            ),
          ),
        ),
      ),
    );
  }

  Widget _dialog() => FocusScope(
    node: _focusScope,
    child: Shortcuts(
      shortcuts: const {
        SingleActivator(LogicalKeyboardKey.escape): DismissIntent(),
      },
      child: Actions(
        actions: <Type, Action<Intent>>{
          DismissIntent: CallbackAction<DismissIntent>(
            onInvoke: (_) => _dismiss(),
          ),
        },
        child: Semantics(
          role: SemanticsRole.dialog,
          explicitChildNodes: true,
          child: CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.manual,
            slivers: [
              SliverToBoxAdapter(child: _body()),
              SliverFillRemaining(
                hasScrollBody: false,
                child: Align(
                  alignment: Alignment.bottomCenter,
                  child: _actions(),
                ),
              ),
            ],
          ),
        ),
      ),
    ),
  );

  Widget _body() => Column(
    mainAxisSize: MainAxisSize.min,
    crossAxisAlignment: CrossAxisAlignment.stretch,
    spacing: BaterikuSpace.space8,
    children: [
      if (widget.showHandle)
        BaterikuControlAction(
          onActivate: _resize,
          builder: (context, _) => Semantics(
            button: true,
            label: _extent == BaterikuSheetExtent.expanded
                ? widget.reduceLabel
                : widget.expandLabel,
            onTap: _resize,
            child: const SizedBox(
              height: BaterikuComponentSizes.fieldBaselineHeight,
              child: Center(
                child: SizedBox(
                  width: BaterikuComponentSizes.sheetHandleWidth,
                  height: BaterikuSpace.space4,
                  child: DecoratedBox(
                    decoration: BoxDecoration(
                      color: BaterikuSemanticColors.borderControl,
                      borderRadius: BorderRadius.all(
                        Radius.circular(BaterikuRadius.radius999),
                      ),
                    ),
                  ),
                ),
              ),
            ),
          ),
        ),
      Padding(
        padding: const EdgeInsetsDirectional.only(
          start: BaterikuSpace.space24,
          end: BaterikuSpace.space16,
        ),
        child: Row(
          spacing: BaterikuSpace.space8,
          children: [
            Expanded(
              child: Focus(
                autofocus: true,
                skipTraversal: true,
                child: Semantics(
                  header: true,
                  child: Text(
                    widget.title,
                    style: BaterikuTypography.headingCompact.toTextStyle(
                      color: BaterikuSemanticColors.textPrimary,
                    ),
                  ),
                ),
              ),
            ),
            BaterikuHeaderAction(
              kind: BaterikuHeaderActionKind.close,
              label: widget.closeLabel,
              onPressed: _dismiss,
            ),
          ],
        ),
      ),
      if (widget.illustration case final artwork?
          when _extent != BaterikuSheetExtent.compact)
        Padding(
          padding: const EdgeInsets.symmetric(vertical: BaterikuSpace.space8),
          child: Center(child: artwork),
        ),
      Padding(
        padding: const EdgeInsets.symmetric(horizontal: BaterikuSpace.space24),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          spacing: BaterikuSpace.space12,
          children: [
            if (widget.subtitle case final subtitle?)
              Text(
                subtitle,
                style: BaterikuTypography.labelAction.toTextStyle(
                  color: BaterikuSemanticColors.textPrimary,
                ),
              ),
            if (widget.summary case final summary?)
              Text(
                summary,
                style: BaterikuTypography.bodyComfortable.toTextStyle(
                  color: BaterikuSemanticColors.textSecondary,
                ),
              ),
            ?widget.content,
          ],
        ),
      ),
    ],
  );

  Widget _actions() {
    final primary = widget.primary;
    final secondary = widget.secondaryLabel;
    return primary == null
        ? const SafeArea(
            top: false,
            child: SizedBox(height: BaterikuSpace.space16),
          )
        : BaterikuStackedFooter(
            primary: primary,
            secondary: secondary == null
                ? null
                : BaterikuFooterAction(label: secondary, onPressed: _dismiss),
          );
  }
}
