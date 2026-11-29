import 'package:flutter/material.dart';

import '../../../../core/widgets/travel_widgets.dart';
import '../../data/trip_photo_store.dart';
import '../../domain/travel_models.dart';
import '../planner_state.dart';
import 'notes_editor.dart';
import 'trip_album_screen.dart';

class TripSummaryScreen extends StatefulWidget {
  const TripSummaryScreen({
    super.key,
    required this.trip,
    required this.ownerId,
  });

  final Trip trip;
  final String ownerId;

  @override
  State<TripSummaryScreen> createState() => _TripSummaryScreenState();
}

class _TripSummaryScreenState extends State<TripSummaryScreen> {
  int _photoCount = 0;

  @override
  void initState() {
    super.initState();
    _loadPhotoCount();
  }

  Future<void> _loadPhotoCount() async {
    try {
      final photos = await TripPhotoStore().list(
        widget.ownerId,
        widget.trip.id,
      );
      if (mounted) setState(() => _photoCount = photos.length);
    } catch (_) {
      // The written trip summary remains available if local photos fail to load.
    }
  }

  Future<void> _editSummary() async {
    final text = await showModalBottomSheet<String>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (_) => NotesEditor(
        initialNotes: widget.trip.summary,
        title: 'Мои впечатления',
        hint: 'Что запомнилось в этой поездке?',
        saveLabel: 'Сохранить итоги',
      ),
    );
    if (mounted && text != null) {
      PlannerScope.of(context).saveSummary(widget.trip, text);
    }
  }

  @override
  Widget build(BuildContext context) {
    final trip = widget.trip;
    final visitedDays = trip.visits.map((visit) => visit.day).toSet().length;
    final places = trip.visits.map((visit) => visit.place.id).toSet().length;
    final notes = trip.visits.where((visit) => visit.note.isNotEmpty).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('Итоги путешествия')),
      body: PageBody(
        children: [
          Text(trip.title, style: Theme.of(context).textTheme.headlineMedium),
          const SizedBox(height: 8),
          Text('${trip.destination} · ${tripDates(trip)}'),
          const SizedBox(height: 22),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              Tag('$places мест в маршруте', icon: Icons.place_outlined),
              Tag(
                '$visitedDays дн. с планом',
                icon: Icons.calendar_today_outlined,
              ),
              Tag('$_photoCount фото', icon: Icons.photo_library_outlined),
            ],
          ),
          const SizedBox(height: 24),
          Text(
            'Мои впечатления',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          Text(
            trip.summary.isEmpty
                ? 'Расскажи, что особенно запомнилось в путешествии.'
                : trip.summary,
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _editSummary,
            icon: const Icon(Icons.edit_outlined),
            label: Text(
              trip.summary.isEmpty ? 'Добавить итоги' : 'Изменить итоги',
            ),
          ),
          const SizedBox(height: 24),
          Text(
            'Заметки к местам',
            style: Theme.of(context).textTheme.titleLarge,
          ),
          const SizedBox(height: 10),
          if (notes.isEmpty) const Text('Заметок к отдельным местам пока нет.'),
          for (final visit in notes)
            ListTile(
              contentPadding: EdgeInsets.zero,
              title: Text(visit.place.name),
              subtitle: Text('День ${visit.day + 1} · ${visit.note}'),
            ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: () async {
              await Navigator.of(context).push(
                MaterialPageRoute<void>(
                  builder: (_) => TripAlbumScreen(
                    ownerId: widget.ownerId,
                    tripId: trip.id,
                    tripTitle: trip.title,
                  ),
                ),
              );
              _loadPhotoCount();
            },
            icon: const Icon(Icons.photo_library_outlined),
            label: const Text('Открыть фотоальбом'),
          ),
        ],
      ),
    );
  }
}
