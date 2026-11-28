import 'package:flutter/material.dart';
import 'visibility_state.dart';

/// DynamicVisibilityWrapper
/// Enforces Platform-Wide Automatic Dynamic Layout Reflow.
///
/// When [state] is [VisibilityState.hide]:
/// - Completely unmounts the widget with [SizedBox.shrink()].
/// - Does NOT preserve width or height.
/// - Leaves zero margins, padding, or empty containers.
/// - Sibling flex containers and grid columns auto-reflow instantly.
class DynamicVisibilityWrapper extends StatelessWidget {
  final String componentKey;
  final VisibilityState state;
  final Widget child;
  final Widget? fallback;
  final bool isAdminUser;

  const DynamicVisibilityWrapper({
    super.key,
    required this.componentKey,
    required this.state,
    required this.child,
    this.fallback,
    this.isAdminUser = false,
  });

  @override
  Widget build(BuildContext context) {
    switch (state) {
      case VisibilityState.show:
      case VisibilityState.enable:
        return child;

      case VisibilityState.hide:
        // Zero-gap reflow: removes element completely from layout tree
        return fallback ?? const SizedBox.shrink();

      case VisibilityState.disable:
        return IgnorePointer(
          ignoring: true,
          child: Opacity(
            opacity: 0.45,
            child: child,
          ),
        );

      case VisibilityState.adminOnly:
        return isAdminUser ? child : (fallback ?? const SizedBox.shrink());
    }
  }
}
