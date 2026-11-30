import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trip_planner/features/planner/data/planner_repository.dart';
import 'package:trip_planner/features/planner/data/demo_places_repository.dart';
import 'package:trip_planner/features/planner/presentation/planner_state.dart';
import 'package:trip_planner/main.dart';

import 'support/planner_user_journey.dart';

class _MemoryStore implements PlannerStore {
  PlannerSnapshot? _snapshot;

  @override
  Future<PlannerSnapshot?> load() async => _snapshot;

  @override
  Future<void> save(PlannerSnapshot snapshot) async {
    _snapshot = PlannerRepository.snapshotFromJson(
      PlannerRepository.snapshotToJson(snapshot),
    );
  }
}

class _FailOnceStore extends _MemoryStore {
  var fail = true;

  @override
  Future<void> save(PlannerSnapshot snapshot) async {
    if (fail) {
      fail = false;
      throw StateError('storage unavailable');
    }
    await super.save(snapshot);
  }
}

void main() {
  testWidgets('traveler plans a trip and sees it after reopening', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await runPlannerUserJourney(tester, _MemoryStore());
  });

  testWidgets('traveler can retry when saving a trip fails', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final store = _FailOnceStore();
    final planner = await PlannerState.open(store: store);
    await tester.pumpWidget(
      TrifyApp(
        plannerState: planner,
        placesRepository: const DemoPlacesRepository(),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Поездки'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Новая поездка'));
    await tester.pumpAndSettle();
    await fillNewTripForm(tester);
    await tester.tap(find.text('Создать поездку'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Не удалось сохранить поездку'), findsOneWidget);
    await tester.tap(find.text('Создать поездку'));
    await tester.pumpAndSettle();
    expect(find.text('День для новых открытий'), findsOneWidget);
    final saved = await store.load();
    expect(saved?.trips, hasLength(1));
    expect(saved?.trips.single.title, 'Выходные в Алматы');
  });
}
