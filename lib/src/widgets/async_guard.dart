// Needed for CircularProgressIndicator.adaptive.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/guard.dart';
import '../core/guard_utils.dart';
import 'access_guard.dart';

/// Signature for a builder that receives loaded user roles.
typedef AsyncRoleBuilder = Widget Function(
  BuildContext context,
  List<String> roles,
);

/// Signature for a builder that receives a [Guard] holding the loaded roles
/// and permissions. Used by [AsyncGuard.withGuard].
typedef AsyncGuardBuilder = Widget Function(
  BuildContext context,
  Guard guard,
);

/// Lets you reload an [AsyncGuard] on demand, for example after sign-in or
/// from a "Retry" button.
///
/// ```dart
/// final controller = AsyncGuardController();
/// AsyncGuard(controller: controller, roleLoader: fetchRoles, ...);
/// controller.refresh(); // calls fetchRoles again
/// ```
class AsyncGuardController extends ChangeNotifier {
  /// Re-runs the loaders of every [AsyncGuard] using this controller. The
  /// guard shows its loading state (or `initialRoles`) until they finish.
  void refresh() => notifyListeners();
}

/// A widget that asynchronously loads user roles (e.g. from secure storage,
/// remote API, or auth services) and renders child guards once resolved.
///
/// ### Example (Issue #5 Planned API):
/// ```dart
/// AsyncGuard(
///   roleFuture: loadUserRolesFromServer(),
///   builder: (context, roles) => AccessGuard(
///     guard: Guard()..setUserRoles(roles),
///     requiredRoles: ['admin'],
///     builder: (_) => const Text("Admin Dashboard"),
///   ),
/// );
/// ```
///
/// Or using the convenience constructor [AsyncGuard.guard]:
/// ```dart
/// AsyncGuard.guard(
///   roleFuture: loadUserRolesFromServer(),
///   requiredRoles: ['admin'],
///   builder: (_) => const Text("Admin Dashboard"),
///   fallbackBuilder: (_) => const Text("Access Denied"),
/// );
/// ```
///
/// To load permissions too, use [AsyncGuard.withGuard] (or pass
/// `requiredPermissions` to [AsyncGuard.guard]).
///
/// ### Avoiding repeated loads
/// Without a [loaderKey], a new [roleFuture] or [roleLoader] instance starts
/// a new load. An inline closure (`roleLoader: () => api.roles()`) is a new
/// instance on every parent rebuild, so it reloads every time. Pass a
/// [loaderKey] (for example the user id) to reload only when the key changes.
class AsyncGuard extends StatefulWidget {
  /// The future that delivers user roles.
  final Future<List<String>>? roleFuture;

  /// A function that returns a future for user roles.
  ///
  /// Preferred when instantiating directly in `build` methods. Combine with
  /// [loaderKey] to avoid re-running it on parent rebuilds.
  final Future<List<String>> Function()? roleLoader;

  /// Builder invoked once roles are successfully resolved.
  final AsyncRoleBuilder builder;

  /// Optional widget builder shown while waiting for roles to load.
  final WidgetBuilder? loadingBuilder;

  /// Optional widget shown while waiting for roles to load.
  final Widget? loading;

  /// Optional builder shown if [roleFuture] / [roleLoader] throws an error.
  final Widget Function(
    BuildContext context,
    Object error,
    StackTrace? stackTrace,
  )? errorBuilder;

  /// Optional widget shown if [roleFuture] / [roleLoader] throws an error.
  final Widget? error;

  /// Optional callback invoked once when loading fails with an error.
  final void Function(Object error, StackTrace? stackTrace)? onError;

  /// Optional callback invoked when roles are successfully loaded.
  final void Function(List<String> roles)? onLoaded;

  /// Initial roles used before the future completes.
  final List<String>? initialRoles;

  /// The future that delivers user permissions.
  final Future<List<String>>? permissionFuture;

  /// A function that returns a future for user permissions.
  final Future<List<String>> Function()? permissionLoader;

  /// When non-null, loads start only on first build, when this key changes,
  /// or on [AsyncGuardController.refresh]. New future or loader instances
  /// with the same key are ignored.
  final Object? loaderKey;

  /// Optional controller for reloading on demand.
  final AsyncGuardController? controller;

