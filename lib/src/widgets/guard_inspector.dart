import 'package:flutter/foundation.dart';
// Uses Material widgets for the debug panel and details dialog.
// ignore: deprecated_member_use
import 'package:flutter/material.dart';

import '../core/access_decision.dart';
import '../core/guard.dart';
import '../core/guard_config.dart';

/// A debug overlay that shows where guards are on screen and lets you
/// preview the UI as a different user ("view as").
///
/// * **Highlight guards** outlines every guard below the inspector: green
///   when allowed, red when denied. Tap a guard's label to see its
///   [AccessDecision]. Denied guards that render nothing show a small
///   placeholder while highlighting is on.
/// * **View as** toggles the [roles] and [permissions] you list on [guard],
///   so every role-dependent screen can be checked on one device. **Reset**
///   restores the original roles, permissions, and override.
/// * **Developer override** toggles `GuardConfig.developerOverrideEnabled`.
///
/// The inspector does nothing in release builds, or when [enabled] is false.
///
/// Place it inside your app so dialogs and text styles work:
///
/// ```dart
/// MaterialApp(
///   builder: (context, child) => GuardInspector(
///     guard: guard,
///     roles: const ['guest', 'editor', 'admin'],
///     permissions: const ['edit_team', 'billing:write'],
///     child: child!,
///   ),
///   home: const HomePage(),
/// );
/// ```
class GuardInspector extends StatefulWidget {
  /// The app (or subtree) to inspect.
  final Widget child;

  /// The guard that "view as" edits. When null, only highlighting and the
  /// override switch are available.
  final Guard? guard;

  /// Roles offered as "view as" toggles.
  final List<String> roles;

  /// Permissions offered as "view as" toggles.
  final List<String> permissions;

  /// Whether the inspector is active. Defaults to true; it is always
  /// inactive in release builds.
  final bool enabled;

  /// Whether guards are highlighted when the inspector first appears.
  final bool initiallyHighlighted;

  /// Creates a guard inspector.
  const GuardInspector({
    super.key,
    required this.child,
    this.guard,
    this.roles = const [],
    this.permissions = const [],
    this.enabled = true,
    this.initiallyHighlighted = false,
  });

  @override
  State<GuardInspector> createState() => _GuardInspectorState();
}

class _GuardInspectorState extends State<GuardInspector> {
  late final GuardInspectorController _controller =
      GuardInspectorController(highlight: widget.initiallyHighlighted);
  bool _panelOpen = false;

  List<String>? _originalRoles;
  List<String>? _originalPermissions;
  bool? _originalOverride;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _snapshot() {
    final guard = widget.guard;
    if (guard != null) {
      _originalRoles ??= List<String>.of(guard.currentRoles);
      _originalPermissions ??= List<String>.of(guard.currentPermissions);
    }
    _originalOverride ??= GuardConfig.developerOverrideEnabled;
  }

  void _toggleRole(String role) {
    final guard = widget.guard;
    if (guard == null) return;
    _snapshot();
    final roles = List<String>.of(guard.currentRoles);
    roles.contains(role) ? roles.remove(role) : roles.add(role);
    guard.setUserRoles(roles);
    _controller.refresh();
  }

  void _togglePermission(String permission) {
    final guard = widget.guard;
    if (guard == null) return;
    _snapshot();
    final permissions = List<String>.of(guard.currentPermissions);
    permissions.contains(permission)
        ? permissions.remove(permission)
        : permissions.add(permission);
    guard.setUserPermissions(permissions);
    _controller.refresh();
  }

  void _toggleOverride() {
    _snapshot();
    GuardConfig.developerOverrideEnabled =
        !GuardConfig.developerOverrideEnabled;
    _controller.refresh();
  }

  void _reset() {
    final guard = widget.guard;
    if (guard != null) {
      if (_originalRoles != null) guard.setUserRoles(_originalRoles!);
      if (_originalPermissions != null) {
        guard.setUserPermissions(_originalPermissions!);
      }
    }
    if (_originalOverride != null) {
      GuardConfig.developerOverrideEnabled = _originalOverride!;
    }
    _originalRoles = null;
    _originalPermissions = null;
    _originalOverride = null;
    _controller.refresh();
  }

