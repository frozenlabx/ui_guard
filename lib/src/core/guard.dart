/// A simple class to hold and manage user roles and permissions.
///
/// For UI that should rebuild automatically when roles change, use
/// `GuardNotifier` instead.
class Guard {
  List<String> _currentRoles = [];
  List<String> _currentPermissions = [];

  /// Set or update current user roles.
  ///
  /// Note: the list is stored by reference. Pass a copy if you keep mutating
  /// the original list afterwards. (Planned to copy automatically in 2.0.0.)
  void setUserRoles(List<String> roles) {
    _currentRoles = roles;
  }

  /// Set or update current user permissions.
  ///
  /// Note: the list is stored by reference, like [setUserRoles].
  void setUserPermissions(List<String> permissions) {
    _currentPermissions = permissions;
  }

  /// Get the current user roles.
  List<String> get currentRoles => List.unmodifiable(_currentRoles);

  /// Get the current user permissions.
  List<String> get currentPermissions => List.unmodifiable(_currentPermissions);
}
