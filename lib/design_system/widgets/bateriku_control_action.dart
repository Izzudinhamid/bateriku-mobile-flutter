import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';

/// Shared activation for custom controls whose visuals come from Figma.
class BaterikuControlAction extends StatelessWidget {
  const BaterikuControlAction({
    super.key,
    required this.onActivate,
    required this.builder,
    this.focusNode,
    this.onFocusChange,
  });

  final VoidCallback? onActivate;
  final FocusNode? focusNode;
  final ValueChanged<bool>? onFocusChange;
  final Widget Function(BuildContext context, bool focused) builder;

  @override
  Widget build(BuildContext context) => FocusableActionDetector(
    focusNode: focusNode,
    enabled: onActivate != null,
    onFocusChange: onFocusChange,
    mouseCursor: onActivate == null
        ? SystemMouseCursors.basic
        : SystemMouseCursors.click,
    shortcuts: const {
      SingleActivator(LogicalKeyboardKey.enter): ActivateIntent(),
      SingleActivator(LogicalKeyboardKey.space): ActivateIntent(),
    },
    actions: <Type, Action<Intent>>{
      ActivateIntent: CallbackAction<ActivateIntent>(
        onInvoke: (_) => onActivate?.call(),
      ),
    },
    child: Builder(
      builder: (context) => GestureDetector(
        behavior: HitTestBehavior.opaque,
        excludeFromSemantics: true,
        onTap: onActivate == null
            ? null
            : () {
                Focus.of(context).requestFocus();
                onActivate!();
              },
        child: builder(
          context,
          Focus.of(context).hasFocus && onActivate != null,
        ),
      ),
    ),
  );
}
