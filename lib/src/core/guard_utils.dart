import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import 'access_decision.dart';
import 'access_policy.dart';
import 'device_type.dart';
import 'guard.dart';
import 'guard_config.dart';
import 'guard_diagnostics.dart';
import 'role_guard.dart';
import 'role_match.dart';
import 'schedule_parser.dart';

/// A utility class for evaluating complex access control logic
/// using roles, permissions, and custom conditions.
class GuardUtils {
  /// Returns true if [guard] satisfies the required roles, permissions,
  /// and [condition]. See [evaluateDetailed] for the reasons behind a denial.
  static bool evaluate({
    required Guard guard,
    List<String> requiredRoles = const [],
    List<String> requiredPermissions = const [],
    bool Function()? condition,
    RoleMatch roleMatch = RoleMatch.all,
  }) {
    return evaluateDetailed(
      guard: guard,
      requiredRoles: requiredRoles,
      requiredPermissions: requiredPermissions,
      condition: condition,
      roleMatch: roleMatch,
    ).allowed;
  }

  /// Detailed evaluation with denial reasons.
  ///
  /// Roles are matched according to [roleMatch] (all of them by default).
  /// Permissions must all be present. An empty requirement list always
  /// passes.
  static AccessDecision evaluateDetailed({
    required Guard guard,
    List<String> requiredRoles = const [],
    List<String> requiredPermissions = const [],
    bool Function()? condition,
    String? policyName,
    RoleMatch roleMatch = RoleMatch.all,
    String? source,
  }) {
    if (GuardConfig.isOverrideActive) {
      return AccessDecision.allow(source: source);
    }

    final matcher = GuardConfig.matcher;
    final grantedRoles = guard.currentRoles.toSet();
    final grantedPermissions = guard.currentPermissions.toSet();

    var missingRoles = requiredRoles
        .where((role) => !matcher.matchesRole(grantedRoles, role))
        .toList(growable: false);
    if (roleMatch == RoleMatch.any &&
        missingRoles.length < requiredRoles.length) {
      // At least one required role is present.
      missingRoles = const <String>[];
    }

    final missingPermissions = requiredPermissions
        .where((permission) =>
            !matcher.matchesPermission(grantedPermissions, permission))
        .toList(growable: false);

    final failedCondition = condition != null && !condition();
    final allowed =
        missingRoles.isEmpty && missingPermissions.isEmpty && !failedCondition;

    final decision = allowed
        ? AccessDecision.allow(source: source)
        : AccessDecision.deny(
            missingRoles: missingRoles,
            missingPermissions: missingPermissions,
            failedCondition: failedCondition,
            reasonCode: policyName,
            source: source,
          );

    GuardDiagnostics.logDecision(
        policyName ?? source ?? 'GuardUtils.evaluateDetailed', decision);
    return decision;
  }

  /// Asynchronously evaluates access using a [roleFuture].
  ///
  /// Pass [permissionFuture] when [requiredPermissions] is not empty;
  /// without it the user is treated as having no permissions.
  static Future<bool> evaluateAsync({
    required Future<List<String>> roleFuture,
    List<String> requiredRoles = const [],
    List<String> requiredPermissions = const [],
    bool Function()? condition,
    Future<List<String>>? permissionFuture,
  }) async {
    final decision = await evaluateDetailedAsync(
      roleFuture: roleFuture,
      requiredRoles: requiredRoles,
      requiredPermissions: requiredPermissions,
      condition: condition,
      permissionFuture: permissionFuture,
    );
    return decision.allowed;
  }

