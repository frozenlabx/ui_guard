import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_guard/ui_guard.dart';

void main() {
  group('AsyncGuard loading', () {
    testWidgets('loaderKey: inline loader runs once across parent rebuilds',
        (tester) async {
      var calls = 0;
      Future<List<String>> load() async {
        calls++;
        return ['admin'];
      }

      Widget app(int tick, String key) => MaterialApp(
            home: AsyncGuard(
              loaderKey: key,
              roleLoader: () => load(),
              builder: (_, roles) => Text('${roles.join()} $tick'),
            ),
          );

      for (var tick = 0; tick < 3; tick++) {
        await tester.pumpWidget(app(tick, 'user-1'));
        await tester.pump();
      }
      expect(calls, 1);
      expect(find.text('admin 2'), findsOneWidget);

      await tester.pumpWidget(app(3, 'user-2'));
      await tester.pump();
      expect(calls, 2);
    });

    testWidgets(
        'without loaderKey, inline loaders still reload (1.2.0 behavior)',
        (tester) async {
      var calls = 0;
      Future<List<String>> load() async {
        calls++;
        return ['admin'];
      }

      for (var tick = 0; tick < 3; tick++) {
        await tester.pumpWidget(MaterialApp(
          home: AsyncGuard(
            roleLoader: () => load(),
            builder: (_, roles) => Text(roles.join()),
          ),
        ));
        await tester.pump();
      }
      expect(calls, 3);
    });

    testWidgets('AsyncGuardController.refresh reloads', (tester) async {
      var calls = 0;
      final controller = AsyncGuardController();
      addTearDown(controller.dispose);

      await tester.pumpWidget(MaterialApp(
        home: AsyncGuard(
          controller: controller,
          roleLoader: () async => ['r${++calls}'],
          builder: (_, roles) => Text(roles.join()),
        ),
      ));
      await tester.pump();
      expect(find.text('r1'), findsOneWidget);

      controller.refresh();
      await tester.pump();
      await tester.pump();
      expect(calls, 2);
      expect(find.text('r2'), findsOneWidget);
    });

    testWidgets('onError fires once per failed load', (tester) async {
      var errors = 0;
      final completer = Completer<List<String>>();
      final future = completer.future;

      Widget app(int tick) => MaterialApp(
            home: AsyncGuard(
              roleFuture: future,
              onError: (_, __) => errors++,
              error: Text('error $tick'),
              builder: (_, roles) => const Text('ok'),
            ),
          );

      await tester.pumpWidget(app(0));
      completer.completeError(Exception('boom'));
      await tester.pump();
      for (var tick = 1; tick < 4; tick++) {
        await tester.pumpWidget(app(tick));
      }
      expect(find.text('error 3'), findsOneWidget);
      expect(errors, 1);
    });
  });

  group('Async permissions', () {
    testWidgets('withGuard passes roles and permissions', (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: AsyncGuard.withGuard(
          roleLoader: () async => ['viewer'],
          permissionLoader: () async => ['billing:write'],
          builder: (_, guard) => Text(
            '${guard.currentRoles.join()}|${guard.currentPermissions.join()}',
          ),
        ),
      ));
      await tester.pump();
      expect(find.text('viewer|billing:write'), findsOneWidget);
    });

    testWidgets('AsyncGuard.guard checks requiredPermissions', (tester) async {
      Widget app(List<String> permissions) => MaterialApp(
            home: AsyncGuard.guard(
              key: ValueKey(permissions.join()),
              roleLoader: () async => ['admin'],
              permissionLoader: () async => permissions,
              requiredRoles: const ['admin'],
              requiredPermissions: const ['export'],
              builder: (_) => const Text('allowed'),
              fallbackBuilder: (_) => const Text('denied'),
            ),
          );

      await tester.pumpWidget(app(const []));
      await tester.pump();
      expect(find.text('denied'), findsOneWidget);

      await tester.pumpWidget(app(const ['export']));
      await tester.pump();
      expect(find.text('allowed'), findsOneWidget);
    });

    test('evaluateDetailedAsync honors permissionFuture', () async {
      final withoutPermissions = await GuardUtils.evaluateDetailedAsync(
        roleFuture: Future.value(['admin']),
        requiredPermissions: const ['export'],
      );
      expect(withoutPermissions.allowed, isFalse);

      final withPermissions = await GuardUtils.evaluateDetailedAsync(
        roleFuture: Future.value(['admin']),
        permissionFuture: Future.value(['export']),
        requiredPermissions: const ['export'],
      );
      expect(withPermissions.allowed, isTrue);
      expect(
        await GuardUtils.evaluateAsync(
          roleFuture: Future.value(['admin']),
          permissionFuture: Future.value(['export']),
          requiredPermissions: const ['export'],
        ),
        isTrue,
      );
    });
  });
}
