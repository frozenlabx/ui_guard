import 'package:flutter/widgets.dart';

import '../core/access_decision.dart';
import '../core/deny_behavior.dart';
import '../core/guard.dart';
import '../core/role_match.dart';
import 'guard_scope.dart';
import 'guard_shell.dart';

/// A widget that shows [child] only if the current user has any of the [requiredRoles].
///
/// An empty [requiredRoles] list denies access.
class RoleBasedView extends StatelessWidget {
  /// The protected widget.
  final Widget child;

  /// Roles that grant access (any one of them by default).
  final List<String> requiredRoles;

  /// Shown when access is denied.
  final Widget? fallback;

  /// Custom role check. When set, it replaces [roleMatch] and the developer
  /// override.
  final bool Function(List<String> userRoles, List<String> requiredRoles)?
      accessEvaluator;

  /// The guard holding the user's roles. Defaults to the nearest
  /// [GuardScope].
  final Guard guard;

  /// Optional callback with access decision details.
  final void Function(AccessDecision decision)? onDecision;

  /// If provided, rebuilds whenever this listenable updates.
  final Listenable? rebuildListenable;

  /// How [requiredRoles] are matched. Defaults to [RoleMatch.any].
  final RoleMatch roleMatch;

  /// What to render when access is denied. Defaults to
  /// [DenyBehavior.fallback].
  final DenyBehavior denyBehavior;

  /// Called when the user taps denied content rendered with a
  /// [denyBehavior] other than [DenyBehavior.fallback].
  final void Function(AccessDecision decision)? onDenied;

  /// Builds the tooltip and screen-reader message for denied content.
  final String Function(AccessDecision decision)? deniedMessage;

  /// Called after the first build and whenever the decision changes.
  final void Function(AccessDecision decision)? onDecisionChanged;

  /// Creates a role-based view.
  const RoleBasedView({
    super.key,
    required this.child,
    required this.requiredRoles,
    this.fallback,
    this.accessEvaluator,
    this.guard = GuardScope.inherit,
    this.onDecision,
    this.rebuildListenable,
    this.roleMatch = RoleMatch.any,
    this.denyBehavior = DenyBehavior.fallback,
    this.onDenied,
    this.deniedMessage,
    this.onDecisionChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GuardShell.listen(rebuildListenable, () {
      final decision = evaluateRoles(
        context: context,
        guard: guard,
        requiredRoles: requiredRoles,
        accessEvaluator: accessEvaluator,
        roleMatch: roleMatch,
        reasonCode: 'role_based_view_denied',
        source: 'RoleBasedView',
      );
      onDecision?.call(decision);

      return GuardShell.render(
        context: context,
        decision: decision,
        label: 'RoleBasedView',
        content: () => child,
        fallback: fallback == null ? null : () => fallback!,
        denyBehavior: denyBehavior,
        onDenied: onDenied,
        deniedMessage: deniedMessage,
        onDecisionChanged: onDecisionChanged,
      );
    });
  }
}
