import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:http/http.dart' as http;
import 'package:http/testing.dart';
import 'package:trip_planner/features/planner/data/wikimedia_places_repository.dart';

void main() {
  test('maps Wikimedia search data into a place card', () async {
    late http.Request request;
    final repository = WikimediaPlacesRepository(
      client: MockClient((value) async {
        if (value.url.queryParameters['list'] != 'search') {
          return http.Response.bytes(
            utf8.encode(
              '{"query":{"pages":[{"title":"Алматы","description":"город в Казахстане","thumbnail":{"source":"https://upload.wikimedia.org/example.jpg"},"coordinates":[{"lat":43.2,"lon":76.9}]}]}}',
            ),
            200,
            headers: const {'content-type': 'application/json; charset=utf-8'},
          );
        }
        request = value;
        return http.Response.bytes(
          utf8.encode('''
          {"continue":{"sroffset":20},"query":{"search":[{
            "title":"Алматы",
            "snippet":"<span>Крупный</span> город"
          }]}}
        '''),
          200,
          headers: const {'content-type': 'application/json; charset=utf-8'},
        );
      }),
    );

    final page = await repository.searchPage('Алматы');
    final places = page.places;

    expect(request.url.host, 'ru.wikipedia.org');
    expect(request.url.path, '/w/api.php');
    expect(request.url.queryParameters['srsearch'], 'Алматы');
    expect(page.nextOffset, 20);
    expect(places.single.name, 'Алматы');
    expect(places.single.description, 'Крупный город');
    expect(places.single.image, 'https://upload.wikimedia.org/example.jpg');
    expect(places.single.latitude, 43.2);
    expect(places.single.longitude, 76.9);
  });
}
