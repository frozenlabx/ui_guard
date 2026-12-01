import 'package:flutter/material.dart';
import 'package:ui_guard/ui_guard.dart';

/// Demonstrates the 1.3.0 additions: GuardScope, GuardedAction,
/// DenyBehavior, explained denials, and the GuardInspector overlay.
class AccessUxPage extends StatefulWidget {
  const AccessUxPage({super.key});

  @override
  State<AccessUxPage> createState() => _AccessUxPageState();
}

class _AccessUxPageState extends State<AccessUxPage> {
  final GuardNotifier _guard = GuardNotifier()
    ..setUserRoles(['free'])
    ..setUserPermissions(['reports:read']);

  static const _exportPolicy = AccessPolicy(
    name: 'export_reports',
    requiredRoles: ['pro'],
  );

  @override
  void dispose() {
    _guard.dispose();
    super.dispose();
  }

  void _showUpgrade(AccessDecision decision) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text('Upgrade needed — ${decision.explanation}')),
    );
  }

  @override
  Widget build(BuildContext context) {
    // GuardScope: every guard below finds `_guard` and rebuilds on change,
    // without passing `guard:` or `rebuildListenable:`.
    return GuardScope(
      guard: _guard,
      child: GuardInspector(
        guard: _guard,
        roles: const ['free', 'pro', 'admin'],
        permissions: const ['reports:read', 'reports:*', 'billing:write'],
        child: Scaffold(
          appBar: AppBar(title: const Text('Access UX (1.3.0)')),
          body: ListView(
            padding: const EdgeInsets.all(16),
            children: [
              const Text(
                'Tap the shield button (bottom right) to open the Guard '
                'Inspector: highlight guards and switch roles live.',
              ),
              const SizedBox(height: 16),
              const _Title('GuardedAction — disabled with an explanation'),
              GuardedAction(
                policy: _exportPolicy,
                onDenied: _showUpgrade,
                deniedMessage: (_) => 'Export is a Pro feature',
                child: ElevatedButton.icon(
                  onPressed: () => ScaffoldMessenger.of(context).showSnackBar(
                    const SnackBar(content: Text('Exporting…')),
                  ),
                  icon: const Icon(Icons.download),
                  label: const Text('Export CSV'),
                ),
              ),
              const SizedBox(height: 24),
              const _Title('DenyBehavior.blur — teaser for Pro content'),
              AccessGuard(
                requiredRoles: const ['pro', 'admin'],
                denyBehavior: DenyBehavior.blur,
                onDenied: _showUpgrade,
                builder: (_) => const Card(
                  child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text('Revenue forecast: +18% next quarter'),
                  ),
                ),
              ),
              const SizedBox(height: 24),
              const _Title('DenyBehavior.lock — admin settings'),
              CombinedGuard(
                requiredRoles: const ['admin'],
                denyBehavior: DenyBehavior.lock,
                builder: (_) => SwitchListTile(
                  value: true,
                  onChanged: (_) {},
                  title: const Text('Allow team invites'),
                ),
              ),
              const SizedBox(height: 24),
              const _Title('Default behavior (fallback) is unchanged'),
              AccessGuard(
                requiredRoles: const ['admin'],
                builder: (_) => const Text('Admin-only text'),
                fallbackBuilder: (_) => const Text('Hidden for non-admins'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _Title extends StatelessWidget {
  final String text;

  const _Title(this.text);

  @override
  Widget build(BuildContext context) => Padding(
        padding: const EdgeInsets.only(bottom: 8),
        child: Text(text, style: Theme.of(context).textTheme.titleSmall),
      );
}
