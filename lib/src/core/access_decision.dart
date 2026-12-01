import 'package:flutter/foundation.dart';

/// Represents a detailed access-control decision.
///
/// Every guard can report the decision it made through its `onDecision`
/// callback, which makes it easy to log, debug, or explain why a piece of UI
/// was hidden.
@immutable
class AccessDecision {
  /// Whether access was granted.
  final bool allowed;

  /// Required roles the current user does not have.
  final List<String> missingRoles;

  /// Required permissions the current user does not have.
  final List<String> missingPermissions;

  /// Whether a custom condition (or a non role/permission rule such as a
  /// device, time, or async check) failed.
  final bool failedCondition;

  /// Machine-readable reason for the decision, such as a policy name or
  /// `access_guard_denied`.
  final String? reasonCode;

  /// The widget or policy that produced this decision, such as
  /// `AccessGuard` or `PolicyGuard(canEdit)`.
  ///
  /// Useful for logging and for the `GuardInspector` overlay.
  final String? source;

  /// Creates an access decision.
  const AccessDecision({
    required this.allowed,
    this.missingRoles = const [],
    this.missingPermissions = const [],
    this.failedCondition = false,
    this.reasonCode,
    this.source,
  });

  /// Creates a decision that grants access.
  factory AccessDecision.allow({String? source}) => source == null
      ? const AccessDecision(allowed: true)
      : AccessDecision(allowed: true, source: source);

  /// Creates a decision that denies access, with the reasons for denial.
  factory AccessDecision.deny({
    List<String> missingRoles = const [],
    List<String> missingPermissions = const [],
    bool failedCondition = false,
    String? reasonCode,
    String? source,
  }) {
    return AccessDecision(
      allowed: false,
      missingRoles: missingRoles,
      missingPermissions: missingPermissions,
      failedCondition: failedCondition,
      reasonCode: reasonCode,
      source: source,
    );
  }

  /// Returns a copy of this decision with the given fields replaced.
  AccessDecision copyWith({
    bool? allowed,
    List<String>? missingRoles,
    List<String>? missingPermissions,
    bool? failedCondition,
    String? reasonCode,
    String? source,
  }) {
    return AccessDecision(
      allowed: allowed ?? this.allowed,
      missingRoles: missingRoles ?? this.missingRoles,
      missingPermissions: missingPermissions ?? this.missingPermissions,
      failedCondition: failedCondition ?? this.failedCondition,
      reasonCode: reasonCode ?? this.reasonCode,
      source: source ?? this.source,
    );
  }

  /// A short, human-readable explanation of why access was denied.
  ///
  /// Returns an empty string when access is [allowed]. Apps that need
  /// localized or product-specific wording should use
  /// `GuardConfig.denialMessageBuilder` instead.
  String get explanation {
    if (allowed) return '';
    final parts = <String>[];
    if (missingRoles.isNotEmpty) {
      parts.add('Requires role: ${missingRoles.join(', ')}');
    }
    if (missingPermissions.isNotEmpty) {
      parts.add('Requires permission: ${missingPermissions.join(', ')}');
    }
    if (failedCondition) {
      parts.add('Condition not met');
    }
    if (parts.isEmpty) parts.add('Access denied');
    return parts.join(' · ');
  }

  @override
  bool operator ==(Object other) =>
      identical(this, other) ||
      other is AccessDecision &&
          other.allowed == allowed &&
          listEquals(other.missingRoles, missingRoles) &&
          listEquals(other.missingPermissions, missingPermissions) &&
          other.failedCondition == failedCondition &&
          other.reasonCode == reasonCode &&
          other.source == source;

  @override
  int get hashCode => Object.hash(
        allowed,
        Object.hashAll(missingRoles),
        Object.hashAll(missingPermissions),
        failedCondition,
        reasonCode,
        source,
      );

  @override
  String toString() {
    final details = <String>[
      'allowed: $allowed',
      if (missingRoles.isNotEmpty) 'missingRoles: $missingRoles',
      if (missingPermissions.isNotEmpty)
        'missingPermissions: $missingPermissions',
      if (failedCondition) 'failedCondition: true',
      if (reasonCode != null) 'reasonCode: $reasonCode',
      if (source != null) 'source: $source',
    ];
    return 'AccessDecision(${details.join(', ')})';
  }
}