  /// Builder that receives a [Guard] with the loaded roles and permissions.
  /// Set by [AsyncGuard.withGuard] (and by [AsyncGuard.guard] when
  /// `requiredPermissions` is not empty); takes precedence over [builder].
  final AsyncGuardBuilder? guardBuilder;

  /// Creates an async guard whose [builder] receives the loaded roles.
  const AsyncGuard({
    super.key,
    this.roleFuture,
    this.roleLoader,
    required this.builder,
    this.loadingBuilder,
    this.loading,
    this.errorBuilder,
    this.error,
    this.onError,
    this.onLoaded,
    this.initialRoles,
    this.permissionFuture,
    this.permissionLoader,
    this.loaderKey,
    this.controller,
  })  : guardBuilder = null,
        assert(
          roleFuture != null || roleLoader != null,
          'Either roleFuture or roleLoader must be provided to AsyncGuard.',
        );

  /// Convenience constructor that automatically gates content using [AccessGuard].
  ///
  /// The user needs any one of [requiredRoles]. When [requiredPermissions]
  /// is not empty, the user must also have all of them; load them with
  /// [permissionFuture] or [permissionLoader].
  AsyncGuard.guard({
    super.key,
    this.roleFuture,
    this.roleLoader,
    required List<String> requiredRoles,
    required WidgetBuilder builder,
    WidgetBuilder? fallbackBuilder,
    this.loadingBuilder,
    this.loading,
    this.errorBuilder,
    this.error,
    this.onError,
    this.onLoaded,
    this.initialRoles,
    List<String> requiredPermissions = const [],
    this.permissionFuture,
    this.permissionLoader,
    this.loaderKey,
    this.controller,
  })  : builder = ((context, roles) => AccessGuard(
              guard: Guard()..setUserRoles(roles),
              requiredRoles: requiredRoles,
              builder: builder,
              fallbackBuilder: fallbackBuilder,
            )),
        guardBuilder = requiredPermissions.isEmpty
            ? null
            : ((context, guard) => AccessGuard(
                  guard: guard,
                  requiredRoles: requiredRoles,
                  builder: (context) =>
                      GuardUtils.hasAllPermissions(guard, requiredPermissions)
                          ? builder(context)
                          : (fallbackBuilder?.call(context) ??
                              const SizedBox.shrink()),
                  fallbackBuilder: fallbackBuilder,
                )),
        assert(
          roleFuture != null || roleLoader != null,
          'Either roleFuture or roleLoader must be provided to AsyncGuard.',
        );

  /// Creates an async guard whose [builder] receives a [Guard] holding the
  /// loaded roles and permissions, ready to pass to any guard widget.
  ///
  /// ```dart
  /// AsyncGuard.withGuard(
  ///   roleLoader: api.fetchRoles,
  ///   permissionLoader: api.fetchPermissions,
  ///   loaderKey: userId,
  ///   builder: (context, guard) => CombinedGuard(
  ///     guard: guard,
  ///     requiredPermissions: const ['billing:write'],
  ///     builder: (_) => const BillingPage(),
  ///   ),
  /// );
  /// ```
  const AsyncGuard.withGuard({
    super.key,
    this.roleFuture,
    this.roleLoader,
    this.permissionFuture,
    this.permissionLoader,
    required AsyncGuardBuilder builder,
    this.loadingBuilder,
    this.loading,
    this.errorBuilder,
    this.error,
    this.onError,
    this.onLoaded,
    this.initialRoles,
    this.loaderKey,
    this.controller,
  })  : builder = _unusedRoleBuilder,
        guardBuilder = builder,
        assert(
          roleFuture != null || roleLoader != null,
          'Either roleFuture or roleLoader must be provided to AsyncGuard.',
        );

  static Widget _unusedRoleBuilder(BuildContext context, List<String> roles) =>
      const SizedBox.shrink();

  @override
  State<AsyncGuard> createState() => _AsyncGuardState();
}

class _Loaded {
  final List<String> roles;
  final List<String> permissions;

  const _Loaded(this.roles, this.permissions);
}

class _AsyncGuardState extends State<AsyncGuard> {
  late Future<List<String>> _future;
  Future<_Loaded>? _combinedFuture;
  bool _hasNotifiedSuccess = false;
  bool _hasNotifiedError = false;