  /// Asynchronously evaluates detailed access using a [roleFuture].
  ///
  /// Pass [permissionFuture] when [requiredPermissions] is not empty;
  /// without it the user is treated as having no permissions. If either
  /// future fails, access is denied with `failedCondition: true`.
  static Future<AccessDecision> evaluateDetailedAsync({
    required Future<List<String>> roleFuture,
    List<String> requiredRoles = const [],
    List<String> requiredPermissions = const [],
    bool Function()? condition,
    String? policyName,
    Future<List<String>>? permissionFuture,
  }) async {
    if (GuardConfig.isOverrideActive) {
      return AccessDecision.allow();
    }

    try {
      final roles = await roleFuture;
      final permissions =
          permissionFuture == null ? const <String>[] : await permissionFuture;
      final guard = Guard()
        ..setUserRoles(roles)
        ..setUserPermissions(permissions);
      return evaluateDetailed(
        guard: guard,
        requiredRoles: requiredRoles,
        requiredPermissions: requiredPermissions,
        condition: condition,
        policyName: policyName,
      );
    } catch (_) {
      final decision = AccessDecision.deny(
        failedCondition: true,
        reasonCode: policyName ?? 'async_evaluation_error',
      );
      GuardDiagnostics.logDecision(
        policyName ?? 'GuardUtils.evaluateDetailedAsync',
        decision,
      );
      return decision;
    }
  }

  /// Returns true if [guard] satisfies [policy].
  static bool evaluatePolicy(
      {required Guard guard, required AccessPolicy policy}) {
    return evaluatePolicyDetailed(guard: guard, policy: policy).allowed;
  }

  /// Evaluates [policy] against [guard] and returns the full decision.
  static AccessDecision evaluatePolicyDetailed({
    required Guard guard,
    required AccessPolicy policy,
    String? source,
  }) {
    return evaluateDetailed(
      guard: guard,
      requiredRoles: policy.requiredRoles,
      requiredPermissions: policy.requiredPermissions,
      condition:
          policy.condition == null ? null : () => policy.condition!(guard),
      policyName: policy.name,
      roleMatch: policy.roleMatch,
      source: source,
    );
  }

  /// Check if user has all of the given roles.
  static bool hasAllRoles(Guard guard, List<String> roles) {
    if (GuardConfig.isOverrideActive) return true;
    return RoleGuard.hasAllRoles(guard.currentRoles, roles);
  }

  /// Check if user has any of the given roles.
  static bool hasAnyRole(Guard guard, List<String> roles) {
    if (GuardConfig.isOverrideActive) return true;
    return RoleGuard.hasAnyRole(guard.currentRoles, roles);
  }

  /// Check if user has all of the given permissions.
  static bool hasAllPermissions(Guard guard, List<String> permissions) {
    if (GuardConfig.isOverrideActive) return true;
    final granted = guard.currentPermissions.toSet();
    return permissions
        .every((p) => GuardConfig.matcher.matchesPermission(granted, p));
  }

  /// Check if user has any of the given permissions.
  static bool hasAnyPermission(Guard guard, List<String> permissions) {
    if (GuardConfig.isOverrideActive) return true;
    final granted = guard.currentPermissions.toSet();
    return permissions
        .any((p) => GuardConfig.matcher.matchesPermission(granted, p));
  }

  /// Returns true if the current time is within the given [start] and [end] window.
  ///
  /// The window is `(start, end)`: both ends are exclusive unless
  /// [inclusiveStart] is true, which makes it `[start, end)`.
  static bool isInTimeRange(
    DateTime start,
    DateTime end, {
    DateTime? now,
    bool inclusiveStart = false,
  }) {
    final current = now ?? DateTime.now();
    final afterStart =
        inclusiveStart ? !current.isBefore(start) : current.isAfter(start);
    return afterStart && current.isBefore(end);
  }

  /// Emits whether now is inside `(start, end)` immediately and then every
  /// [interval].
  static Stream<bool> timeWindowStream(
    DateTime start,
    DateTime end,
    Duration interval,
  ) async* {
    while (true) {
      yield isInTimeRange(start, end);
      await Future.delayed(interval);
    }
  }

