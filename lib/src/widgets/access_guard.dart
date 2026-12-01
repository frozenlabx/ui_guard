import 'package:flutter/widgets.dart';

import '../core/access_decision.dart';
import '../core/deny_behavior.dart';
import '../core/guard.dart';
import '../core/role_match.dart';
import 'guard_scope.dart';
import 'guard_shell.dart';

/// A widget that guards an entire screen or widget subtree based on user roles.
///
/// By default the user needs **any one** of [requiredRoles] (see
/// [roleMatch]). An empty [requiredRoles] list denies access.
class AccessGuard extends StatelessWidget {
  /// Roles that grant access (any one of them by default).
  final List<String> requiredRoles;

  /// Builds the protected content.
  final WidgetBuilder builder;

  /// Builds the content shown when access is denied.
  final WidgetBuilder? fallbackBuilder;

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

  /// Called when the user taps denied content rendered with
  /// [DenyBehavior.disable], [DenyBehavior.lock], or [DenyBehavior.blur].
  final void Function(AccessDecision decision)? onDenied;

  /// Builds the tooltip and screen-reader message for denied content.
  /// Defaults to `GuardConfig.denialMessageBuilder`.
  final String Function(AccessDecision decision)? deniedMessage;

  /// Called after the first build and whenever the decision changes (unlike
  /// [onDecision], which runs on every build).
  final void Function(AccessDecision decision)? onDecisionChanged;

  /// Creates a role-based guard.
  const AccessGuard({
    super.key,
    required this.requiredRoles,
    required this.builder,
    this.fallbackBuilder,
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
        reasonCode: 'access_guard_denied',
        source: 'AccessGuard',
      );
      onDecision?.call(decision);

      return GuardShell.render(
        context: context,
        decision: decision,
        label: 'AccessGuard',
        content: () => builder(context),
        fallback:
            fallbackBuilder == null ? null : () => fallbackBuilder!(context),
        denyBehavior: denyBehavior,
        onDenied: onDenied,
        deniedMessage: deniedMessage,
        onDecisionChanged: onDecisionChanged,
      );
    });
  }
}
