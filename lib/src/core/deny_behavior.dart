/// What a guard renders when access is denied.
enum DenyBehavior {
  /// Render the fallback (or nothing). This is the default and matches the
  /// behavior of every guard before `denyBehavior` existed.
  fallback,

  /// Render the protected content dimmed and non-interactive.
  disable,

  /// Like [disable], with a lock icon on top.
  lock,

  /// Render the protected content blurred, non-interactive, with a lock icon.
  /// Useful for "teaser" upsells.
  blur,
}
