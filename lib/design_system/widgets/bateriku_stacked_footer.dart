import 'package:flutter/widgets.dart';

import '../tokens/bateriku_tokens.dart';
import 'bateriku_button.dart';

/// The caller's label, availability, and submission state for a footer action.
@immutable
class BaterikuFooterAction {
  const BaterikuFooterAction({
    required this.label,
    required this.onPressed,
    this.isLoading = false,
    this.loadingLabel = BaterikuButton.defaultLoadingLabel,
    this.loadingAnnouncement,
    this.variant,
    this.labelColor,
    this.showArrow = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final bool isLoading;
  final String loadingLabel;
  final String? loadingAnnouncement;
  final ButtonVariant? variant;
  final Color? labelColor;
  final bool showArrow;
}

/// Full-width stacked actions, with Primary and Secondary defaults.
/// Callers may opt into an approved alternative action variant.
///
/// Provide a bounded width and a scrollable ancestor when the viewport can be
/// shorter than its content. The footer reserves safe area and IME insets and
/// lets the parent paint the background through them.
class BaterikuStackedFooter extends StatelessWidget {
  const BaterikuStackedFooter({
    super.key,
    required this.primary,
    this.secondary,
    this.topPadding = BaterikuSpace.space12,
  });

  final BaterikuFooterAction primary;
  final BaterikuFooterAction? secondary;
  final double topPadding;

  BaterikuButton _button(BaterikuFooterAction action, ButtonVariant variant) {
    return BaterikuButton(
      variant: action.variant ?? variant,
      labelColor: action.labelColor,
      showArrow: action.showArrow,
      label: action.label,
      onPressed: action.onPressed,
      isLoading: action.isLoading,
      loadingLabel: action.loadingLabel,
      loadingAnnouncement: action.loadingAnnouncement,
    );
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      // A resizing Scaffold has already removed this inset from its body.
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: EdgeInsets.fromLTRB(
            BaterikuComponentSizes.footerHorizontalInset,
            topPadding,
            BaterikuComponentSizes.footerHorizontalInset,
            BaterikuSpace.space16,
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: BaterikuComponentSizes.footerActionGap,
            children: [
              _button(primary, ButtonVariant.primary),
              if (secondary case final action?)
                _button(action, ButtonVariant.secondary),
            ],
          ),
        ),
      ),
    );
  }
}
