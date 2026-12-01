import 'guard.dart';
import 'role_match.dart';

/// Reusable, named authorization rule.
///
/// ```dart
/// const canEditTeam = AccessPolicy(
///   name: 'can_edit_team',
///   requiredRoles: ['admin'],
///   requiredPermissions: ['edit_team'],
/// );
/// ```
class AccessPolicy {
  /// Optional name, reported as `AccessDecision.reasonCode`.
  final String? name;

  /// Roles the user must have (see [roleMatch]).
  final List<String> requiredRoles;

  /// Permissions the user must **all** have.
  final List<String> requiredPermissions;

  /// Optional extra rule evaluated against the guard.
  final bool Function(Guard guard)? condition;

  /// How [requiredRoles] are matched. Defaults to [RoleMatch.all].
  final RoleMatch roleMatch;

  /// Creates a reusable policy.
  const AccessPolicy({
    this.name,
    this.requiredRoles = const [],
    this.requiredPermissions = const [],
    this.condition,
    this.roleMatch = RoleMatch.all,
  });
}
