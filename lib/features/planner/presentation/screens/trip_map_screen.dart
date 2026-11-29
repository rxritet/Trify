import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:geolocator/geolocator.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../data/demo_data.dart';
import '../../domain/travel_models.dart';
import '../planner_shell.dart';

class TripMapScreen extends StatefulWidget {
  const TripMapScreen({
    super.key,
    required this.trip,
    required this.initialDay,
  });
  final Trip trip;
  final int initialDay;

  @override
  State<TripMapScreen> createState() => _TripMapScreenState();
}

class _TripMapScreenState extends State<TripMapScreen> {
  final map = MapController();
  late int day = widget.initialDay;
  LatLng? userLocation;
  List<LatLng> route = [];
  String? routeInfo;
  bool loading = false;
  bool walking = false;
  int requestId = 0;

  LatLng? coordinates(Place place) {
    var latitude = place.latitude;
    var longitude = place.longitude;
    if (latitude == null || longitude == null) {
      for (final demo in demoPlaces) {
        if (demo.id == place.id) {
          latitude = demo.latitude;
          longitude = demo.longitude;
          break;
        }
      }
    }
    if (latitude == null || longitude == null) return null;
    return LatLng(latitude, longitude);
  }

  List<Visit> get visits =>
      widget.trip.visits.where((v) => v.day == day).toList()
        ..sort((a, b) => a.time.compareTo(b.time));

  void changeDay(int next) {
    requestId++;
    setState(() {
      day = next;
      route = [];
      routeInfo = null;
      loading = false;
    });
    final points = visits
        .map((v) => coordinates(v.place))
        .whereType<LatLng>()
        .toList();
    if (points.length > 1) {
      map.fitCamera(
        CameraFit.coordinates(
          coordinates: points,
          padding: const EdgeInsets.all(48),
        ),
      );
    } else if (points.isNotEmpty) {
      map.move(points.first, 12);
    }
  }

  Future<void> buildRoute() async {
    final points = visits.map((v) => coordinates(v.place)).toList();
    if (points.any((p) => p == null)) {
      setState(
        () => routeInfo =
            'Для построения маршрута нужны координаты всех мест дня.',
      );
      return;
    }
    if (points.length < 2) {
      setState(() => routeInfo = 'Добавь в этот день хотя бы два места.');
      return;
    }
    final current = ++requestId;
    setState(() {
      loading = true;
      route = [];
      routeInfo = null;
    });
    try {
      final positions = points
          .cast<LatLng>()
          .map((p) => '${p.longitude},${p.latitude}')
          .join(';');
      final profile = walking ? 'foot' : 'car';
      final uri = Uri.https(
        'routing.openstreetmap.de',
        '/routed-$profile/route/v1/driving/$positions',
        {'overview': 'full', 'geometries': 'geojson'},
      );
      final response = await http
          .get(
            uri,
            headers: kIsWeb
                ? null
                : {
                    'User-Agent':
                        'Trify/1.0 (https://github.com/rxritet/trify)',
                  },
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) throw const FormatException();
      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      final routes = payload['routes'] as List<dynamic>;
      if (payload['code'] != 'Ok' || routes.isEmpty) {
        throw const FormatException();
      }
      final result = routes.first as Map<String, dynamic>;
      final geometry = result['geometry'] as Map<String, dynamic>;
      final line = (geometry['coordinates'] as List).map((value) {
        final pair = value as List;
        return LatLng((pair[1] as num).toDouble(), (pair[0] as num).toDouble());
      }).toList();
      final distance = (result['distance'] as num).toDouble() / 1000;
      final minutes = ((result['duration'] as num).toDouble() / 60).round();
      if (!mounted || current != requestId) return;
      setState(() {
        route = line;
        routeInfo = '${distance.toStringAsFixed(1)} км · около $minutes мин';
        loading = false;
      });
      if (line.length > 1) {
        map.fitCamera(
          CameraFit.coordinates(
            coordinates: line,
            padding: const EdgeInsets.all(48),
          ),
        );
      }
    } catch (_) {
      if (!mounted || current != requestId) return;
      setState(() {
        loading = false;
        routeInfo =
            'Не удалось построить маршрут. Проверь интернет и попробуй снова.';
      });
    }
  }

