import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/access_decision.dart';
import '../core/guard_config.dart';
import '../core/guard_diagnostics.dart';
import '../core/guard_utils.dart';
import 'guard_shell.dart';

/// A widget that conditionally renders its child based on a specified time window.
///
/// `TimedAccessGuard` allows you to control access to a portion of the UI based on
/// a fixed time range (`start` to `end`). This is useful for features that should only
/// be visible or active during a specific period—such as flash sales, scheduled promotions,
/// live events, or timed maintenance windows.
///
/// The widget rebuilds every [checkInterval] (default is 1 second), making it
/// reactive to time updates in real-time.
///
/// ### Example:
/// ```dart
/// TimedAccessGuard(
///   start: DateTime(2025, 7, 19, 10, 0),
///   end: DateTime(2025, 7, 19, 18, 0),
///   builder: (_) => Text("Access allowed"),
///   fallbackBuilder: (_) => Text("Access denied"),
/// )
/// ```
///
/// ### Parameters:
/// - [start]: The beginning of the access window. Exclusive by default; set
///   [inclusiveStart] to include it.
/// - [end]: The end of the access window (exclusive).
/// - [builder]: The widget to render if current time is within the window.
/// - [fallbackBuilder]: An optional widget to show outside the time window. If not provided, an empty box is shown.
/// - [checkInterval]: How often the window is re-checked. Defaults to 1 second.
/// - [onTimeUpdate]: Optional callback that receives the remaining time (until `end`) after each build.
///
/// ### Behavior:
/// - If current time is within the window: [builder] is rendered.
/// - If current time is before or after the window: [fallbackBuilder] or `SizedBox.shrink()` is shown.
/// - [onTimeUpdate] is invoked after each build with remaining time (zero if expired).
/// - `GuardConfig.developerOverrideEnabled` shows [builder] regardless of time.
///
/// ### Notes:
/// - By default the window is `(start, end)`: comparisons use `.isAfter(start)`
///   and `.isBefore(end)`, so if `now == start` the builder is **not** shown
///   until the clock ticks forward. With `inclusiveStart: true` the window is
///   `[start, end)`.
/// - `fallbackBuilder` can be used to indicate expired or inactive state.
///
/// ### Use Cases:
/// - Temporarily enable/disable sections of UI based on time
/// - Maintenance banners or blackouts
/// - Scheduled releases or countdowns
/// - Time-limited access to premium features or rewards
class TimedAccessGuard extends StatelessWidget {
  /// Start of the window (exclusive unless [inclusiveStart] is true).
  final DateTime start;

  /// End of the window (exclusive).
  final DateTime end;

  /// Builds the content shown inside the window.
  final WidgetBuilder builder;

  /// Builds the content shown outside the window.
  final WidgetBuilder? fallbackBuilder;

  /// How often the widget re-checks the time and rebuilds.
  final Duration checkInterval;

  /// Optional callback to send the remaining time on each update.
  final void Function(Duration timeLeft)? onTimeUpdate;

  /// Whether `now == start` counts as inside the window. Defaults to false.
  final bool inclusiveStart;

  /// Optional callback with access decision details, on every build.
  final void Function(AccessDecision decision)? onDecision;

  /// Called after the first build and whenever the decision changes.
  final void Function(AccessDecision decision)? onDecisionChanged;

  /// Creates a time-window guard.
  const TimedAccessGuard({
    super.key,
    required this.start,
    required this.end,
    required this.builder,
    this.fallbackBuilder,
    this.checkInterval = const Duration(seconds: 1),
    this.onTimeUpdate,
    this.inclusiveStart = false,
    this.onDecision,
    this.onDecisionChanged,
  });

  @override
  Widget build(BuildContext context) => _TimedAccessGuardBody(config: this);
}

/// Holds the timer so the public widget can stay a [StatelessWidget].
class _TimedAccessGuardBody extends StatefulWidget {
  final TimedAccessGuard config;

  const _TimedAccessGuardBody({required this.config});

  @override
  State<_TimedAccessGuardBody> createState() => _TimedAccessGuardState();
}

class _TimedAccessGuardState extends State<_TimedAccessGuardBody> {
  TimedAccessGuard get config => widget.config;

  Timer? _timer;

  @override
  void initState() {
    super.initState();
    _startTimer();
  }

  @override
  void didUpdateWidget(_TimedAccessGuardBody oldBody) {
    super.didUpdateWidget(oldBody);
    final oldWidget = oldBody.config;
    if (oldWidget.checkInterval != config.checkInterval) _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(config.checkInterval, (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  Widget build(BuildContext context) {
    final now = DateTime.now();
    final inWindow = GuardUtils.isInTimeRange(
      config.start,
      config.end,
      now: now,
      inclusiveStart: config.inclusiveStart,
    );

    final onTimeUpdate = config.onTimeUpdate;
    if (onTimeUpdate != null) {
      final timeLeft = GuardUtils.timeLeft(config.end, now: now);
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted) onTimeUpdate(timeLeft);
      });
    }

    final allowed = GuardConfig.isOverrideActive || inWindow;
    final decision = allowed
        ? AccessDecision.allow(source: 'TimedAccessGuard')
        : AccessDecision.deny(
            failedCondition: true,
            reasonCode: 'timed_access_guard_denied',
            source: 'TimedAccessGuard',
          );
    GuardDiagnostics.logDecision('TimedAccessGuard', decision);
    config.onDecision?.call(decision);

    return GuardShell.render(
      context: context,
      decision: decision,
      label: 'TimedAccessGuard',
      content: () => config.builder(context),
      fallback: config.fallbackBuilder == null
          ? null
          : () => config.fallbackBuilder!(context),
      onDecisionChanged: config.onDecisionChanged,
    );
  }
}