  /// Incremented by key changes and refreshes. While 0, the FutureBuilder
  /// has no key, exactly as in 1.2.0.
  int _generation = 0;

  @override
  void initState() {
    super.initState();
    widget.controller?.addListener(_handleRefresh);
    _initFuture();
  }

  @override
  void dispose() {
    widget.controller?.removeListener(_handleRefresh);
    super.dispose();
  }

  void _handleRefresh() {
    setState(() {
      _generation++;
      _initFuture();
    });
  }

  void _initFuture() {
    _hasNotifiedSuccess = false;
    _hasNotifiedError = false;
    if (widget.roleLoader != null) {
      _future = widget.roleLoader!();
    } else {
      _future = widget.roleFuture!;
    }

    final permissions =
        widget.permissionLoader?.call() ?? widget.permissionFuture;
    _combinedFuture = permissions == null
        ? null
        : Future.wait([_future, permissions])
            .then((results) => _Loaded(results[0], results[1]));
  }

  @override
  void didUpdateWidget(AsyncGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.controller != oldWidget.controller) {
      oldWidget.controller?.removeListener(_handleRefresh);
      widget.controller?.addListener(_handleRefresh);
    }

    if (widget.loaderKey != null || oldWidget.loaderKey != null) {
      if (widget.loaderKey != oldWidget.loaderKey) {
        setState(() {
          _generation++;
          _initFuture();
        });
      }
      return;
    }

    if ((widget.roleFuture != null &&
            widget.roleFuture != oldWidget.roleFuture) ||
        (widget.roleLoader != null &&
            widget.roleLoader != oldWidget.roleLoader) ||
        (widget.permissionFuture != null &&
            widget.permissionFuture != oldWidget.permissionFuture) ||
        (widget.permissionLoader != null &&
            widget.permissionLoader != oldWidget.permissionLoader)) {
      setState(() {
        _initFuture();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final key = _generation == 0 ? null : ValueKey<int>(_generation);
    final combined = _combinedFuture;

    if (combined == null) {
      return FutureBuilder<List<String>>(
        key: key,
        future: _future,
        initialData: widget.initialRoles,
        builder: (context, snapshot) => _buildSnapshot(
          context,
          snapshot.connectionState,
          snapshot.hasError ? snapshot.error : null,
          snapshot.stackTrace,
          snapshot.hasData,
          snapshot.data,
          const <String>[],
        ),
      );
    }

    return FutureBuilder<_Loaded>(
      key: key,
      future: combined,
      initialData: widget.initialRoles == null
          ? null
          : _Loaded(widget.initialRoles!, const <String>[]),
      builder: (context, snapshot) => _buildSnapshot(
        context,
        snapshot.connectionState,
        snapshot.hasError ? snapshot.error : null,
        snapshot.stackTrace,
        snapshot.hasData,
        snapshot.data?.roles,
        snapshot.data?.permissions ?? const <String>[],
      ),
    );
  }

  Widget _buildSnapshot(
    BuildContext context,
    ConnectionState connectionState,
    Object? error,
    StackTrace? stackTrace,
    bool hasData,
    List<String>? data,
    List<String> permissions,
  ) {
    if (error != null) {
      if (!_hasNotifiedError) {
        _hasNotifiedError = true;
        widget.onError?.call(error, stackTrace);
      }

      if (widget.errorBuilder != null) {
        return widget.errorBuilder!(context, error, stackTrace);
      }
      if (widget.error != null) {
        return widget.error!;
      }
      return const SizedBox.shrink();
    }

    if (connectionState == ConnectionState.waiting && !hasData) {
      if (widget.loadingBuilder != null) {
        return widget.loadingBuilder!(context);
      }
      if (widget.loading != null) {
        return widget.loading!;
      }
      return const Center(child: CircularProgressIndicator.adaptive());
    }

    final roles = data ?? const <String>[];
    if (connectionState == ConnectionState.done && !_hasNotifiedSuccess) {
      _hasNotifiedSuccess = true;
      if (widget.onLoaded != null) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            widget.onLoaded!(roles);
          }
        });
      }
    }

    final guardBuilder = widget.guardBuilder;
    if (guardBuilder != null) {
      final guard = Guard()
        ..setUserRoles(roles)
        ..setUserPermissions(permissions);
      return guardBuilder(context, guard);
    }
    return widget.builder(context, roles);
  }
}
