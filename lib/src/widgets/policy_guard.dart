import 'package:flutter/widgets.dart';

import '../core/access_decision.dart';
import '../core/access_policy.dart';
import '../core/deny_behavior.dart';
import '../core/guard.dart';
import '../core/guard_utils.dart';
import 'guard_scope.dart';
import 'guard_shell.dart';

/// Guards UI using a reusable [AccessPolicy].
class PolicyGuard extends StatelessWidget {
  /// The guard holding the user's roles and permissions. Defaults to the
  /// nearest [GuardScope].
  final Guard guard;

  /// The rule to enforce.
  final AccessPolicy policy;

  /// Builds the protected content.
  final WidgetBuilder builder;

  /// Builds the content shown when access is denied.
  final WidgetBuilder? fallbackBuilder;

  /// Optional callback with access decision details.
  final void Function(AccessDecision decision)? onDecision;

  /// If provided, rebuilds whenever this listenable updates.
  final Listenable? rebuildListenable;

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

  /// Creates a policy guard.
  const PolicyGuard({
    super.key,
    this.guard = GuardScope.inherit,
    required this.policy,
    required this.builder,
    this.fallbackBuilder,
    this.onDecision,
    this.rebuildListenable,
    this.denyBehavior = DenyBehavior.fallback,
    this.onDenied,
    this.deniedMessage,
    this.onDecisionChanged,
  });

  @override
  Widget build(BuildContext context) {
    return GuardShell.listen(rebuildListenable, () {
      final label =
          policy.name == null ? 'PolicyGuard' : 'PolicyGuard(${policy.name})';
      final decision = GuardUtils.evaluatePolicyDetailed(
        guard: GuardScope.resolve(context, guard),
        policy: policy,
        source: label,
      );
      onDecision?.call(decision);

      return GuardShell.render(
        context: context,
        decision: decision,
        label: label,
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
