import 'package:flutter_test/flutter_test.dart';
import 'package:trip_planner/features/planner/data/demo_places_repository.dart';
import 'package:trip_planner/features/planner/presentation/places_controller.dart';
import 'package:trip_planner/features/planner/domain/places_repository.dart';
import 'package:trip_planner/features/planner/data/demo_data.dart';
import 'package:trip_planner/features/planner/domain/travel_models.dart';

class _PagedRepository implements PagedPlacesRepository {
  @override
  Future<List<Place>> search(String query) async =>
      (await searchPage(query)).places;

  @override
  Future<PlacesPage> searchPage(String query, {int offset = 0}) async =>
      offset == 0
      ? PlacesPage([demoPlaces[0]], 20)
      : PlacesPage([demoPlaces[0], demoPlaces[1]], null);
}

void main() {
  test(
    'pagination appends unique places and ends with the last page',
    () async {
      final controller = PlacesController(_PagedRepository());
      addTearDown(controller.dispose);
      await controller.search('Алматы');
      expect(controller.nextOffset, 20);
      await controller.loadMore();
      expect(controller.places.map((place) => place.id), ['lake', 'canyon']);
      expect(controller.nextOffset, isNull);
    },
  );
  test(
    'search exposes data and restores the visual fallback after reset',
    () async {
      final controller = PlacesController(const DemoPlacesRepository());
      addTearDown(controller.dispose);

      await controller.search('Чарын');
      expect(controller.status, PlacesLoadState.success);
      expect(controller.places.single.id, 'canyon');

      await controller.search('нет такого места');
      expect(controller.status, PlacesLoadState.empty);

      await controller.search('');
      expect(controller.status, PlacesLoadState.initial);
      expect(controller.places, hasLength(3));
    },
  );
}
