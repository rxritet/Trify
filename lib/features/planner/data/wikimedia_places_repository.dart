import 'dart:convert';

import 'package:http/http.dart' as http;

import '../domain/places_repository.dart';
import '../domain/travel_models.dart';

class PlacesApiException implements Exception {
  const PlacesApiException(this.message);
  final String message;

  @override
  String toString() => message;
}

/// Searches Russian Wikipedia through its public REST API.
class WikimediaPlacesRepository implements PagedPlacesRepository {
  WikimediaPlacesRepository({http.Client? client})
    : _client = client ?? http.Client();

  final http.Client _client;

  @override
  Future<List<Place>> search(String query) async =>
      (await searchPage(query)).places;

  @override
  Future<PlacesPage> searchPage(String query, {int offset = 0}) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) return const PlacesPage([], null);
    final uri = Uri.https('ru.wikipedia.org', '/w/api.php', {
      'action': 'query',
      'list': 'search',
      'srsearch': trimmed,
      'srlimit': '20',
      'sroffset': '$offset',
      'format': 'json',
      'formatversion': '2',
      'origin': '*',
    });
    try {
      final response = await _client
          .get(
            uri,
            headers: const {
              'Accept': 'application/json',
              'User-Agent': 'Trify/1.0 (educational Flutter project)',
            },
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) {
        throw PlacesApiException('Сервис вернул код ${response.statusCode}.');
      }
      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      final queryResult = payload['query'] as Map<String, dynamic>?;
      final pages = queryResult?['search'] as List<dynamic>? ?? const [];
      final places = pages
          .whereType<Map<String, dynamic>>()
          .map(
            (item) => _placeFromJson({
              'key': (item['title'] as String).replaceAll(' ', '_'),
              'title': item['title'],
              'excerpt': item['snippet'],
            }),
          )
          .toList(growable: false);
      final continuation = payload['continue'] as Map<String, dynamic>?;
      return PlacesPage(
        await _withCoordinates(places),
        (continuation?['sroffset'] as num?)?.toInt(),
      );
    } on PlacesApiException {
      rethrow;
    } catch (_) {
      throw const PlacesApiException(
        'Не удалось загрузить места. Проверьте подключение и повторите попытку.',
      );
    }
  }

  Future<List<Place>> _withCoordinates(List<Place> places) async {
    if (places.isEmpty) return places;
    try {
      final uri = Uri.https('ru.wikipedia.org', '/w/api.php', {
        'action': 'query',
        'prop': 'coordinates|pageimages|description',
        'piprop': 'thumbnail',
        'pithumbsize': '640',
        'pilimit': '20',
        'colimit': '20',
        'titles': places.map((place) => place.id.substring(5)).join('|'),
        'format': 'json',
        'formatversion': '2',
        'origin': '*',
      });
      final response = await _client
          .get(
            uri,
            headers: const {
              'User-Agent': 'Trify/1.0 (educational Flutter project)',
            },
          )
          .timeout(const Duration(seconds: 10));
      if (response.statusCode != 200) return places;
      final data = jsonDecode(response.body) as Map<String, dynamic>;
      final query = data['query'] as Map<String, dynamic>?;
      final pages = query?['pages'] as List<dynamic>? ?? const [];
      final coordinates = <String, Map<String, dynamic>>{};
      final details = <String, Map<String, dynamic>>{};
      for (final item in pages.whereType<Map<String, dynamic>>()) {
        final title = item['title'] as String?;
        if (title != null) details[title.replaceAll(' ', '_')] = item;
        final values = item['coordinates'] as List<dynamic>?;
        if (values == null || values.isEmpty) continue;
        if (title != null && values.first is Map<String, dynamic>) {
          coordinates[title.replaceAll(' ', '_')] =
              values.first as Map<String, dynamic>;
        }
      }
      return places
          .map((place) {
            final point =
                coordinates[place.id.substring(5).replaceAll(' ', '_')];
            final info = details[place.id.substring(5).replaceAll(' ', '_')];
            final thumbnail = info?['thumbnail'] as Map<String, dynamic>?;
            return Place(
              id: place.id,
              name: place.name,
              region: info?['description'] as String? ?? place.region,
              category: place.category,
              image: thumbnail?['source'] as String? ?? place.image,
              description: place.description,
              duration: place.duration,
              latitude: (point?['lat'] as num?)?.toDouble(),
              longitude: (point?['lon'] as num?)?.toDouble(),
            );
          })
          .toList(growable: false);
    } catch (_) {
      return places;
    }
  }

  Place _placeFromJson(Map<String, dynamic> item) {
    final title = item['title'] as String? ?? 'Без названия';
    final excerpt = _plainText(item['excerpt'] as String? ?? '');
    final subtitle = item['description'] as String? ?? '';
    final thumbnail = item['thumbnail'] as Map<String, dynamic>?;
    final imageUrl = thumbnail?['url'] as String?;
    final image = imageUrl == null
        ? 'assets/images/almaty.jpg'
        : imageUrl.startsWith('//')
        ? 'https:$imageUrl'
        : imageUrl;
    return Place(
      id: 'wiki-${item['key'] ?? title}',
      name: title,
      region: subtitle.isEmpty ? 'Wikipedia' : subtitle,
      category: _categoryFor('$title $subtitle $excerpt'),
      image: image,
      description: excerpt.isEmpty
          ? 'Краткое описание пока недоступно. Откройте статью в Wikipedia для подробностей.'
          : excerpt,
      duration: 'Wikipedia',
    );
  }

  String _plainText(String value) => value
      .replaceAll(RegExp(r'<[^>]*>'), '')
      .replaceAll('&quot;', '"')
      .replaceAll('&amp;', '&')
      .replaceAll('&nbsp;', ' ')
      .replaceAll(RegExp(r'\s+'), ' ')
      .trim();

  String _categoryFor(String value) {
    final text = value.toLowerCase();
    if (RegExp(r'озер|каньон|парк|гор|заповед|водопад|пещер|река')
        .hasMatch(text)) {
      return 'Природа';
    }
    if (RegExp(r'музей|театр|площад|собор|башн|дворец|памятник')
        .hasMatch(text)) {
      return 'Город';
    }
    return 'Открытие';
  }
}
