import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_map/flutter_map.dart';
import 'package:http/http.dart' as http;
import 'package:latlong2/latlong.dart';

import '../../domain/travel_models.dart';

class CreatePlaceScreen extends StatefulWidget {
  const CreatePlaceScreen({super.key, this.saveLabel = 'Добавить в день'});
  final String saveLabel;

  @override
  State<CreatePlaceScreen> createState() => _CreatePlaceScreenState();
}

class _CreatePlaceScreenState extends State<CreatePlaceScreen> {
  final _name = TextEditingController();
  final _address = TextEditingController();
  final _map = MapController();
  LatLng? _point;
  List<Map<String, dynamic>> _results = [];
  bool _searching = false;
  String? _message;
  int _request = 0;

  void _onAddressChanged(String _) {
    ++_request;
    setState(() {
      _point = null;
      _results = [];
      _searching = false;
      _message = null;
    });
  }

  Future<void> _search() async {
    final query = _address.text.trim();
    if (query.isEmpty || _searching) return;
    final request = ++_request;
    setState(() {
      _searching = true;
      _message = null;
      _results = [];
    });
    try {
      final response = await http
          .get(
            Uri.https('photon.komoot.io', '/api/', {'q': query, 'limit': '8'}),
            headers: kIsWeb
                ? null
                : {
                    'User-Agent':
                        'Trify/1.0 (https://github.com/rxritet/trify)',
                  },
          )
          .timeout(const Duration(seconds: 15));
      if (response.statusCode != 200) throw const FormatException();
      final payload = jsonDecode(response.body) as Map<String, dynamic>;
      final results = (payload['features'] as List)
          .whereType<Map<String, dynamic>>()
          .where((item) {
            final geometry = item['geometry'];
            return geometry is Map &&
                geometry['type'] == 'Point' &&
                geometry['coordinates'] is List &&
                (geometry['coordinates'] as List).length >= 2;
          })
          .toList();
      if (!mounted || request != _request) return;
      setState(() {
        _results = results;
        _message = results.isEmpty
            ? 'Адрес не найден. Попробуй другой запрос или выбери точку на карте.'
            : null;
      });
    } catch (_) {
      if (mounted && request == _request) {
        setState(
          () => _message = 'Не удалось найти адрес. Проверь интернет или выбери точку на карте.',
        );
      }
    } finally {
      if (mounted && request == _request) setState(() => _searching = false);
    }
  }

  String _label(Map<String, dynamic> feature) {
    final props = feature['properties'] as Map<String, dynamic>? ?? {};
    return [
      props['name'],
      props['street'],
      props['housenumber'],
      props['city'],
      props['state'],
      props['country'],
    ].whereType<String>().where((value) => value.isNotEmpty).toSet().join(', ');
  }

  void _choose(Map<String, dynamic> feature) {
    final coordinates =
        (feature['geometry'] as Map<String, dynamic>)['coordinates'] as List;
    if (coordinates[0] is! num || coordinates[1] is! num) return;
    final point = LatLng(
      (coordinates[1] as num).toDouble(),
      (coordinates[0] as num).toDouble(),
    );
    final label = _label(feature);
    setState(() {
      _point = point;
      _address.text = label;
      _results = [];
      if (_name.text.trim().isEmpty) {
        final props = feature['properties'] as Map<String, dynamic>? ?? {};
        _name.text = (props['name'] as String?) ?? '';
      }
    });
    _map.move(point, 15);
  }

  void _save() {
    final name = _name.text.trim();
    final point = _point;
    if (name.isEmpty || point == null) {
      setState(
        () => _message =
            'Введи название и выбери место на карте или найди адрес.',
      );
      return;
    }
    final address = _address.text.trim();
    Navigator.pop(
      context,
      Place(
        id: 'custom-${DateTime.now().microsecondsSinceEpoch}',
        name: name,
        region: address.isEmpty
            ? '${point.latitude.toStringAsFixed(5)}, ${point.longitude.toStringAsFixed(5)}'
            : address,
        category: 'Своё место',
        image: '',
        description: address.isEmpty
            ? 'Место добавлено пользователем.'
            : address,
        duration: 'Своё место',
        latitude: point.latitude,
        longitude: point.longitude,
      ),
    );
  }

  @override
  void dispose() {
    _request++;
    _name.dispose();
    _address.dispose();
    _map.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Новое место')),
    body: SafeArea(
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _name,
                  textCapitalization: TextCapitalization.sentences,
                  decoration: const InputDecoration(
                    labelText: 'Название места',
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _address,
                        onChanged: _onAddressChanged,
                        onSubmitted: (_) => _search(),
                        decoration: const InputDecoration(
                          labelText: 'Адрес или место',
                        ),
                      ),
                    ),
                    const SizedBox(width: 8),
                    IconButton.filled(
                      onPressed: _searching ? null : _search,
                      tooltip: 'Найти адрес',
                      icon: _searching
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : const Icon(Icons.search),
                    ),
                  ],
                ),
                if (_message != null)
                  Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text(_message!),
                  ),
              ],
            ),
          ),
          if (_results.isNotEmpty)
            ConstrainedBox(
              constraints: const BoxConstraints(maxHeight: 180),
              child: ListView.builder(
                shrinkWrap: true,
                itemCount: _results.length,
                itemBuilder: (context, index) => ListTile(
                  dense: true,
                  leading: const Icon(Icons.location_on_outlined),
                  title: Text(
                    _label(_results[index]),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  onTap: () => _choose(_results[index]),
                ),
              ),
            ),
          Expanded(
            child: FlutterMap(
              mapController: _map,
              options: MapOptions(
                initialCenter: const LatLng(43.238949, 76.889709),
                initialZoom: 10,
                onTap: (_, point) => setState(() {
                  ++_request;
                  _point = point;
                  _results = [];
                  _searching = false;
                  _message = null;
                  _address.clear();
                }),
              ),
              children: [
                TileLayer(
                  urlTemplate: 'https://tile.openstreetmap.org/{z}/{x}/{y}.png',
                  userAgentPackageName: 'com.student.tripplanner.trip_planner',
                ),
                if (_point != null)
                  MarkerLayer(
                    markers: [
                      Marker(
                        point: _point!,
                        width: 40,
                        height: 40,
                        child: const Icon(
                          Icons.location_on,
                          color: Colors.red,
                          size: 38,
                        ),
                      ),
                    ],
                  ),
                const Align(
                  alignment: Alignment.bottomLeft,
                  child: Padding(
                    padding: EdgeInsets.all(8),
                    child: Text(
                      '© OpenStreetMap · Photon',
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(fontSize: 10),
                    ),
                  ),
                ),
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Text(
                  _point == null
                      ? 'Нажми на карту, чтобы выбрать место'
                      : 'Точка выбрана',
                ),
                const SizedBox(height: 8),
                SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                    onPressed: _save,
                    child: Text(widget.saveLabel),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
