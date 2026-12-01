import 'package:flutter/widgets.dart';

import '../core/guard.dart';

/// Provides a [Guard] to every guard widget below it.
///
/// Guards that are not given an explicit `guard:` look up the nearest
/// [GuardScope]. When the provided guard is a [Listenable] (such as
/// `GuardNotifier`), those widgets rebuild automatically when it changes, so
/// `rebuildListenable` is not needed.
///
/// ```dart
/// final guard = GuardNotifier()..setUserRoles(['admin']);
///
/// GuardScope(
///   guard: guard,
///   child: MaterialApp(
///     home: AccessGuard(
///       requiredRoles: const ['admin'],
///       builder: (_) => const Text('Admin'),
///     ),
///   ),
/// );
/// ```
class GuardScope extends InheritedNotifier<Listenable> {
  /// The guard provided to descendants.
  final Guard guard;

  /// Creates a scope that provides [guard] to [child].
  const GuardScope({
    super.key,
    required this.guard,
    required super.child,
  }) : super(notifier: guard is Listenable ? guard as Listenable : null);

  @override
  bool updateShouldNotify(GuardScope oldWidget) =>
      !identical(oldWidget.guard, guard) || super.updateShouldNotify(oldWidget);

  /// Default value of the `guard:` parameter on guard widgets. It means
  /// "use the nearest [GuardScope]". It is not a usable guard by itself.
  static const Guard inherit = _InheritedGuardMarker();

  /// Returns the guard from the nearest [GuardScope], or null if there is
  /// none. Registers [context] for rebuilds when the guard notifies.
  static Guard? maybeOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<GuardScope>()?.guard;

  /// Returns the guard from the nearest [GuardScope].
  ///
  /// Throws a [FlutterError] if there is no [GuardScope] above [context].
  static Guard of(BuildContext context) {
    final guard = maybeOf(context);
    if (guard == null) {
      throw FlutterError.fromParts([
        ErrorSummary('No guard found for ${context.widget.runtimeType}.'),
        ErrorDescription(
          'Guard widgets need either an explicit `guard:` argument or a '
          'GuardScope above them in the widget tree.',
        ),
        ErrorHint(
          'Wrap your app (or this subtree) in GuardScope(guard: ..., child: ...), '
          'or pass guard: to the widget.',
        ),
      ]);
    }
    return guard;
  }

  /// Resolves [guard]: returns it unchanged, or the scope's guard when it is
  /// [inherit].
  static Guard resolve(BuildContext context, Guard guard) =>
      identical(guard, inherit) ? of(context) : guard;
}

class _InheritedGuardMarker implements Guard {
  const _InheritedGuardMarker();

  Never _fail() => throw UnsupportedError(
        'GuardScope.inherit is a placeholder. Use GuardScope.of(context) '
        'to get the actual guard.',
      );

  @override
  List<String> get currentRoles => _fail();

  @override
  List<String> get currentPermissions => _fail();

  @override
  void setUserRoles(List<String> roles) => _fail();

  @override
  void setUserPermissions(List<String> permissions) => _fail();
}
