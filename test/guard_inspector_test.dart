import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_guard/ui_guard.dart';

void main() {
  tearDown(() => GuardConfig.developerOverrideEnabled = false);

  Widget app(Guard guard) => MaterialApp(
        builder: (context, child) => GuardInspector(
          guard: guard,
          roles: const ['admin'],
          permissions: const ['export'],
          child: child!,
        ),
        home: Scaffold(
          body: AccessGuard(
            guard: guard,
            requiredRoles: const ['admin'],
            builder: (_) => const Text('admin area'),
          ),
        ),
      );

  testWidgets('view as toggles roles and reset restores them', (tester) async {
    final guard = Guard()..setUserRoles(['guest']);
    await tester.pumpWidget(app(guard));
    expect(find.text('admin area'), findsNothing);

    await tester.tap(find.byIcon(Icons.shield_outlined));
    await tester.pump();
    await tester.tap(find.text('admin'));
    await tester.pump();
    expect(guard.currentRoles, containsAll(['guest', 'admin']));
    expect(find.text('admin area'), findsOneWidget);

    await tester.tap(find.text('Reset'));
    await tester.pump();
    expect(guard.currentRoles, ['guest']);
    expect(find.text('admin area'), findsNothing);
  });

  testWidgets('highlighting labels guards, including empty denied ones',
      (tester) async {
    final guard = Guard()..setUserRoles(['guest']);
    await tester.pumpWidget(app(guard));
    await tester.tap(find.byIcon(Icons.shield_outlined));
    await tester.pump();

    await tester.tap(find.text('OFF  Highlight guards'));
    await tester.pump();
    expect(find.text('🔒 ✕ AccessGuard'), findsOneWidget);

    await tester.tap(find.text('🔒 ✕ AccessGuard'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Missing roles: admin'), findsOneWidget);
  });

  testWidgets('override switch bypasses guards', (tester) async {
    final guard = Guard()..setUserRoles(['guest']);
    await tester.pumpWidget(app(guard));
    await tester.tap(find.byIcon(Icons.shield_outlined));
    await tester.pump();
    await tester.tap(find.text('OFF  Developer override'));
    await tester.pump();
    expect(find.text('admin area'), findsOneWidget);
  });

  testWidgets('disabled inspector renders only the child', (tester) async {
    await tester.pumpWidget(const MaterialApp(
      home: GuardInspector(enabled: false, child: Text('app')),
    ));
    expect(find.text('app'), findsOneWidget);
    expect(find.byIcon(Icons.shield_outlined), findsNothing);
  });

  testWidgets('inspector does not change guarded layout', (tester) async {
    final guard = Guard()..setUserRoles(['admin']);
    await tester.pumpWidget(MaterialApp(
      builder: (context, child) => GuardInspector(
        guard: guard,
        initiallyHighlighted: true,
        child: child!,
      ),
      home: Center(
        child: SizedBox(
          width: 200,
          height: 100,
          child: AccessGuard(
            guard: guard,
            requiredRoles: const ['admin'],
            builder: (_) => const ColoredBox(
              key: ValueKey('content'),
              color: Colors.blue,
            ),
          ),
        ),
      ),
    ));
    expect(tester.getSize(find.byKey(const ValueKey('content'))),
        const Size(200, 100));
    expect(find.text('✓ AccessGuard'), findsOneWidget);
  });
}