  @override
  Widget build(BuildContext context) {
    if (kReleaseMode || !widget.enabled) return widget.child;

    final textDirection = Directionality.maybeOf(context) ?? TextDirection.ltr;
    final padding = MediaQuery.maybeOf(context)?.padding ?? EdgeInsets.zero;

    return GuardInspectorScope(
      controller: _controller,
      child: Stack(
        textDirection: textDirection,
        fit: StackFit.passthrough,
        children: [
          widget.child,
          Positioned(
            right: 12 + padding.right,
            bottom: 12 + padding.bottom,
            child: Directionality(
              textDirection: textDirection,
              child: ListenableBuilder(
                listenable: _controller,
                builder: (context, _) =>
                    _panelOpen ? _buildPanel(context) : _buildLauncher(),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildLauncher() {
    return Material(
      // Distinct keys stop Material from morphing the circle into the panel
      // (its hit area would stay circular during the animation).
      key: const ValueKey('ui_guard_inspector_launcher'),
      color: Colors.indigo,
      shape: const CircleBorder(),
      elevation: 4,
      child: GestureDetector(
        onTap: () => setState(() => _panelOpen = true),
        child: const SizedBox(
          width: 44,
          height: 44,
          child: Icon(Icons.shield_outlined, color: Colors.white, size: 22),
        ),
      ),
    );
  }

  Widget _buildPanel(BuildContext context) {
    final guard = widget.guard;
    final currentRoles = guard?.currentRoles ?? const <String>[];
    final currentPermissions = guard?.currentPermissions ?? const <String>[];

    return Material(
      key: const ValueKey('ui_guard_inspector_panel'),
      elevation: 8,
      borderRadius: BorderRadius.circular(12),
      color: Colors.white,
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 300, maxHeight: 420),
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(12),
          child: DefaultTextStyle(
            style: const TextStyle(fontSize: 13, color: Colors.black87),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Guard Inspector',
                        style: TextStyle(fontWeight: FontWeight.bold),
                      ),
                    ),
                    GestureDetector(
                      onTap: () => setState(() => _panelOpen = false),
                      child: const Icon(Icons.close, size: 18),
                    ),
                  ],
                ),
                const SizedBox(height: 8),
                _InspectorToggle(
                  label: 'Highlight guards',
                  selected: _controller.highlight,
                  onTap: _controller.toggleHighlight,
                ),
                _InspectorToggle(
                  label: 'Developer override',
                  selected: GuardConfig.developerOverrideEnabled,
                  onTap: _toggleOverride,
                ),
                if (guard != null && widget.roles.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text('View as — roles',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final role in widget.roles)
                        _InspectorToggle(
                          label: role,
                          selected: currentRoles.contains(role),
                          onTap: () => _toggleRole(role),
                          compact: true,
                        ),
                    ],
                  ),
                ],
                if (guard != null && widget.permissions.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text('View as — permissions',
                      style: TextStyle(fontWeight: FontWeight.w600)),
                  const SizedBox(height: 4),
                  Wrap(
                    spacing: 4,
                    runSpacing: 4,
                    children: [
                      for (final permission in widget.permissions)
                        _InspectorToggle(
                          label: permission,
                          selected: currentPermissions.contains(permission),
                          onTap: () => _togglePermission(permission),
                          compact: true,
                        ),
                    ],
                  ),
                ],
                const SizedBox(height: 8),
                GestureDetector(
                  onTap: _reset,
                  child: const Text(
                    'Reset',
                    style: TextStyle(
                      color: Colors.indigo,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _InspectorToggle extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;
  final bool compact;

  const _InspectorToggle({
    required this.label,
    required this.selected,
    required this.onTap,
    this.compact = false,
  });

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      toggled: selected,
      child: GestureDetector(
        behavior: HitTestBehavior.opaque,
        onTap: onTap,
        child: Padding(
          padding: EdgeInsets.symmetric(vertical: compact ? 0 : 3),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: selected ? Colors.indigo : Colors.transparent,
              border: Border.all(color: Colors.indigo),
              borderRadius: BorderRadius.circular(6),
            ),
            child: Text(
              compact ? label : '${selected ? 'ON ' : 'OFF'}  $label',
              style: TextStyle(color: selected ? Colors.white : Colors.indigo),
            ),
          ),
        ),
      ),
    );
  }
}

/// State shared between a [GuardInspector] and the guards below it.
///
/// Internal to ui_guard; not exported.
class GuardInspectorController extends ChangeNotifier {
  /// Creates a controller.
  GuardInspectorController({bool highlight = false}) : _highlight = highlight;

  bool _highlight;

  /// Whether guards draw their outline and label.
  bool get highlight => _highlight;

  /// Toggles [highlight].
  void toggleHighlight() {
    _highlight = !_highlight;
    notifyListeners();
  }

  /// Rebuilds every guard below the inspector.
  void refresh() => notifyListeners();
}

/// Exposes a [GuardInspectorController] to guards. Internal; not exported.
class GuardInspectorScope extends InheritedNotifier<GuardInspectorController> {
  /// Creates the scope.
  const GuardInspectorScope({
    super.key,
    required GuardInspectorController controller,
    required super.child,
  }) : super(notifier: controller);

  /// The nearest controller, or null when no inspector is active.
  static GuardInspectorController? maybeOf(BuildContext context) {
    if (kReleaseMode) return null;
    return context
        .dependOnInheritedWidgetOfExactType<GuardInspectorScope>()
        ?.notifier;
  }
}

/// Outlines a guard while the inspector is highlighting. Internal; not
/// exported.
///
/// The child always stays at the same position in the tree, so toggling
/// highlighting never resets the guarded content's state.
class GuardInspectorHighlight extends StatelessWidget {
  /// The inspector controller.
  final GuardInspectorController controller;

  /// The decision the guard made.
  final AccessDecision decision;

  /// The guard's name, shown as a label.
  final String label;

  /// Whether the guard rendered nothing (denied without a fallback).
  final bool renderedNothing;

  /// The guard's output.
  final Widget child;

  /// Creates the highlight wrapper.
  const GuardInspectorHighlight({
    super.key,
    required this.controller,
    required this.decision,
    required this.label,
    required this.renderedNothing,
    required this.child,
  });

  @override
  Widget build(BuildContext context) {
    final on = controller.highlight;
    final color = decision.allowed ? Colors.green : Colors.red;
    final badgeText = '${decision.allowed ? '✓' : '✕'} $label';

    if (on && renderedNothing) {
      // Make denied-and-empty guards visible while inspecting.
      return Stack(
        children: [
          child,
          _badge(context, color, '🔒 $badgeText'),
        ],
      );
    }

    return Stack(
      // Pass the parent's constraints straight through so the guarded
      // content lays out exactly as it would without the inspector.
      fit: StackFit.passthrough,
      clipBehavior: Clip.none,
      children: [
        Container(
          foregroundDecoration: on
              ? BoxDecoration(border: Border.all(color: color, width: 2))
              : null,
          child: child,
        ),
        if (on)
          Positioned(left: 0, top: 0, child: _badge(context, color, badgeText)),
      ],
    );
  }

  Widget _badge(BuildContext context, Color color, String text) {
    return GestureDetector(
      onTap: () => _showDetails(context),
      child: Container(
        color: color,
        padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 1),
        child: Text(
          text,
          style: const TextStyle(color: Colors.white, fontSize: 10),
        ),
      ),
    );
  }

  void _showDetails(BuildContext context) {
    final canShowDialog = Navigator.maybeOf(context) != null &&
        Localizations.of<MaterialLocalizations>(
                context, MaterialLocalizations) !=
            null;
    final lines = <String>[
      'Allowed: ${decision.allowed}',
      if (decision.missingRoles.isNotEmpty)
        'Missing roles: ${decision.missingRoles.join(', ')}',
      if (decision.missingPermissions.isNotEmpty)
        'Missing permissions: ${decision.missingPermissions.join(', ')}',
      if (decision.failedCondition) 'Failed condition: true',
      if (decision.reasonCode != null) 'Reason: ${decision.reasonCode}',
      if (GuardConfig.developerOverrideEnabled) 'Developer override is ON',
    ];
    if (!canShowDialog) {
      debugPrint('[ui_guard][inspector] $label → ${lines.join(' | ')}');
      return;
    }
    showDialog<void>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(label),
        content: Text(lines.join('\n')),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(context).pop(),
            child: const Text('Close'),
          ),
        ],
      ),
    );
  }
}
