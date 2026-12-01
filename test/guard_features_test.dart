import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_guard/ui_guard.dart';

void main() {
  tearDown(() {
    GuardConfig.developerOverrideEnabled = false;
    GuardConfig.ignoreOverrideInRelease = false;
    GuardConfig.debugSimulateReleaseMode = false;
    GuardConfig.matcher = GuardMatcher.exact;
    GuardConfig.denialMessageBuilder = null;
  });

  Guard guardWith(
          {List<String> roles = const [],
          List<String> permissions = const []}) =>
      Guard()
        ..setUserRoles(roles)
        ..setUserPermissions(permissions);

  group('Developer override', () {
    test('stays active in release unless ignoreOverrideInRelease is set', () {
      GuardConfig.developerOverrideEnabled = true;
      GuardConfig.debugSimulateReleaseMode = true;
      expect(GuardConfig.isOverrideActive, isTrue);

      GuardConfig.ignoreOverrideInRelease = true;
      expect(GuardConfig.isOverrideActive, isFalse);
      expect(
        GuardUtils.evaluate(guard: Guard(), requiredRoles: const ['admin']),
        isFalse,
      );

      GuardConfig.debugSimulateReleaseMode = false;
      expect(GuardConfig.isOverrideActive, isTrue);
    });
  });

  group('AccessDecision', () {
    test('value equality, copyWith, explanation', () {
      final a =
          AccessDecision.deny(missingRoles: const ['admin'], reasonCode: 'x');
      final b =
          AccessDecision.deny(missingRoles: const ['admin'], reasonCode: 'x');
      expect(a, b);
      expect(a.hashCode, b.hashCode);
      expect(a.copyWith(allowed: true).allowed, isTrue);
      expect(a.explanation, 'Requires role: admin');
      expect(AccessDecision.allow().explanation, isEmpty);
      expect(a.toString(), contains('missingRoles: [admin]'));
    });
  });

  group('RoleMatch', () {
    testWidgets('AccessGuard can require all roles', (tester) async {
      final guard = guardWith(roles: ['editor']);
      await tester.pumpWidget(MaterialApp(
        home: Column(children: [
          AccessGuard(
            guard: guard,
            requiredRoles: const ['editor', 'admin'],
            builder: (_) => const Text('any'),
          ),
          AccessGuard(
            guard: guard,
            requiredRoles: const ['editor', 'admin'],
            roleMatch: RoleMatch.all,
            builder: (_) => const Text('all'),
          ),
        ]),
      ));
      expect(find.text('any'), findsOneWidget);
      expect(find.text('all'), findsNothing);
    });

    test('evaluateDetailed can match any role', () {
      final guard = guardWith(roles: ['editor']);
      expect(
        GuardUtils.evaluateDetailed(
          guard: guard,
          requiredRoles: const ['editor', 'admin'],
        ).missingRoles,
        ['admin'],
      );
      expect(
        GuardUtils.evaluateDetailed(
          guard: guard,
          requiredRoles: const ['editor', 'admin'],
          roleMatch: RoleMatch.any,
        ).allowed,
        isTrue,
      );
    });
  });

  group('GuardMatcher', () {
    test('exact matching is the default', () {
      final guard = guardWith(roles: ['admin'], permissions: ['posts:*']);
      expect(GuardUtils.hasAnyRole(guard, ['editor']), isFalse);
      expect(GuardUtils.hasAllPermissions(guard, ['posts:edit']), isFalse);
    });

    test('hierarchy and wildcards are opt-in', () {
      GuardConfig.matcher = HierarchicalGuardMatcher(
        roleHierarchy: {
          'admin': ['editor'],
          'editor': ['viewer'],
        },
      );
      final guard = guardWith(roles: ['admin'], permissions: ['posts:*']);
      expect(GuardUtils.hasAllRoles(guard, ['editor', 'viewer']), isTrue);
      expect(RoleGuard.hasAnyRole(['editor'], ['admin']), isFalse);
      expect(
          GuardUtils.hasAllPermissions(guard, ['posts:edit', 'posts:edit:own']),
          isTrue);
      expect(GuardUtils.hasAnyPermission(guard, ['billing:write']), isFalse);
      // Role inheritance does not leak into permissions.
      expect(
          GuardUtils.hasAnyPermission(
              guardWith(permissions: ['admin']), ['editor']),
          isFalse);
      expect(
          GuardUtils.hasAllPermissions(
              guardWith(permissions: ['*']), ['anything']),
          isTrue);
    });
  });

  group('GuardScope', () {
    testWidgets('guards find the scope and rebuild on change', (tester) async {
      final guard = GuardNotifier()..setUserRoles(['guest']);
      addTearDown(guard.dispose);

      await tester.pumpWidget(GuardScope(
        guard: guard,
        child: MaterialApp(
          home: AccessGuard(
            requiredRoles: const ['admin'],
            builder: (_) => const Text('admin'),
            fallbackBuilder: (_) => const Text('guest'),
          ),
        ),
      ));
      expect(find.text('guest'), findsOneWidget);

      guard.setUserRoles(['admin']);
      await tester.pump();
      expect(find.text('admin'), findsOneWidget);
    });

    testWidgets('missing scope throws a helpful error', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: CombinedGuard(builder: (_) => const Text('x')),
      ));
      final error = tester.takeException();
      expect(error, isA<FlutterError>());
      expect(error.toString(), contains('GuardScope'));
    });

    testWidgets('explicit guard wins over scope', (tester) async {
      await tester.pumpWidget(GuardScope(
        guard: guardWith(roles: ['admin']),
        child: MaterialApp(
          home: PolicyGuard(
            guard: guardWith(roles: ['guest']),
            policy: const AccessPolicy(requiredRoles: ['admin']),
            builder: (_) => const Text('allowed'),
            fallbackBuilder: (_) => const Text('denied'),
          ),
        ),
      ));
      expect(find.text('denied'), findsOneWidget);
    });
  });

  group('DenyBehavior', () {
    Widget deniedGuard(DenyBehavior behavior,
            {void Function(AccessDecision)? onDenied,
            VoidCallback? onPressed}) =>
        MaterialApp(
          home: Scaffold(
            body: AccessGuard(
              guard: guardWith(roles: ['guest']),
              requiredRoles: const ['admin'],
              denyBehavior: behavior,
              onDenied: onDenied,
              builder: (_) => ElevatedButton(
                  onPressed: onPressed, child: const Text('Delete')),
              fallbackBuilder: (_) => const Text('fallback'),
            ),
          ),
        );

    testWidgets('fallback is the unchanged default', (tester) async {
      await tester.pumpWidget(deniedGuard(DenyBehavior.fallback));
      expect(find.text('fallback'), findsOneWidget);
      expect(find.text('Delete'), findsNothing);
    });

    testWidgets('disable shows content but routes taps to onDenied',
        (tester) async {
      var pressed = 0;
      AccessDecision? denied;
      await tester.pumpWidget(deniedGuard(
        DenyBehavior.disable,
        onPressed: () => pressed++,
        onDenied: (d) => denied = d,
      ));
      expect(find.text('Delete'), findsOneWidget);
      await tester.tap(find.text('Delete'));
      expect(pressed, 0);
      expect(denied?.missingRoles, ['admin']);
      expect(denied?.source, 'AccessGuard');
    });

    testWidgets('lock and blur add a lock icon', (tester) async {
      await tester.pumpWidget(deniedGuard(DenyBehavior.lock));
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
      await tester.pumpWidget(deniedGuard(DenyBehavior.blur));
      expect(find.byType(ImageFiltered), findsOneWidget);
      expect(find.byIcon(Icons.lock_outline), findsOneWidget);
    });

    testWidgets('denialMessageBuilder adds a tooltip', (tester) async {
      GuardConfig.denialMessageBuilder = (d) => 'Ask an admin';
      await tester.pumpWidget(deniedGuard(DenyBehavior.disable));
      final tooltip = tester.widget<Tooltip>(find.byType(Tooltip));
      expect(tooltip.message, 'Ask an admin');
    });
  });

  group('GuardedAction', () {
    testWidgets('allowed: the action works', (tester) async {
      var pressed = 0;
      await tester.pumpWidget(MaterialApp(
        home: GuardedAction(
          guard: guardWith(permissions: ['export']),
          requiredPermissions: const ['export'],
          child: TextButton(
              onPressed: () => pressed++, child: const Text('Export')),
        ),
      ));
      await tester.tap(find.text('Export'));
      expect(pressed, 1);
    });

    testWidgets('denied: disabled by default, explains via onDenied',
        (tester) async {
      var pressed = 0;
      AccessDecision? denied;
      await tester.pumpWidget(MaterialApp(
        home: GuardedAction(
          guard: guardWith(),
          policy: const AccessPolicy(name: 'export', requiredRoles: ['pro']),
          onDenied: (d) => denied = d,
          child: TextButton(
              onPressed: () => pressed++, child: const Text('Export')),
        ),
      ));
      await tester.tap(find.text('Export'));
      expect(pressed, 0);
      expect(denied?.reasonCode, 'export');
      expect(denied?.missingRoles, ['pro']);
    });
  });

  group('onDecisionChanged', () {
    testWidgets('fires initially and only when the decision changes',
        (tester) async {
      final guard = GuardNotifier()..setUserRoles(['guest']);
      addTearDown(guard.dispose);
      final decisions = <AccessDecision>[];

      Widget app(int tick) => GuardScope(
            guard: guard,
            child: MaterialApp(
              home: AccessGuard(
                requiredRoles: const ['admin'],
                onDecisionChanged: decisions.add,
                builder: (_) => Text('admin $tick'),
              ),
            ),
          );

      await tester.pumpWidget(app(0));
      await tester.pumpWidget(app(1));
      expect(decisions.length, 1);
      expect(decisions.single.allowed, isFalse);

      guard.setUserRoles(['admin']);
      await tester.pump();
      expect(decisions.length, 2);
      expect(decisions.last.allowed, isTrue);
    });
  });

  group('DeviceTypeGuard.types', () {
    testWidgets('accepts typed device lists', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: DeviceTypeGuard.types(
          allowedTypes: const [DeviceType.tablet],
          currentDevice: DeviceType.tablet,
          builder: (_) => const Text('tablet'),
        ),
      ));
      expect(find.text('tablet'), findsOneWidget);
    });
  });
}
