import 'package:flutter/widgets.dart';

import '../core/access_decision.dart';
import '../core/access_policy.dart';
import '../core/deny_behavior.dart';
import '../core/guard.dart';
import '../core/guard_utils.dart';
import '../core/role_match.dart';
import 'guard_scope.dart';
import 'guard_shell.dart';

/// Guards an interactive control (a button, menu item, or tile) and explains
/// denials instead of hiding the control.
///
/// When access is denied, [child] is shown disabled (by default) and taps go
/// to [onDenied] with the full [AccessDecision], so the app can offer an
/// upgrade or an access request:
///
/// ```dart
/// GuardedAction(
///   policy: const AccessPolicy(name: 'export', requiredRoles: ['pro']),
///   onDenied: (decision) => showUpgradeSheet(context, decision),
///   deniedMessage: (decision) => 'Export is a Pro feature',
///   child: ElevatedButton(onPressed: exportCsv, child: const Text('Export')),
/// );
/// ```
///
/// Requirements come from [policy] when given; otherwise from
/// [requiredRoles], [requiredPermissions], and [condition] (same rules as
/// `CombinedGuard`).
class GuardedAction extends StatelessWidget {
  /// The interactive control to guard.
  final Widget child;

  /// The guard holding the user's roles and permissions. Defaults to the
  /// nearest [GuardScope].
  final Guard guard;

  /// Reusable rule to enforce. Takes precedence over the inline
  /// requirements below.
  final AccessPolicy? policy;

  /// Required roles (all of them by default, see [roleMatch]).
  final List<String> requiredRoles;

  /// Required permissions (all of them).
  final List<String> requiredPermissions;

  /// Extra runtime rule that must return true.
  final bool Function()? condition;

  /// How [requiredRoles] are matched. Defaults to [RoleMatch.all].
  final RoleMatch roleMatch;

  /// How the control looks when denied. Defaults to
  /// [DenyBehavior.disable]. With [DenyBehavior.fallback], [fallback] (or
  /// nothing) is shown instead.
  final DenyBehavior denyBehavior;

  /// Shown when denied and [denyBehavior] is [DenyBehavior.fallback].
  final Widget? fallback;

  /// Called with the decision when the user taps the denied control.
  final void Function(AccessDecision decision)? onDenied;

  /// Builds the tooltip and screen-reader message for the denied control.
  /// Defaults to `GuardConfig.denialMessageBuilder`.
  final String Function(AccessDecision decision)? deniedMessage;

  /// Optional callback with access decision details, on every build.
  final void Function(AccessDecision decision)? onDecision;

  /// Called after the first build and whenever the decision changes.
  final void Function(AccessDecision decision)? onDecisionChanged;

  /// If provided, rebuilds whenever this listenable updates.
  final Listenable? rebuildListenable;

  /// Creates a guarded action.
  const GuardedAction({
    super.key,
    required this.child,
    this.guard = GuardScope.inherit,
    this.policy,
    this.requiredRoles = const [],
    this.requiredPermissions = const [],
    this.condition,
    this.roleMatch = RoleMatch.all,
    this.denyBehavior = DenyBehavior.disable,
    this.fallback,
    this.onDenied,
    this.deniedMessage,
    this.onDecision,
    this.onDecisionChanged,
    this.rebuildListenable,
  });

  @override
  Widget build(BuildContext context) {
    return GuardShell.listen(rebuildListenable, () {
      final resolved = GuardScope.resolve(context, guard);
      final label = policy?.name == null
          ? 'GuardedAction'
          : 'GuardedAction(${policy!.name})';
      final decision = policy != null
          ? GuardUtils.evaluatePolicyDetailed(
              guard: resolved,
              policy: policy!,
              source: label,
            )
          : GuardUtils.evaluateDetailed(
              guard: resolved,
              requiredRoles: requiredRoles,
              requiredPermissions: requiredPermissions,
              condition: condition,
              roleMatch: roleMatch,
              policyName: 'guarded_action',
              source: label,
            );
      onDecision?.call(decision);

      return GuardShell.render(
        context: context,
        decision: decision,
        label: label,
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
