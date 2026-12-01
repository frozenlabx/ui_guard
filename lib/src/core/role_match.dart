/// How a list of required roles is matched against the user's roles.
enum RoleMatch {
  /// The user needs **at least one** of the required roles.
  any,

  /// The user needs **every** required role.
  all,
}
