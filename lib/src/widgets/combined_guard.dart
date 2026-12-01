import 'package:flutter/widgets.dart';

import '../core/access_decision.dart';
import '../core/deny_behavior.dart';
import '../core/guard.dart';
import '../core/guard_utils.dart';
import '../core/role_match.dart';
import 'guard_scope.dart';
import 'guard_shell.dart';

/// A flexible access control widget that combines roles, permissions,
/// and custom conditions into a single guard.
///
/// By default the user needs **all** [requiredRoles] (see [roleMatch]) and
/// **all** [requiredPermissions], and [condition] must return true. Empty
/// lists always pass.
class CombinedGuard extends StatelessWidget {
  /// The guard holding the user's roles and permissions. Defaults to the
  /// nearest [GuardScope].
  final Guard guard;

  /// Required roles (all of them by default).
  final List<String> requiredRoles;

  /// Required permissions (all of them).
  final List<String> requiredPermissions;

  /// Extra runtime rule that must return true.
  final bool Function()? condition;

  /// Builds the protected content.
  final WidgetBuilder builder;

  /// Builds the content shown when access is denied.
  final WidgetBuilder? fallbackBuilder;

  /// Optional callback with access decision details.
  final void Function(AccessDecision decision)? onDecision;

  /// If provided, rebuilds whenever this listenable updates.
  final Listenable? rebuildListenable;

  /// How [requiredRoles] are matched. Defaults to [RoleMatch.all].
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

  /// Creates a combined guard.
  const CombinedGuard({
    super.key,
    this.guard = GuardScope.inherit,
    this.requiredRoles = const [],
    this.requiredPermissions = const [],
    this.condition,
    required this.builder,
    this.fallbackBuilder,
    this.onDecision,
    this.rebuildListenable,
    this.roleMatch = RoleMatch.all,
    this.denyBehavior = DenyBehavior.fallback,
    this.onDenied,
    this.deniedMessage,
    this.onDecisionChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GuardShell.listen(rebuildListenable, () {
      final decision = GuardUtils.evaluateDetailed(
        guard: GuardScope.resolve(context, guard),
        requiredRoles: requiredRoles,
        requiredPermissions: requiredPermissions,
        condition: condition,
        policyName: 'combined_guard',
        roleMatch: roleMatch,
        source: 'CombinedGuard',
      );
      onDecision?.call(decision);

      return GuardShell.render(
        context: context,
        decision: decision,
        label: 'CombinedGuard',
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
