import 'package:flutter/foundation.dart';

import 'access_decision.dart';
import 'device_type.dart';
import 'guard_matcher.dart';

/// Global configuration for ui_guard behavior.
class GuardConfig {
  /// If true, all access restrictions are bypassed for development/testing.
  /// This allows developers to test UI without worrying about role checks.
  /// Set to false in production builds.
  /// Default is false.
  /// This should be used with caution as it disables all role-based access checks.
  /// This is useful for development and testing purposes only.
  /// It should not be enabled in production environments.
  /// Example usage:
  /// ```dart
  /// GuardConfig.developerOverrideEnabled = true; // Enable for testing
  /// ```
  /// Make sure to set it back to false before deploying to production.
  ///
  /// Set [ignoreOverrideInRelease] to `true` to make release builds ignore
  /// this flag entirely.
  static bool developerOverrideEnabled = false;

  /// When `true`, [developerOverrideEnabled] has no effect in release builds,
  /// so a forgotten override can never open guarded UI in production.
  ///
  /// Defaults to `false` to keep 1.x behavior. Planned to default to `true`
  /// in 2.0.0.
  static bool ignoreOverrideInRelease = false;

  /// Treats the current build as a release build when evaluating
  /// [ignoreOverrideInRelease]. Only for tests.
  @visibleForTesting
  static bool debugSimulateReleaseMode = false;

  static bool _hasWarnedAboutOverride = false;

  /// Whether the developer override is currently in effect.
  ///
  /// All guards use this instead of reading [developerOverrideEnabled]
  /// directly. In debug builds, a one-time warning is printed the first time
  /// the override is used.
  static bool get isOverrideActive {
    if (!developerOverrideEnabled) return false;
    final isRelease = kReleaseMode || debugSimulateReleaseMode;
    if (isRelease && ignoreOverrideInRelease) return false;
    if (!kReleaseMode && !_hasWarnedAboutOverride) {
      _hasWarnedAboutOverride = true;
      debugPrint(
        '[ui_guard] WARNING: GuardConfig.developerOverrideEnabled is ON — '
        'every guard is bypassed. Turn it off before shipping, or set '
        'GuardConfig.ignoreOverrideInRelease = true.',
      );
    }
    return true;
  }

  /// Global default screen breakpoints used by [DeviceTypeGuard] and device evaluation.
  /// Defaults to `DeviceBreakpoints(mobileBreakpoint: 600.0, tabletBreakpoint: 1024.0)`.
  static DeviceBreakpoints deviceBreakpoints = const DeviceBreakpoints();

  /// How required roles and permissions are matched against the user's.
  ///
  /// Defaults to [GuardMatcher.exact] (plain string equality). Use
  /// [HierarchicalGuardMatcher] for role inheritance and permission
  /// wildcards.
  static GuardMatcher matcher = GuardMatcher.exact;

  /// Builds the message shown (as a tooltip and to screen readers) when a
  /// guard renders denied content with a `DenyBehavior` other than
  /// `DenyBehavior.fallback`, or when a `GuardedAction` is denied.
  ///
  /// When null (the default), no tooltip is shown and screen readers get
  /// [AccessDecision.explanation].
  static String Function(AccessDecision decision)? denialMessageBuilder;
}
