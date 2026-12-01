# Changelog
## [1.3.0]

Fully backward compatible: existing code compiles and behaves the same.
Every new parameter is optional and defaults to the 1.2.0 behavior. CI now
verifies this against the latest pub.dev release with `dart_apitool`.

### Added
- `GuardInspector`: debug-only overlay that outlines every guard (green = allowed, red = denied), shows its `AccessDecision` on tap, and lets you switch roles/permissions live ("view as") or toggle the developer override. No-op in release builds.
- `GuardedAction` and `DenyBehavior` (`fallback`, `disable`, `lock`, `blur`): render denied UI as disabled, locked, or blurred instead of hiding it. Taps go to `onDenied` with the full `AccessDecision`. `deniedMessage` / `GuardConfig.denialMessageBuilder` add a tooltip and screen-reader text. Available on `AccessGuard`, `RoleBasedView`, `CombinedGuard`, and `PolicyGuard` (default stays `DenyBehavior.fallback`).
- `GuardScope`: provide a guard once; guards without `guard:` find it and rebuild automatically when it is a `GuardNotifier`.
- `RoleMatch` (`any` / `all`) via `roleMatch` on guards, `AccessPolicy`, and `GuardUtils.evaluate*`. Each widget keeps its previous default.
- `GuardConfig.matcher` with `HierarchicalGuardMatcher` for opt-in role inheritance (`admin` ⊇ `editor`) and permission wildcards (`posts:*`, `*`).
- Async permissions: `permissionFuture` / `permissionLoader` on `AsyncGuard`, the new `AsyncGuard.withGuard` constructor, `requiredPermissions` on `AsyncGuard.guard`, and `permissionFuture` on `GuardUtils.evaluateAsync` / `evaluateDetailedAsync`.
- `AsyncGuard.loaderKey` (reload only when the key changes) and `AsyncGuardController.refresh()`.
- `onDecisionChanged` on guards: called after the first build and only when the decision changes.
- `onDecision` on `ScheduleGuard` and `TimedAccessGuard`.
- `ScheduleGuard.standardCronSemantics` / `ScheduleParser.matches(standardSemantics:)` for Unix-style OR of day-of-month and day-of-week.
- `ScheduleGuard.invalidScheduleBuilder`, `TimedAccessGuard.inclusiveStart`.
- `DeviceTypeGuard.types(...)` constructor taking `List<DeviceType>`; debug warning for unrecognized device strings.
- `AccessDecision`: `source`, `explanation`, `copyWith`, value equality, and a readable `toString`.
- `GuardConfig.ignoreOverrideInRelease` (opt-in): make release builds ignore `developerOverrideEnabled`. A one-time debug warning is printed while the override is on.

### Fixed
- Cron day-of-week `7` (Sunday) never matched; ranges such as `1-7` and `5-7` now include Sunday.
- `ScheduleGuard` showed the fallback for one frame even when inside the schedule, and restarted its stream on every parent rebuild.
- `ScheduleGuard` and `TimedAccessGuard` now honor `GuardConfig.developerOverrideEnabled`, as documented.
- `GuardUtils.evaluateDetailedAsync` always denied when `requiredPermissions` was set (no way to supply permissions).
- `AsyncGuard.onError` was called on every rebuild after a failure; it now fires once per failed load.
- `TimedAccessGuard` docs contradicted each other about the start time; the window is `(start, end)` (use `inclusiveStart` for `[start, end)`).
- Removed a self-import of the package barrel inside the library.

### Changed (internal)
- Guards share one rendering path; role checks use sets instead of copying lists per lookup.
- `shedule_guard.dart` renamed to `schedule_guard.dart` (the old path still re-exports it).
- `public_member_api_docs` lint enabled; all public members documented.
- CI: format check, publish dry run, API-compatibility check, and a Flutter 3.10 job.

### Planned for 2.0.0 (breaking, not in this release)
- `GuardConfig.ignoreOverrideInRelease` defaults to `true`.
- Standard (OR) cron day semantics by default.
- `Guard.setUserRoles` / `setUserPermissions` copy their input.
- `AsyncGuard` stops reloading on new loader instances when no `loaderKey` is given.
- Invalid cron renders the fallback in release builds.
- `DeviceTypeGuard.allowedDevices` becomes `List<DeviceType>`.

---
## [1.2.0]

### Added
- `AsyncGuard`: Asynchronously load user roles (permission loading was added in 1.3.0) from remote APIs, secure storage, or authentication services (e.g., Firebase, Supabase).
- `DeviceTypeGuard`: Conditionally render UI based on device type (`mobile`, `tablet`, `desktop`, `web`) and platforms (`android`, `ios`, `macos`, `windows`, `linux`).
- `DeviceType` enum and `DeviceBreakpoints` with customizable screen width breakpoints.
- Programmatic async access evaluation methods: `GuardUtils.evaluateAsync` and `GuardUtils.evaluateDetailedAsync`.
- Added interactive `DeviceTypeGuardPage` and `AsyncGuardPage` in the example app.

### Improved
- Comprehensive unit and widget test coverage for async and responsive guards.
- Updated documentation and README widget recommendation table.

---
## [1.1.1]

### Improved
- README file improve

---
## [1.1.0]
### Added
- `GuardNotifier` for reactive access-control updates via `ChangeNotifier`.
- `AccessPolicy` and `PolicyGuard` for reusable named authorization rules.
- `AccessDecision` and decision callbacks for richer allow/deny diagnostics.
- `ScheduleParser` with advanced cron support (`*/step`, aliases like `MON`, and macros like `@daily`).
- GitHub Actions workflows for CI checks and automated pub.dev publishing.

### Improved
- `AccessGuard`, `RoleBasedView`, and `CombinedGuard` now support optional `rebuildListenable` and `onDecision` callbacks.
- `ScheduleGuard` now supports UTC evaluation and clearer cron validation messages.
- Added `RELEASING.md` checklist to streamline merge-to-pub.dev publishing.

---

## [1.0.4]
### Updated
- Upgraded `flutter_lints` to `^6.0.0` in both package and example project to keep lint rules current.

---

## [1.0.3]
### Added
- `TimedAccessGuard`: show or hide UI elements based on a configurable time window
- Supports automatic refresh with customizable check intervals
- Optional callback to get remaining time updates
- Useful for limited-time offers, maintenance messages, and beta access banners

### Improved
- Updated README with TimedAccessGuard usage examples and best practices

---

## [1.0.2]
### Added
- `CombinedGuard`: combine roles, permissions, and custom runtime conditions
- `GuardConfig.developerOverrideEnabled`: override all restrictions during development

### Improved
- Updated README with usage examples, GitHub badge, and contribution guidelines
- Added gallery and use-case section for better documentation

---

## [1.0.0]
### 🎉 Initial Release
- Role-based UI control for Flutter
- Includes:
  - `Guard`: manages current user roles
  - `AccessGuard`: guard entire screens/widgets by role
  - `RoleBasedView`: show/hide individual widgets
- Stateless, pure Dart implementation
- Example app included
