import 'guard_config.dart';

/// A utility class for evaluating role-based access rules.
///
/// Matching goes through [GuardConfig.matcher], which defaults to exact
/// string comparison.
class RoleGuard {
  /// Returns true if the user has **at least one** of the required roles.
  static bool hasAnyRole(List<String> userRoles, List<String> requiredRoles) {
    // If developer override is enabled, skip role checks. for development/testing.
    if (GuardConfig.isOverrideActive) return true;
    final granted = userRoles.toSet();
    final matcher = GuardConfig.matcher;
    return requiredRoles.any((role) => matcher.matchesRole(granted, role));
  }

  /// Returns true only if the user has **all** of the required roles.
  static bool hasAllRoles(List<String> userRoles, List<String> requiredRoles) {
    // If developer override is enabled, skip role checks. for development/testing.
    if (GuardConfig.isOverrideActive) return true;
    final granted = userRoles.toSet();
    final matcher = GuardConfig.matcher;
    return requiredRoles.every((role) => matcher.matchesRole(granted, role));
  }
}
