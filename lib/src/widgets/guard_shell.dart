// Internal helpers shared by the guard widgets. Not exported.
import 'dart:ui' as ui;

import 'package:flutter/foundation.dart';
// Material is needed for the lock icon and tooltip.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/access_decision.dart';
import '../core/deny_behavior.dart';
import '../core/guard.dart';
import '../core/guard_config.dart';
import '../core/guard_diagnostics.dart';
import '../core/role_guard.dart';
import '../core/role_match.dart';
import 'guard_inspector.dart';
import 'guard_scope.dart';

/// Signature for a callback that receives an [AccessDecision].
typedef DecisionCallback = void Function(AccessDecision decision);

/// Signature for building a denial message from an [AccessDecision].
typedef DenialMessageBuilder = String Function(AccessDecision decision);

/// Shared rendering for guard widgets.
class GuardShell {
  GuardShell._();

  /// Calls [build] directly, or inside a [ListenableBuilder] when
  /// [listenable] is given. Same structure as before this helper existed.
  static Widget listen(Listenable? listenable, Widget Function() build) {
    if (listenable == null) return build();
    return ListenableBuilder(
      listenable: listenable,
      builder: (context, _) => build(),
    );
  }

  /// Renders a guard's output for [decision].
  ///
  /// With the default [DenyBehavior.fallback] and no [onDecisionChanged],
  /// and without a `GuardInspector` above, the result is exactly
  /// `content()` when allowed and `fallback?.call() ?? SizedBox.shrink()`
  /// when denied.
  static Widget render({
    required BuildContext context,
    required AccessDecision decision,
    required String label,
    required Widget Function() content,
    Widget Function()? fallback,
    DenyBehavior denyBehavior = DenyBehavior.fallback,
    DecisionCallback? onDenied,
    DenialMessageBuilder? deniedMessage,
    DecisionCallback? onDecisionChanged,
  }) {
    Widget result;
    var renderedNothing = false;

    if (decision.allowed) {
      result = content();
    } else if (denyBehavior == DenyBehavior.fallback) {
      final fallbackWidget = fallback?.call();
      if (fallbackWidget == null) {
        result = const SizedBox.shrink();
        renderedNothing = true;
      } else {
        result = fallbackWidget;
      }
    } else {
      result = DeniedContent(
        decision: decision,
        behavior: denyBehavior,
        onDenied: onDenied,
        deniedMessage: deniedMessage,
        child: content(),
      );
    }

    if (onDecisionChanged != null) {
      result = DecisionChangeReporter(
        decision: decision,
        onDecisionChanged: onDecisionChanged,
        child: result,
      );
    }

    if (!kReleaseMode) {
      final inspector = GuardInspectorScope.maybeOf(context);
      if (inspector != null) {
        result = GuardInspectorHighlight(
          controller: inspector,
          decision: decision,
          label: label,
          renderedNothing: renderedNothing,
          child: result,
        );
      }
    }

    return result;
  }
}

/// Renders denied content as disabled, locked, or blurred. Internal.
class DeniedContent extends StatelessWidget {
  /// The denial being rendered.
  final AccessDecision decision;

  /// How to render it. Never [DenyBehavior.fallback].
  final DenyBehavior behavior;

  /// Called when the user taps the denied content.
  final DecisionCallback? onDenied;

  /// Builds the tooltip and screen-reader message.
  final DenialMessageBuilder? deniedMessage;

  /// The protected content.
  final Widget child;

  /// Creates denied content.
  const DeniedContent({
    super.key,
    required this.decision,
    required this.behavior,
    required this.child,
    this.onDenied,
    this.deniedMessage,
  });

  @override
  Widget build(BuildContext context) {
    final messageBuilder = deniedMessage ?? GuardConfig.denialMessageBuilder;
    final message = messageBuilder?.call(decision);

    Widget content = AbsorbPointer(child: child);
    switch (behavior) {
      case DenyBehavior.fallback:
      case DenyBehavior.disable:
        content = Opacity(opacity: 0.38, child: content);
        break;
      case DenyBehavior.lock:
        content = Stack(
          alignment: Alignment.center,
          children: [
            Opacity(opacity: 0.38, child: content),
            const Icon(Icons.lock_outline, size: 20),
          ],
        );
        break;
      case DenyBehavior.blur:
        content = Stack(
          alignment: Alignment.center,
          children: [
            ClipRect(
              child: ImageFiltered(
                imageFilter: ui.ImageFilter.blur(sigmaX: 6, sigmaY: 6),
                child: content,
              ),
            ),
            const Icon(Icons.lock_outline, size: 24),
          ],
        );
        break;
    }

    // Hide the inner semantics so assistive tech cannot trigger the
    // protected actions, and describe the denial instead.
    content = Semantics(
      container: true,
      enabled: false,
      label: message ?? decision.explanation,
      onTap: onDenied == null ? null : () => onDenied!(decision),
      child: ExcludeSemantics(child: content),
    );

    if (onDenied != null) {
      content = GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: () => onDenied!(decision),
        child: content,
      );
    }

    if (message != null &&
        message.isNotEmpty &&
        Overlay.maybeOf(context) != null) {
      content =
          Tooltip(message: message, excludeFromSemantics: true, child: content);
    }

    return content;
  }
}

/// Calls [onDecisionChanged] after the first build and whenever the decision
/// changes. Internal.
class DecisionChangeReporter extends StatefulWidget {
  /// The latest decision.
  final AccessDecision decision;

  /// Callback for new decisions.
  final DecisionCallback onDecisionChanged;

  /// The guard's output.
  final Widget child;

  /// Creates the reporter.
  const DecisionChangeReporter({
    super.key,
    required this.decision,
    required this.onDecisionChanged,
    required this.child,
  });

  @override
  State<DecisionChangeReporter> createState() => _DecisionChangeReporterState();
}

class _DecisionChangeReporterState extends State<DecisionChangeReporter> {
  @override
  void initState() {
    super.initState();
    _report();
  }

  @override
  void didUpdateWidget(DecisionChangeReporter oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.decision != widget.decision) _report();
  }

  void _report() {
    final decision = widget.decision;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) widget.onDecisionChanged(decision);
    });
  }

  @override
  Widget build(BuildContext context) => widget.child;
}

/// Role evaluation shared by [AccessGuard] and `RoleBasedView`. Internal.
AccessDecision evaluateRoles({
  required BuildContext context,
  required Guard guard,
  required List<String> requiredRoles,
  required bool Function(List<String>, List<String>)? accessEvaluator,
  required RoleMatch roleMatch,
  required String reasonCode,
  required String source,
}) {
  final roles = GuardScope.resolve(context, guard).currentRoles;
  final bool hasAccess;
  if (accessEvaluator != null) {
    hasAccess = accessEvaluator(roles, requiredRoles);
  } else if (roleMatch == RoleMatch.all) {
    hasAccess = RoleGuard.hasAllRoles(roles, requiredRoles);
  } else {
    hasAccess = RoleGuard.hasAnyRole(roles, requiredRoles);
  }

  final AccessDecision decision;
  if (hasAccess) {
    decision = AccessDecision.allow(source: source);
  } else {
    final granted = roles.toSet();
    final missing = requiredRoles
        .where((role) => !GuardConfig.matcher.matchesRole(granted, role))
        .toList(growable: false);
    decision = AccessDecision.deny(
      missingRoles: missing,
      reasonCode: reasonCode,
      source: source,
    );
  }
  GuardDiagnostics.logDecision(source, decision);
  return decision;
}
