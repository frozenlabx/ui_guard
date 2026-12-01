/// Declarative role, permission, policy, device, time, and schedule-based
/// access control for Flutter UIs.
library;

export 'src/widgets/role_based_view.dart';
export 'src/widgets/access_guard.dart';
export 'src/widgets/guard_listenable_builder.dart';
export 'src/widgets/policy_guard.dart';
export 'src/core/role_guard.dart';
export 'src/core/guard.dart';
export 'src/core/guard_notifier.dart';
export 'src/core/guard_config.dart';
export 'src/widgets/combined_guard.dart';
export 'src/core/guard_utils.dart';
export 'src/core/access_decision.dart';
export 'src/core/access_policy.dart';
export 'src/core/guard_diagnostics.dart';
export 'src/core/schedule_parser.dart';
export 'src/widgets/time_access_guard.dart';
export 'src/widgets/schedule_guard.dart';
export 'src/core/device_type.dart';
export 'src/widgets/device_type_guard.dart';
export 'src/widgets/async_guard.dart';

// Added in 1.3.0.
export 'src/core/deny_behavior.dart';
export 'src/core/guard_matcher.dart';
export 'src/core/role_match.dart';
export 'src/widgets/guard_scope.dart';
export 'src/widgets/guarded_action.dart';
export 'src/widgets/guard_inspector.dart' show GuardInspector;