  /// Time remaining until [end], or [Duration.zero] if it has passed.
  static Duration timeLeft(DateTime end, {DateTime? now}) {
    final current = now ?? DateTime.now();
    return current.isBefore(end) ? end.difference(current) : Duration.zero;
  }

  /// Time remaining until [start], or [Duration.zero] if it has passed.
  static Duration timeUntilStart(DateTime start, {DateTime? now}) {
    final current = now ?? DateTime.now();
    return current.isBefore(start) ? start.difference(current) : Duration.zero;
  }

  /// Emits the current time immediately and then every [interval].
  static Stream<DateTime> periodicTimeStream({
    Duration interval = const Duration(seconds: 1),
  }) async* {
    yield DateTime.now();
    await for (final _ in Stream.periodic(interval)) {
      yield DateTime.now();
    }
  }

  /// Checks if [now] matches cron [schedule] with optional UTC matching.
  ///
  /// See [ScheduleParser.matches] for [standardSemantics].
  static bool isInSchedule(
    String schedule, {
    DateTime? now,
    bool useUtc = false,
    bool standardSemantics = false,
  }) {
    try {
      final current = now ?? (useUtc ? DateTime.now().toUtc() : DateTime.now());
      return ScheduleParser.matches(
        schedule,
        current,
        standardSemantics: standardSemantics,
      );
    } catch (_) {
      return false;
    }
  }

  /// Emits whether now matches [schedule] immediately and then every
  /// [interval].
  static Stream<bool> scheduleStream(
    String schedule,
    Duration interval, {
    bool useUtc = false,
    bool standardSemantics = false,
  }) async* {
    yield isInSchedule(schedule,
        useUtc: useUtc, standardSemantics: standardSemantics);
    await for (final _ in Stream.periodic(interval)) {
      yield isInSchedule(schedule,
          useUtc: useUtc, standardSemantics: standardSemantics);
    }
  }

  /// Returns true if [cron] is a valid cron expression.
  static bool isValidCron(String cron) => ScheduleParser.validate(cron).isValid;

  /// Returns why [cron] is invalid, or null if it is valid.
  static String? cronValidationError(String cron) =>
      ScheduleParser.validate(cron).error;

  /// Returns the set of active [DeviceType]s for the given [context].
  ///
  /// This includes:
  /// - Screen size category: [DeviceType.mobile], [DeviceType.tablet], or [DeviceType.desktop]
  ///   based on screen width and [breakpoints].
  /// - [DeviceType.web] if running on Flutter Web.
  /// - Platform device type ([DeviceType.android], [DeviceType.ios], [DeviceType.macos],
  ///   [DeviceType.windows], [DeviceType.linux], [DeviceType.fuchsia]) if not on Web.
  static Set<DeviceType> currentDeviceTypes(
    BuildContext context, {
    DeviceBreakpoints? breakpoints,
  }) {
    final bp = breakpoints ?? GuardConfig.deviceBreakpoints;
    final types = <DeviceType>{};

    if (kIsWeb) {
      types.add(DeviceType.web);
    } else {
      switch (defaultTargetPlatform) {
        case TargetPlatform.android:
          types.add(DeviceType.android);
          break;
        case TargetPlatform.iOS:
          types.add(DeviceType.ios);
          break;
        case TargetPlatform.macOS:
          types.add(DeviceType.macos);
          break;
        case TargetPlatform.windows:
          types.add(DeviceType.windows);
          break;
        case TargetPlatform.linux:
          types.add(DeviceType.linux);
          break;
        case TargetPlatform.fuchsia:
          types.add(DeviceType.fuchsia);
          break;
      }
    }

    double? width = MediaQuery.maybeSizeOf(context)?.width;
    if (width == null) {
      final view = View.maybeOf(context);
      if (view != null && view.devicePixelRatio > 0) {
        width = view.physicalSize.width / view.devicePixelRatio;
      }
    }

    if (width != null && width > 0) {
      types.add(DeviceType.fromWidth(width, breakpoints: bp));
    } else {
      types.add(DeviceType.mobile);
    }

    return types;
  }