  Future<void> locate() async {
    try {
      if (!kIsWeb && !await Geolocator.isLocationServiceEnabled()) {
        throw StateError('Включи геолокацию на устройстве.');
      }
      var permission = await Geolocator.checkPermission();
      if (permission == LocationPermission.denied) {
        permission = await Geolocator.requestPermission();
      }
      if (permission == LocationPermission.denied ||
          permission == LocationPermission.deniedForever) {
        throw StateError(
          'Разреши доступ к геопозиции в настройках устройства.',
        );
      }
      final position = await Geolocator.getCurrentPosition();
      if (!mounted) return;
      final location = LatLng(position.latitude, position.longitude);
      setState(() => userLocation = location);
      map.move(location, 13);
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              error is StateError
                  ? error.message
                  : 'Не удалось определить местоположение.',
            ),
          ),
        );
      }
    }
  }

  @override
  void dispose() {
    requestId++;
    map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final dayVisits = visits;
    final located = dayVisits
        .where((v) => coordinates(v.place) != null)
        .toList();
    final initial = located.isEmpty
        ? const LatLng(43.238949, 76.889709)
        : coordinates(located.first.place)!;
    return Scaffold(
      appBar: AppBar(title: const Text('Карта поездки')),
      body: Column(
        children: [
          SizedBox(
            height: 60,
            child: ListView.builder(
              scrollDirection: Axis.horizontal,
              itemCount: widget.trip.days,
              itemBuilder: (context, index) => Padding(
                padding: const EdgeInsets.symmetric(horizontal: 4),
                child: ChoiceChip(
                  label: Text('День ${index + 1}'),
                  selected: day == index,
                  onSelected: (_) => changeDay(index),
                ),
              ),
            ),
          ),
          Expanded(
            child: FlutterMap(
              mapController: map,
              options: MapOptions(initialCenter: initial, initialZoom: 10),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.student.tripplanner.trip_planner',
                ),
                if (route.isNotEmpty)
                  PolylineLayer(
                    polylines: [
                      Polyline(
                        points: route,
                        strokeWidth: 5,
                        color: Colors.blue,
                      ),
                    ],
                  ),
                MarkerLayer(
                  markers: [
                    for (var i = 0; i < located.length; i++)
                      Marker(
                        point: coordinates(located[i].place)!,
                        width: 42,
                        height: 48,
                        child: Semantics(
                          button: true,
                          label: located[i].place.name,
                          child: IconButton(
                            tooltip: located[i].place.name,
                            onPressed: () => showModalBottomSheet<void>(
                              context: context,
                              builder: (sheetContext) => SafeArea(
                                child: ListTile(
                                  title: Text(located[i].place.name),
                                  subtitle: Text(located[i].place.region),
                                  trailing: const Icon(Icons.chevron_right),
                                  onTap: () {
                                    Navigator.pop(sheetContext);
                                    openPlace(context, located[i].place);
                                  },
                                ),
                              ),
                            ),
                            icon: Badge(
                              label: Text('${i + 1}'),
                              child: const Icon(
                                Icons.location_on,
                                color: Colors.red,
                                size: 36,
                              ),
                            ),
                          ),
                        ),
                      ),
                    if (userLocation != null)
                      Marker(
                        point: userLocation!,
                        child: const Icon(
                          Icons.my_location,
                          color: Colors.blue,
                          size: 30,
                        ),
                      ),
                  ],
                ),
                const Align(
                  alignment: Alignment.bottomLeft,
                  child: Padding(
                    padding: EdgeInsets.all(8),
                    child: Text(
                      '© OpenStreetMap · OSRM',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10),
                    ),
                  ),
                ),
              ],
            ),
          ),
          if (located.length != dayVisits.length)
            const Padding(
              padding: EdgeInsets.symmetric(horizontal: 12, vertical: 4),
              child: Text('Для некоторых мест координаты пока недоступны.'),
            ),
          if (routeInfo != null)
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12),
              child: Text(routeInfo!, textAlign: TextAlign.center),
            ),
          SafeArea(
            top: false,
            child: Wrap(
              alignment: WrapAlignment.center,
              spacing: 8,
              children: [
                ChoiceChip(
                  label: const Text('Пешком'),
                  selected: walking,
                  onSelected: (_) {
                    requestId++;
                    setState(() {
                      walking = true;
                      route = [];
                      routeInfo = null;
                      loading = false;
                    });
                  },
                ),
                ChoiceChip(
                  label: const Text('На машине'),
                  selected: !walking,
                  onSelected: (_) {
                    requestId++;
                    setState(() {
                      walking = false;
                      route = [];
                      routeInfo = null;
                      loading = false;
                    });
                  },
                ),
                TextButton.icon(
                  onPressed: loading ? null : buildRoute,
                  icon: const Icon(Icons.route),
                  label: Text(loading ? 'Загрузка…' : 'Маршрут'),
                ),
                IconButton(
                  onPressed: locate,
                  tooltip: 'Моё местоположение',
                  icon: const Icon(Icons.my_location),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
