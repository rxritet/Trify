import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trip_planner/features/planner/data/demo_places_repository.dart';
import 'package:trip_planner/features/planner/data/planner_repository.dart';
import 'package:trip_planner/features/planner/presentation/planner_state.dart';
import 'package:trip_planner/main.dart';

Future<void> fillNewTripForm(WidgetTester tester) async {
  await tester.enterText(find.byType(TextFormField).at(0), 'Выходные в Алматы');
  await tester.enterText(find.byType(TextFormField).at(1), 'Алматы');
  await tester.ensureVisible(find.text('Выбрать даты'));
  await tester.tap(find.text('Выбрать даты'));
  await tester.pumpAndSettle();
  final today = DateTime.now();
  final day = find.text('${today.day}').first;
  expect(day, findsOneWidget);
  await tester.tap(day);
  await tester.pumpAndSettle();
  await tester.tap(find.text('${today.day}').first);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Выбрать'));
  await tester.pumpAndSettle();
  await tester.ensureVisible(find.text('Создать поездку'));
}

/// Uses the UI to create a trip, plan a visit, and verify it after reopening.
/// Search is deterministic so the scenario does not depend on a public API.
Future<void> runPlannerUserJourney(
  WidgetTester tester,
  PlannerStore store,
) async {
  Future<PlannerState> openPlanner() => PlannerState.open(store: store);

  var planner = await openPlanner();
  await tester.pumpWidget(
    TrifyApp(
      plannerState: planner,
      placesRepository: const DemoPlacesRepository(),
    ),
  );
  await tester.pumpAndSettle();

  await tester.tap(find.text('Поездки'));
  await tester.pumpAndSettle();
  expect(find.text('Пока нет поездок'), findsOneWidget);
  await tester.tap(find.text('Новая поездка'));
  await tester.pumpAndSettle();

  await fillNewTripForm(tester);
  await tester.tap(find.text('Создать поездку'));
  await tester.pumpAndSettle();
  expect(find.text('Выходные в Алматы'), findsWidgets);

  await tester.ensureVisible(find.text('+ Добавить'));
  await tester.tap(find.text('+ Добавить'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Чарынский каньон').last);
  await tester.pumpAndSettle();
  await tester.tap(find.text('Добавить выбранные'));
  await tester.pumpAndSettle();
  expect(find.text('Чарынский каньон'), findsOneWidget);

  await tester.ensureVisible(find.byTooltip('Добавить заметку к месту'));
  await tester.tap(find.byTooltip('Добавить заметку к месту'));
  await tester.pumpAndSettle();
  await tester.enterText(
    find.byType(TextField).last,
    'Взять воду и удобную обувь',
  );
  await tester.tap(find.text('Сохранить заметку'));
  await tester.pumpAndSettle();
  expect(find.text('Взять воду и удобную обувь'), findsOneWidget);

  // Finish pending writes before recreating the app and its state.
  await planner.flush();
  await tester.pumpWidget(const SizedBox.shrink());
  await tester.pumpAndSettle();
  planner = await openPlanner();
  await tester.pumpWidget(
    TrifyApp(
      plannerState: planner,
      placesRepository: const DemoPlacesRepository(),
    ),
  );
  await tester.pumpAndSettle();
  await tester.tap(find.text('Поездки'));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Выходные в Алматы'));
  await tester.pumpAndSettle();
  expect(find.text('Чарынский каньон'), findsOneWidget);
  expect(find.text('Взять воду и удобную обувь'), findsOneWidget);
  expect(tester.takeException(), isNull);
}
