import 'package:flutter/material.dart';

import '../data/demo_data.dart';
import '../domain/places_repository.dart';
import '../domain/travel_models.dart';

enum PlacesLoadState { initial, loading, success, empty, failure }

class PlacesController extends ChangeNotifier {
  PlacesController(this._repository) : places = demoPlaces;

  final PlacesRepository _repository;
  List<Place> places;
  PlacesLoadState status = PlacesLoadState.initial;
  String query = '';
  String? errorMessage;
  String? loadMoreError;
  bool isLoadingMore = false;
  int? nextOffset;
  int _requestId = 0;

  Future<void> search(String value) async {
    query = value.trim();
    final request = ++_requestId;
    nextOffset = null;
    loadMoreError = null;
    isLoadingMore = false;
    if (query.isEmpty) {
      places = demoPlaces;
      status = PlacesLoadState.initial;
      errorMessage = null;
      notifyListeners();
      return;
    }
    status = PlacesLoadState.loading;
    errorMessage = null;
    notifyListeners();
    try {
      final repository = _repository;
      final page = repository is PagedPlacesRepository
          ? await repository.searchPage(query)
          : PlacesPage(await repository.search(query), null);
      if (request != _requestId) return;
      places = page.places;
      nextOffset = page.nextOffset;
      status = places.isEmpty ? PlacesLoadState.empty : PlacesLoadState.success;
    } on Exception catch (error) {
      if (request != _requestId) return;
      places = const [];
      status = PlacesLoadState.failure;
      errorMessage = error.toString().replaceFirst('Exception: ', '');
    }
    notifyListeners();
  }

  Future<void> loadMore() async {
    final repository = _repository;
    final offset = nextOffset;
    if (repository is! PagedPlacesRepository ||
        offset == null ||
        isLoadingMore) {
      return;
    }
    final request = _requestId;
    isLoadingMore = true;
    loadMoreError = null;
    notifyListeners();
    try {
      final page = await repository.searchPage(query, offset: offset);
      if (request != _requestId) return;
      final known = places.map((place) => place.id).toSet();
      places = [
        ...places,
        ...page.places.where((place) => known.add(place.id)),
      ];
      nextOffset = page.nextOffset == offset ? null : page.nextOffset;
    } on Exception catch (_) {
      if (request != _requestId) return;
      loadMoreError = 'Не удалось загрузить следующие места.';
    } finally {
      if (request == _requestId) {
        isLoadingMore = false;
        notifyListeners();
      }
    }
  }
}

class PlacesScope extends InheritedNotifier<PlacesController> {
  const PlacesScope({
    super.key,
    required PlacesController controller,
    required super.child,
  }) : super(notifier: controller);

  static PlacesController of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<PlacesScope>()!.notifier!;
}
