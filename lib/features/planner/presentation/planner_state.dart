import 'package:flutter/material.dart';

import '../data/demo_data.dart';
import '../data/planner_repository.dart';
import '../domain/travel_models.dart';

class PlannerState extends ChangeNotifier {
  PlannerState({
    List<Trip>? trips,
    Set<String>? favorites,
    List<Place>? customPlaces,
  }) : trips = trips ?? createDemoTrips(),
       favorites = favorites ?? {'lake'},
       customPlaces = customPlaces ?? [],
       _store = null;

  PlannerState._({
    List<Trip>? trips,
    Set<String>? favorites,
    List<Place>? customPlaces,
    required this._store,
  }) : trips = trips ?? createDemoTrips(),
       favorites = favorites ?? {'lake'},
       customPlaces = customPlaces ?? [];

  final List<Trip> trips;
  final Set<String> favorites;
  final List<Place> customPlaces;
  final PlannerStore? _store;
  Future<void> _pendingSave = Future.value();
  Object? _saveError;

  static Future<PlannerState> open({
    String ownerId = 'guest',
    PlannerStore? store,
  }) async {
    final repository = store ?? PlannerRepository(ownerId: ownerId);
    final saved = await repository.load();
    return PlannerState._(
      trips: saved?.trips ?? <Trip>[],
      favorites: saved?.favorites ?? <String>{},
      customPlaces: saved?.customPlaces ?? <Place>[],
      store: repository,
    );
  }

  void toggleFavorite(String id) {
    if (!favorites.remove(id)) favorites.add(id);
    _save();
    notifyListeners();
  }

  void addCustomPlace(Place place) {
    if (customPlaces.any((item) => item.id == place.id)) return;
    customPlaces.add(place);
    _save();
    notifyListeners();
  }

  Trip createTrip(
    String title,
    String destination,
    DateTime start,
    DateTime end,
  ) {
    final trip = Trip(
      id: 'local-${DateTime.now().microsecondsSinceEpoch}',
      title: title,
      destination: destination,
      start: start,
      end: end,
      image: 'assets/images/almaty.jpg',
    );
    trips.add(trip);
    _save();
    notifyListeners();
    return trip;
  }

  bool addPlace(Trip trip, Place place, int day, {String? time}) {
    if (day < 0 || day >= trip.days) return false;
    if (trip.visits.any(
      (visit) => visit.place.id == place.id && visit.day == day,
    )) {
      return false;
    }
    final usedTimes = trip.visits
        .where((visit) => visit.day == day)
        .map((visit) => visit.time)
        .toSet();
    final nextHour = List.generate(24, (index) => (index + 10) % 24)
        .map((hour) => '${hour.toString().padLeft(2, '0')}:00')
        .firstWhere((time) => !usedTimes.contains(time), orElse: () => '10:00');
    trip.visits.add(Visit(place: place, day: day, time: time ?? nextHour));
    _save();
    notifyListeners();
    return true;
  }

  void removeVisit(Trip trip, Visit visit) {
    trip.visits.remove(visit);
    _save();
    notifyListeners();
  }

  void saveNotes(Trip trip, String notes) {
    trip.notes = notes;
    _save();
    notifyListeners();
  }

  void saveVisitNote(Trip trip, Visit visit, String note) {
    final index = trip.visits.indexOf(visit);
    if (index == -1) return;
    trip.visits[index] = Visit(
      place: visit.place,
      day: visit.day,
      time: visit.time,
      note: note,
    );
    _save();
    notifyListeners();
  }

  void saveVisitTime(Trip trip, Visit visit, String time) {
    final index = trip.visits.indexOf(visit);
    if (index == -1) return;
    trip.visits[index] = Visit(
      place: visit.place,
      day: visit.day,
      time: time,
      note: visit.note,
    );
    _save();
    notifyListeners();
  }

  void saveSummary(Trip trip, String summary) {
    trip.summary = summary;
    _save();
    notifyListeners();
  }

  void _save() {
    final store = _store;
    if (store == null) return;
    final snapshot = PlannerSnapshot(
      trips: List<Trip>.from(trips),
      favorites: Set<String>.from(favorites),
      customPlaces: List<Place>.from(customPlaces),
    );
    _pendingSave = _pendingSave.then((_) async {
      try {
        await store.save(snapshot);
        _saveError = null;
      } catch (error) {
        _saveError = error;
      }
    });
  }

  Future<void> flush() => _pendingSave;

  Future<bool> confirmSaved({bool retry = false}) async {
    if (retry) _save();
    await _pendingSave;
    return _saveError == null;
  }
}

class PlannerScope extends InheritedNotifier<PlannerState> {
  const PlannerScope({
    super.key,
    required PlannerState state,
    required super.child,
  }) : super(notifier: state);
  static PlannerState of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PlannerScope>()!.notifier!;
}
