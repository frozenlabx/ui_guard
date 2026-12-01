import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:ui_guard/ui_guard.dart';

void main() {
  tearDown(() => GuardConfig.developerOverrideEnabled = false);

  group('ScheduleParser day-of-week', () {
    final sunday9am = DateTime(2026, 11, 29, 9, 0);
    final monday9am = DateTime(2026, 11, 30, 9, 0);
    final tuesdayFirst9am = DateTime(2026, 12, 1, 9, 0);

    test('fixtures fall on the expected weekdays', () {
      expect(sunday9am.weekday, DateTime.sunday);
      expect(monday9am.weekday, DateTime.monday);
      expect(tuesdayFirst9am.weekday, DateTime.tuesday);
    });

    test('7 means Sunday', () {
      expect(ScheduleParser.matches('0 9 * * 7', sunday9am), isTrue);
      expect(ScheduleParser.matches('0 9 * * 0', sunday9am), isTrue);
      expect(ScheduleParser.matches('0 9 * * SUN', sunday9am), isTrue);
      expect(ScheduleParser.matches('0 9 * * 7', monday9am), isFalse);
    });

    test('ranges ending in 7 include Sunday', () {
      expect(ScheduleParser.matches('0 9 * * 1-7', sunday9am), isTrue);
      expect(ScheduleParser.matches('0 9 * * 5-7', sunday9am), isTrue);
      expect(ScheduleParser.matches('0 9 * * 1-5', sunday9am), isFalse);
    });

    test('default semantics AND day-of-month with day-of-week', () {
      expect(ScheduleParser.matches('0 9 1 * MON', monday9am), isFalse);
      expect(ScheduleParser.matches('0 9 1 * MON', tuesdayFirst9am), isFalse);
    });

    test('standardSemantics ORs restricted day fields', () {
      expect(
        ScheduleParser.matches('0 9 1 * MON', monday9am,
            standardSemantics: true),
        isTrue,
      );
      expect(
        ScheduleParser.matches('0 9 1 * MON', tuesdayFirst9am,
            standardSemantics: true),
        isTrue,
      );
      // Only one field restricted: still AND.
      expect(
        ScheduleParser.matches('0 9 * * MON', tuesdayFirst9am,
            standardSemantics: true),
        isFalse,
      );
      expect(
        GuardUtils.isInSchedule('0 9 1 * MON',
            now: monday9am, standardSemantics: true),
        isTrue,
      );
    });
  });

  group('ScheduleGuard', () {
    testWidgets('shows builder on the very first frame when in schedule',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: ScheduleGuard(
          schedule: '* * * * *',
          builder: (_) => const Text('open'),
          fallbackBuilder: (_) => const Text('closed'),
        ),
      ));
      expect(find.text('open'), findsOneWidget);
      expect(find.text('closed'), findsNothing);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('honors the developer override', (tester) async {
      GuardConfig.developerOverrideEnabled = true;
      AccessDecision? decision;
      await tester.pumpWidget(MaterialApp(
        home: ScheduleGuard(
          schedule: '0 0 1 1 *',
          builder: (_) => const Text('open'),
          fallbackBuilder: (_) => const Text('closed'),
          onDecision: (d) => decision = d,
        ),
      ));
      expect(find.text('open'), findsOneWidget);
      expect(decision?.allowed, isTrue);
      await tester.pumpWidget(const SizedBox.shrink());
    });

    testWidgets('invalidScheduleBuilder replaces the default error text',
        (tester) async {
      await tester.pumpWidget(MaterialApp(
        home: ScheduleGuard(
          schedule: 'nope',
          builder: (_) => const Text('open'),
          invalidScheduleBuilder: (_, error) => Text('bad: $error'),
        ),
      ));
      expect(find.textContaining('bad: '), findsOneWidget);
      expect(find.textContaining('Invalid schedule format'), findsNothing);
    });

    testWidgets('is still a StatelessWidget (public API unchanged)',
        (tester) async {
      expect(
        ScheduleGuard(schedule: '* * * * *', builder: (_) => const SizedBox()),
        isA<StatelessWidget>(),
      );
    });
  });

  group('TimedAccessGuard', () {
    testWidgets('inclusiveStart and override', (tester) async {
      final now = DateTime.now();
      expect(
        GuardUtils.isInTimeRange(now, now.add(const Duration(hours: 1)),
            now: now),
        isFalse,
      );
      expect(
        GuardUtils.isInTimeRange(now, now.add(const Duration(hours: 1)),
            now: now, inclusiveStart: true),
        isTrue,
      );

      GuardConfig.developerOverrideEnabled = true;
      await tester.pumpWidget(MaterialApp(
        home: TimedAccessGuard(
          start: now.add(const Duration(days: 1)),
          end: now.add(const Duration(days: 2)),
          builder: (_) => const Text('open'),
          fallbackBuilder: (_) => const Text('closed'),
        ),
      ));
      expect(find.text('open'), findsOneWidget);
      await tester.pumpWidget(const SizedBox.shrink());
    });
  });
}
