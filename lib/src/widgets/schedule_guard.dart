import 'dart:async';

import 'package:flutter/widgets.dart';

import '../core/access_decision.dart';
import '../core/guard_config.dart';
import '../core/guard_diagnostics.dart';
import '../core/guard_utils.dart';
import 'guard_shell.dart';

/// A widget that controls access to its child widget based on a cron-style schedule.
///
/// The schedule is checked when the widget is first built and then every
/// [checkInterval]. See `ScheduleParser` for the supported cron syntax.
///
/// ```dart
/// ScheduleGuard(
///   schedule: '0-59 9-17 * * MON-FRI', // weekdays, 9:00–17:59
///   builder: (_) => const Text('Support chat is open'),
///   fallbackBuilder: (_) => const Text('Support is closed'),
/// );
/// ```
class ScheduleGuard extends StatelessWidget {
  /// The cron expression (`minute hour day-of-month month day-of-week`).
  final String schedule;

  /// Builds the content shown while the schedule matches.
  final WidgetBuilder builder;

  /// Builds the content shown while the schedule does not match.
  final WidgetBuilder? fallbackBuilder;

  /// How often the schedule is re-checked. Defaults to one minute.
  final Duration checkInterval;

  /// If true, evaluates schedule against UTC time.
  final bool useUtc;

  /// When true and both day-of-month and day-of-week are restricted, a day
  /// matches if **either** matches (standard Unix cron). Defaults to false
  /// (both must match).
  final bool standardCronSemantics;

  /// Builds the widget shown when [schedule] is invalid. Defaults to red
  /// error text.
  final Widget Function(BuildContext context, String error)?
      invalidScheduleBuilder;

  /// Optional callback with access decision details, on every build.
  final void Function(AccessDecision decision)? onDecision;

  /// Called after the first build and whenever the decision changes.
  final void Function(AccessDecision decision)? onDecisionChanged;

  /// Creates a schedule guard.
  const ScheduleGuard({
    super.key,
    required this.schedule,
    required this.builder,
    this.fallbackBuilder,
    this.checkInterval = const Duration(minutes: 1),
    this.useUtc = false,
    this.standardCronSemantics = false,
    this.invalidScheduleBuilder,
    this.onDecision,
    this.onDecisionChanged,
  });

  @override
  Widget build(BuildContext context) => _ScheduleGuardBody(config: this);
}

/// Holds the timer so the public widget can stay a [StatelessWidget].
class _ScheduleGuardBody extends StatefulWidget {
  final ScheduleGuard config;

  const _ScheduleGuardBody({required this.config});

  @override
  State<_ScheduleGuardBody> createState() => _ScheduleGuardState();
}

class _ScheduleGuardState extends State<_ScheduleGuardBody> {
  ScheduleGuard get config => widget.config;

  Timer? _timer;
  late bool _inSchedule;

  @override
  void initState() {
    super.initState();
    _inSchedule = _evaluate();
    _startTimer();
  }

  @override
  void didUpdateWidget(_ScheduleGuardBody oldBody) {
    super.didUpdateWidget(oldBody);
    final oldWidget = oldBody.config;
    if (oldWidget.schedule != config.schedule ||
        oldWidget.checkInterval != config.checkInterval ||
        oldWidget.useUtc != config.useUtc ||
        oldWidget.standardCronSemantics != config.standardCronSemantics) {
      _inSchedule = _evaluate();
      _startTimer();
    }
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  bool _evaluate() => GuardUtils.isInSchedule(
        config.schedule,
        useUtc: config.useUtc,
        standardSemantics: config.standardCronSemantics,
      );

  void _startTimer() {
    _timer?.cancel();
    _timer = null;
    if (!GuardUtils.isValidCron(config.schedule)) return;
    _timer = Timer.periodic(config.checkInterval, (_) {
      if (!mounted) return;
      setState(() => _inSchedule = _evaluate());
    });
  }

  @override
  Widget build(BuildContext context) {
    if (!GuardUtils.isValidCron(config.schedule)) {
      final error = GuardUtils.cronValidationError(config.schedule) ??
          'Unknown cron error';
      if (config.invalidScheduleBuilder != null) {
        return config.invalidScheduleBuilder!(context, error);
      }
      return Center(
        child: Text(
          'Invalid schedule format: $error',
          style: const TextStyle(
              color: Color(0xFFF44336), fontWeight: FontWeight.bold),
        ),
      );
    }

    final allowed = GuardConfig.isOverrideActive || _inSchedule;
    final decision = allowed
        ? AccessDecision.allow(source: 'ScheduleGuard')
        : AccessDecision.deny(
            failedCondition: true,
            reasonCode: 'schedule_guard_denied',
            source: 'ScheduleGuard',
          );
    GuardDiagnostics.logDecision('ScheduleGuard', decision);
    config.onDecision?.call(decision);

    return GuardShell.render(
      context: context,
      decision: decision,
      label: 'ScheduleGuard',
      content: () => config.builder(context),
      fallback: config.fallbackBuilder == null
          ? null
          : () => config.fallbackBuilder!(context),
      onDecisionChanged: config.onDecisionChanged,
    );
  }
}
