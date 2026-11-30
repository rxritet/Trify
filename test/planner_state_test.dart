import 'package:flutter_test/flutter_test.dart';
import 'package:trip_planner/features/planner/data/demo_data.dart';
import 'package:trip_planner/features/planner/data/planner_repository.dart';
import 'package:trip_planner/features/planner/domain/travel_models.dart';
import 'package:trip_planner/features/planner/presentation/planner_state.dart';

class MemoryPlannerStore implements PlannerStore {
  PlannerSnapshot? snapshot;

  @override
  Future<PlannerSnapshot?> load() async => snapshot;

  @override
  Future<void> save(PlannerSnapshot value) async {
    snapshot = PlannerRepository.snapshotFromJson(
      PlannerRepository.snapshotToJson(value),
    );
  }
}

void main() {
  test('reopened planner allows adding trips, places and visits', () async {
    final store = MemoryPlannerStore();
    final first = await PlannerState.open(store: store);
    final trip = first.createTrip(
      'Первая',
      'Астана',
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 2),
    );
    first.addPlace(trip, demoPlaces.first, 0);
    expect(await first.confirmSaved(), isTrue);
    final reopened = await PlannerState.open(store: store);
    addTearDown(first.dispose);
    addTearDown(reopened.dispose);
    reopened.createTrip(
      'Вторая',
      'Алматы',
      DateTime(2026, 12, 3),
      DateTime(2026, 12, 3),
    );
    reopened.addCustomPlace(demoPlaces[1]);
    expect(reopened.addPlace(reopened.trips.first, demoPlaces[1], 0), isTrue);
    expect(reopened.addPlace(reopened.trips.first, demoPlaces[2], 1), isTrue);
    expect(await reopened.confirmSaved(), isTrue);
    final restored = await PlannerState.open(store: store);
    addTearDown(restored.dispose);
    expect(restored.trips.length, 2);
    expect(restored.customPlaces.length, 1);
    expect(restored.trips.first.visits.length, 3);
  });

  test('a new account starts without sample trips or favorites', () async {
    final state = await PlannerState.open(store: MemoryPlannerStore());
    addTearDown(state.dispose);
    expect(state.trips, isEmpty);
    expect(state.favorites, isEmpty);
  });

  test('a place can occur on different days, but not twice on one day', () {
    final state = PlannerState();
    addTearDown(state.dispose);
    final trip = state.createTrip(
      'Тест',
      'Алматы',
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 3),
    );
    expect(trip.days, 3);
    expect(state.addPlace(trip, demoPlaces.first, 0), isTrue);
    expect(state.addPlace(trip, demoPlaces.first, 0), isFalse);
    expect(state.addPlace(trip, demoPlaces.first, 1), isTrue);
    state.removeVisit(trip, trip.visits.first);
    expect(trip.visits.single.day, 1);
    state.saveNotes(trip, 'Взять термос');
    expect(trip.notes, 'Взять термос');
  });

  test('different places receive different time slots on one day', () {
    final state = PlannerState();
    addTearDown(state.dispose);
    final trip = state.createTrip(
      'Тест времени',
      'Алматы',
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 1),
    );
    expect(state.addPlace(trip, demoPlaces[0], 0), isTrue);
    expect(state.addPlace(trip, demoPlaces[1], 0), isTrue);
    expect(trip.visits.map((visit) => visit.time), ['10:00', '11:00']);
  });

  test('older saved places without coordinates remain readable', () {
    final snapshot = PlannerSnapshot(trips: createDemoTrips(), favorites: {});
    final json = PlannerRepository.snapshotToJson(snapshot);
    final trips = json['trips'] as List;
    final trip = trips.first as Map<String, Object?>;
    final visits = trip['visits'] as List;
    final visit = visits.first as Map<String, Object?>;
    final place = visit['place'] as Map<String, Object?>;
    place.remove('latitude');
    place.remove('longitude');
    trip.remove('summary');
    visit.remove('note');
    final restored = PlannerRepository.snapshotFromJson(json);
    expect(restored.trips.first.visits.first.place.latitude, isNull);
    expect(restored.trips.first.visits.first.place.name, demoPlaces.first.name);
    expect(restored.trips.first.summary, isEmpty);
    expect(restored.trips.first.visits.first.note, isEmpty);
  });

  test('place notes and trip summary survive serialization', () {
    final state = PlannerState();
    addTearDown(state.dispose);
    final trip = state.createTrip(
      'Памятная поездка',
      'Астана',
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 2),
    );
    state.addPlace(trip, demoPlaces.first, 0);
    state.saveVisitNote(trip, trip.visits.single, 'Красивый вид на закате');
    state.saveSummary(trip, 'Хочу вернуться снова');
    final json = PlannerRepository.snapshotToJson(
      PlannerSnapshot(trips: [trip], favorites: {}),
    );
    final restored = PlannerRepository.snapshotFromJson(json).trips.single;
    expect(restored.summary, 'Хочу вернуться снова');
    expect(restored.visits.single.note, 'Красивый вид на закате');
  });

  test('planning changes are restored from the local store', () async {
    final store = MemoryPlannerStore();
    final state = await PlannerState.open(store: store);
    addTearDown(state.dispose);

    final trip = state.createTrip(
      'Тест сохранения',
      'Караганда',
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 2),
    );
    state.addPlace(trip, demoPlaces.first, 1);
    state.saveNotes(trip, 'Проверить билеты');
    state.toggleFavorite('canyon');
    await state.flush();

    final restored = await PlannerState.open(store: store);
    addTearDown(restored.dispose);
    final restoredTrip = restored.trips.singleWhere(
      (item) => item.id == trip.id,
    );
    expect(restoredTrip.visits.single.place.id, 'lake');
    final json = PlannerRepository.snapshotToJson(
      PlannerSnapshot(trips: [restoredTrip], favorites: {}),
    );
    final decoded = PlannerRepository.snapshotFromJson(json);
    expect(
      decoded.trips.single.visits.single.place.latitude,
      demoPlaces.first.latitude,
    );
    expect(restoredTrip.notes, 'Проверить билеты');
    expect(restored.favorites, contains('canyon'));
  });

  test('new trip, custom place and visit time survive reopening', () async {
    final store = MemoryPlannerStore();
    final state = await PlannerState.open(store: store);
    addTearDown(state.dispose);
    final trip = state.createTrip(
      'Новая поездка',
      'Астана',
      DateTime(2026, 12, 1),
      DateTime(2026, 12, 2),
    );
    const place = Place(
      id: 'custom-test',
      name: 'Моё место',
      region: 'Астана',
      category: 'Своё место',
      image: '',
      description: '',
      duration: '',
      latitude: 51.1,
      longitude: 71.4,
    );
    state.addCustomPlace(place);
    expect(state.addPlace(trip, place, 1, time: '14:30'), isTrue);
    expect(await state.confirmSaved(), isTrue);
    final restored = await PlannerState.open(store: store);
    addTearDown(restored.dispose);
    expect(restored.trips.last.title, 'Новая поездка');
    expect(restored.customPlaces.single.id, 'custom-test');
    expect(restored.trips.last.visits.single.time, '14:30');
    expect(restored.trips.last.visits.single.day, 1);
  });
}
