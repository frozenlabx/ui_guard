/// Decides whether a granted role or permission satisfies a required one.
///
/// The default, [GuardMatcher.exact], compares strings for equality, which is
/// how ui_guard has always behaved. Assign a different matcher to
/// `GuardConfig.matcher` to opt in to role hierarchies or permission
/// wildcards (see [HierarchicalGuardMatcher]).
abstract class GuardMatcher {
  /// Const constructor for subclasses.
  const GuardMatcher();

  /// Exact string matching (the default).
  static const GuardMatcher exact = _ExactGuardMatcher();

  /// Returns true if the [granted] roles satisfy the [required] role.
  bool matchesRole(Set<String> granted, String required);

  /// Returns true if the [granted] permissions satisfy the [required]
  /// permission.
  bool matchesPermission(Set<String> granted, String required);
}

class _ExactGuardMatcher extends GuardMatcher {
  const _ExactGuardMatcher();

  @override
  bool matchesRole(Set<String> granted, String required) =>
      granted.contains(required);

  @override
  bool matchesPermission(Set<String> granted, String required) =>
      granted.contains(required);
}

/// A [GuardMatcher] that supports role inheritance and permission wildcards.
///
/// ```dart
/// GuardConfig.matcher = HierarchicalGuardMatcher(
///   roleHierarchy: {
///     'admin': ['editor'],
///     'editor': ['viewer'],
///   },
/// );
/// // A user with 'admin' now satisfies 'editor' and 'viewer'.
/// // A user with 'posts:*' satisfies 'posts:edit' and 'posts:edit:own'.
/// // A user with '*' satisfies every permission.
/// ```
class HierarchicalGuardMatcher extends GuardMatcher {
  /// Maps a role to the roles it directly implies. Inheritance is transitive.
  final Map<String, List<String>> roleHierarchy;

  /// Whether permissions ending in `<separator>*` (or a lone `*`) act as
  /// wildcards.
  final bool permissionWildcards;

  /// Separator between permission segments. Defaults to `:`.
  final String separator;

  final Map<String, Set<String>> _impliedRoles;

  /// Creates a matcher with the given [roleHierarchy].
  HierarchicalGuardMatcher({
    this.roleHierarchy = const {},
    this.permissionWildcards = true,
    this.separator = ':',
  }) : _impliedRoles = _closure(roleHierarchy);

  static Map<String, Set<String>> _closure(
      Map<String, List<String>> hierarchy) {
    final result = <String, Set<String>>{};
    for (final role in hierarchy.keys) {
      final seen = <String>{};
      final stack = <String>[...hierarchy[role]!];
      while (stack.isNotEmpty) {
        final next = stack.removeLast();
        if (seen.add(next)) {
          stack.addAll(hierarchy[next] ?? const []);
        }
      }
      result[role] = seen;
    }
    return result;
  }

  @override
  bool matchesRole(Set<String> granted, String required) {
    if (granted.contains(required)) return true;
    for (final role in granted) {
      if (_impliedRoles[role]?.contains(required) ?? false) return true;
    }
    return false;
  }

  @override
  bool matchesPermission(Set<String> granted, String required) {
    if (granted.contains(required)) return true;
    if (!permissionWildcards) return false;
    final suffix = '$separator*';
    for (final permission in granted) {
      if (permission == '*') return true;
      if (permission.endsWith(suffix)) {
        final prefix = permission.substring(0, permission.length - 1);
        if (required.startsWith(prefix)) return true;
      }
    }
    return false;
  }
}