  /// Returns the primary screen [DeviceType] for the given [context] based on [breakpoints].
  static DeviceType currentDeviceType(
    BuildContext context, {
    DeviceBreakpoints? breakpoints,
  }) {
    final bp = breakpoints ?? GuardConfig.deviceBreakpoints;
    double? width = MediaQuery.maybeSizeOf(context)?.width;
    if (width == null) {
      final view = View.maybeOf(context);
      if (view != null && view.devicePixelRatio > 0) {
        width = view.physicalSize.width / view.devicePixelRatio;
      }
    }

    if (width != null && width > 0) {
      return DeviceType.fromWidth(width, breakpoints: bp);
    }
    if (kIsWeb) return DeviceType.web;
    return DeviceType.mobile;
  }

  /// Evaluates whether the current environment matches any of the [allowedDevices].
  ///
  /// [allowedDevices] may contain [DeviceType] instances or [String]s ('mobile', 'tablet', 'desktop', 'web', etc.).
  static bool isDeviceAllowed({
    required BuildContext context,
    required List<dynamic> allowedDevices,
    DeviceBreakpoints? breakpoints,
    DeviceType? currentDevice,
    Set<DeviceType>? currentDevices,
    bool Function(Set<DeviceType> currentTypes, List<DeviceType> allowedTypes)?
        deviceEvaluator,
  }) {
    if (GuardConfig.isOverrideActive) return true;
    if (allowedDevices.isEmpty) return false;

    final Set<DeviceType> activeTypes;
    if (currentDevices != null) {
      activeTypes = currentDevices;
    } else if (currentDevice != null) {
      activeTypes = {currentDevice};
    } else {
      activeTypes = currentDeviceTypes(context, breakpoints: breakpoints);
    }

    final allowedTypes = allowedDevices
        .map(DeviceType.from)
        .whereType<DeviceType>()
        .toList(growable: false);

    if (deviceEvaluator != null) {
      return deviceEvaluator(activeTypes, allowedTypes);
    }

    return activeTypes.any(allowedTypes.contains);
  }

  /// Detailed evaluation for device-based access control with [AccessDecision].
  static AccessDecision isDeviceAllowedDetailed({
    required BuildContext context,
    required List<dynamic> allowedDevices,
    DeviceBreakpoints? breakpoints,
    DeviceType? currentDevice,
    Set<DeviceType>? currentDevices,
    bool Function(Set<DeviceType> currentTypes, List<DeviceType> allowedTypes)?
        deviceEvaluator,
  }) {
    if (GuardConfig.isOverrideActive) {
      final decision = AccessDecision.allow(source: 'DeviceTypeGuard');
      GuardDiagnostics.logDecision('DeviceTypeGuard', decision);
      return decision;
    }

    final allowed = isDeviceAllowed(
      context: context,
      allowedDevices: allowedDevices,
      breakpoints: breakpoints,
      currentDevice: currentDevice,
      currentDevices: currentDevices,
      deviceEvaluator: deviceEvaluator,
    );

    final decision = allowed
        ? AccessDecision.allow(source: 'DeviceTypeGuard')
        : AccessDecision.deny(
            failedCondition: true,
            reasonCode: 'device_type_guard_denied',
            source: 'DeviceTypeGuard',
          );

    GuardDiagnostics.logDecision('DeviceTypeGuard', decision);
    return decision;
  }

  /// Checks if a single [currentDevice] is contained within [allowedDevices].
  static bool isDeviceTypeAllowed({
    required DeviceType currentDevice,
    required List<dynamic> allowedDevices,
  }) {
    if (GuardConfig.isOverrideActive) return true;
    final allowedTypes =
        allowedDevices.map(DeviceType.from).whereType<DeviceType>().toSet();
    return allowedTypes.contains(currentDevice);
  }
}
