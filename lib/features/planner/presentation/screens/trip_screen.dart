import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../../../../core/theme/app_theme.dart';
import '../../../../core/theme/theme_controller.dart';
import '../../../../core/widgets/travel_widgets.dart';
import '../../data/demo_data.dart';
import '../../data/trip_photo_store.dart';
import '../../../auth/presentation/auth_controller.dart';
import '../../domain/travel_models.dart';
import '../planner_shell.dart';
import '../planner_state.dart';
import '../places_controller.dart';
import 'create_place_screen.dart';
import 'notes_editor.dart';
import 'trip_album_screen.dart';
import 'trip_map_screen.dart';
import 'trip_summary_screen.dart';

class TripScreen extends StatefulWidget {
  const TripScreen({super.key, required this.trip});
  final Trip trip;
  @override
  State<TripScreen> createState() => _TripScreenState();
}

class _TripScreenState extends State<TripScreen> {
  int day = 0;
  bool notesTab = false;
  final _photos = TripPhotoStore();
  Uint8List? _photo;
  String? _photoOwner;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final owner = AuthScope.maybeOf(context)?.user?.plannerOwnerId ?? 'guest';
    if (_photoOwner != owner) {
      _photoOwner = owner;
      _photo = null;
      _loadPhoto(owner);
    }
  }

  Future<void> _loadPhoto(String owner) async {
    try {
      final photos = await _photos.list(owner, widget.trip.id);
      if (mounted && _photoOwner == owner) {
        setState(() => _photo = photos.isEmpty ? null : photos.first.bytes);
      }
    } catch (_) {
      if (mounted) showMessage(context, 'Не удалось открыть фото поездки.');
    }
  }

  Future<void> _openAlbum() async {
    final owner = _photoOwner ?? 'guest';
    await Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TripAlbumScreen(
          ownerId: owner,
          tripId: widget.trip.id,
          tripTitle: widget.trip.title,
        ),
      ),
    );
    if (mounted) _loadPhoto(owner);
  }

  Future<void> _editVisitNote(Visit visit) async {
    final note = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => NotesEditor(
        initialNotes: visit.note,
        title: visit.place.name,
        hint: 'Что запомнить об этом месте?',
        saveLabel: 'Сохранить заметку',
      ),
    );
    if (mounted && note != null) {
      PlannerScope.of(context).saveVisitNote(widget.trip, visit, note);
    }
  }

  Future<void> _editVisitTime(Visit visit) async {
    final parts = visit.time.split(':');
    final picked = await showTimePicker(
      context: context,
      initialTime: TimeOfDay(
        hour: int.tryParse(parts.first) ?? 10,
        minute: parts.length > 1 ? int.tryParse(parts[1]) ?? 0 : 0,
      ),
      helpText: 'Время посещения',
      builder: (context, child) => MediaQuery(
        data: MediaQuery.of(context).copyWith(alwaysUse24HourFormat: true),
        child: child!,
      ),
    );
    if (picked == null || !mounted) return;
    final time =
        '${picked.hour.toString().padLeft(2, '0')}:${picked.minute.toString().padLeft(2, '0')}';
    PlannerScope.of(context).saveVisitTime(widget.trip, visit, time);
  }

  Future<void> addPlace() async {
    final available = <String, Place>{
      for (final item in demoPlaces) item.id: item,
      for (final item in PlannerScope.of(context).customPlaces) item.id: item,
      for (final trip in PlannerScope.of(context).trips)
        for (final visit in trip.visits) visit.place.id: visit.place,
      for (final item in PlacesScope.of(context).places) item.id: item,
    };
    final selectedIds = <String>{};
    TimeOfDay? firstVisitTime;
    final existingIds = widget.trip.visits
        .where((visit) => visit.day == day)
        .map((visit) => visit.place.id)
        .toSet();
    final places = available.values.toList();
    final chosen = await showModalBottomSheet<List<Place>>(
      context: context,
      showDragHandle: true,
      isScrollControlled: true,
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, updateSheet) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(sheetContext).height * .75,
            child: Padding(
              padding: const EdgeInsets.fromLTRB(22, 6, 22, 16),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    'Добавить в день ${day + 1}',
                    style: Theme.of(sheetContext).textTheme.titleLarge,
                  ),
                  ListTile(
                    leading: const Icon(Icons.add_location_alt_outlined),
                    title: const Text('Создать место'),
                    subtitle: const Text('Выбрать на карте или найти адрес'),
                    onTap: () => Navigator.pop(sheetContext, [
                      const Place(
                        id: '__create__',
                        name: '',
                        region: '',
                        category: '',
                        image: '',
                        description: '',
                        duration: '',
                      ),
                    ]),
                  ),
                  Expanded(
                    child: ListView.builder(
                      itemCount: places.length,
                      itemBuilder: (context, index) {
                        final place = places[index];
                        final exists = existingIds.contains(place.id);
                        return CheckboxListTile(
                          value: exists || selectedIds.contains(place.id),
                          onChanged: exists
                              ? null
                              : (selected) => updateSheet(() {
                                  if (selected == true) {
                                    selectedIds.add(place.id);
                                  } else {
                                    selectedIds.remove(place.id);
                                  }
                                }),
                          title: Text(place.name),
                          subtitle: Text(
                            exists ? 'Уже добавлено в этот день' : place.region,
                          ),
                          secondary: TravelPhoto(
                            place.image,
                            width: 48,
                            height: 48,
                            radius: 10,
                          ),
                        );
                      },
                    ),
                  ),
                  const SizedBox(height: 8),
                  ListTile(
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.schedule_outlined),
                    title: Text(
                      firstVisitTime == null
                          ? 'Время назначится автоматически'
                          : 'Начать в ${firstVisitTime!.hour.toString().padLeft(2, '0')}:${firstVisitTime!.minute.toString().padLeft(2, '0')}',
                    ),
                    subtitle: const Text('Следующие места — через час'),
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () async {
                      final picked = await showTimePicker(
                        context: sheetContext,
                        initialTime:
                            firstVisitTime ??
                            const TimeOfDay(hour: 10, minute: 0),
                        helpText: 'Время первого места',
                        builder: (context, child) => MediaQuery(
                          data: MediaQuery.of(context)
                              .copyWith(alwaysUse24HourFormat: true),
                          child: child!,
                        ),
                      );
                      if (picked != null) {
                        updateSheet(() => firstVisitTime = picked);
                      }
                    },
                  ),
                  SizedBox(
                    width: double.infinity,
                    child: FilledButton(
                      onPressed: selectedIds.isEmpty
                          ? null
                          : () => Navigator.pop(
                              sheetContext,
                              places
                                  .where(
                                    (place) => selectedIds.contains(place.id),
                                  )
                                  .toList(),
                            ),
                      child: const Text('Добавить выбранные'),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
    if (!mounted || chosen == null || chosen.isEmpty) return;
    if (chosen.first.id == '__create__') {
      final created = await Navigator.of(context).push<Place>(
        MaterialPageRoute(builder: (_) => const CreatePlaceScreen()),
      );
      if (!mounted || created == null) return;
      PlannerScope.of(context).addCustomPlace(created);
      chosen[0] = created;
    }
    if (!mounted) return;
    final state = PlannerScope.of(context);
    var added = 0;
    for (var index = 0; index < chosen.length; index++) {
      final time = firstVisitTime == null
          ? null
          : '${((firstVisitTime!.hour + index) % 24).toString().padLeft(2, '0')}:${firstVisitTime!.minute.toString().padLeft(2, '0')}';
      if (state.addPlace(widget.trip, chosen[index], day, time: time)) added++;
    }
    final saved = await state.confirmSaved();
    if (!mounted) return;
    showMessage(
      context,
      !saved
          ? 'Не удалось сохранить изменения поездки.'
          : added > 0
          ? 'Добавлено мест: $added'
          : 'Выбранные места уже есть в этом дне',
    );
  }

  Future<void> editNotes() async {
    final notes = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      showDragHandle: true,
      builder: (_) => NotesEditor(initialNotes: widget.trip.notes),
    );
    if (mounted && notes != null) {
      PlannerScope.of(context).saveNotes(widget.trip, notes);
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = PlannerScope.of(context);
    final trip = widget.trip;
    final visits = trip.visits.where((visit) => visit.day == day).toList()
      ..sort((a, b) => a.time.compareTo(b.time));
    return Scaffold(
      appBar: AppBar(
        title: const Text('Моя поездка', style: TextStyle(fontSize: 16)),
        actions: const [ThemeToggle(), SizedBox(width: 8)],
      ),
      body: PageBody(
        children: [
          ClipRRect(
            borderRadius: BorderRadius.circular(24),
            child: SizedBox(
              height: 230,
              width: double.infinity,
              child: Stack(
                fit: StackFit.expand,
                children: [
                  if (_photo == null)
                    TravelPhoto(trip.image)
                  else
                    Image.memory(
                      _photo!,
                      fit: BoxFit.cover,
                      errorBuilder: (_, _, _) => TravelPhoto(trip.image),
                    ),
                  const DecoratedBox(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [Colors.transparent, Color(0xC0111413)],
                      ),
                    ),
                  ),
                  Positioned(
                    left: 20,
                    bottom: 20,
                    child: Tag(
                      trip.destination,
                      icon: Icons.location_on_outlined,
                      onPhoto: true,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 26),
          Text(trip.title, style: Theme.of(context).textTheme.headlineLarge),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              Tag(tripDates(trip), icon: Icons.calendar_today_outlined),
              Tag('${trip.days} дн.', icon: Icons.schedule),
              Tag('${trip.visits.length} места', icon: Icons.route),
            ],
          ),
          const SizedBox(height: 28),
          Material(
            color: context.colors.surface,
            borderRadius: BorderRadius.circular(20),
            clipBehavior: Clip.antiAlias,
            child: Column(
              children: [
                ListTile(
                  leading: Icon(
                    Icons.map_outlined,
                    color: context.colors.primary,
                  ),
                  title: const Text('Карта маршрута'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) =>
                          TripMapScreen(trip: trip, initialDay: day),
                    ),
                  ),
                ),
                Divider(height: 1, color: context.colors.line),
                ListTile(
                  leading: Icon(
                    Icons.photo_library_outlined,
                    color: context.colors.primary,
                  ),
                  title: const Text('Фотоальбом поездки'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: _openAlbum,
                ),
                Divider(height: 1, color: context.colors.line),
                ListTile(
                  leading: Icon(
                    Icons.auto_awesome_outlined,
                    color: context.colors.primary,
                  ),
                  title: const Text('Итоги путешествия'),
                  trailing: const Icon(Icons.chevron_right),
                  onTap: () => Navigator.of(context).push(
                    MaterialPageRoute<void>(
                      builder: (_) => TripSummaryScreen(
                        trip: trip,
                        ownerId: _photoOwner ?? 'guest',
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 20),
          SegmentedButton<bool>(
            segments: const [
              ButtonSegment(
                value: false,
                icon: Icon(Icons.route_outlined),
                label: Text('План по дням'),
              ),
              ButtonSegment(
                value: true,
                icon: Icon(Icons.notes_rounded),
                label: Text('Заметки'),
              ),
            ],
            selected: {notesTab},
            onSelectionChanged: (value) =>
                setState(() => notesTab = value.first),
          ),
          const SizedBox(height: 24),
          if (notesTab) ...[
            Container(
              width: double.infinity,
              padding: const EdgeInsets.all(22),
              decoration: BoxDecoration(
                color: context.colors.surface,
                borderRadius: BorderRadius.circular(20),
              ),
              child: Text(
                trip.notes.isEmpty
                    ? 'Пока без заметок. Запиши всё важное перед поездкой.'
                    : trip.notes,
                style: const TextStyle(height: 1.8),
              ),
            ),
            const SizedBox(height: 16),
            OutlinedButton.icon(
              onPressed: editNotes,
              icon: const Icon(Icons.edit_outlined),
              label: const Text('Редактировать заметки'),
            ),
          ] else ...[
            SizedBox(
              height: 76,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: trip.days,
                separatorBuilder: (_, _) => const SizedBox(width: 10),
                itemBuilder: (_, i) => Semantics(
                  selected: i == day,
                  child: Material(
                    color: i == day
                        ? context.colors.accent
                        : context.colors.surface,
                    borderRadius: BorderRadius.circular(16),
                    child: InkWell(
                      borderRadius: BorderRadius.circular(16),
                      onTap: () => setState(() => day = i),
                      child: Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 22,
                          vertical: 12,
                        ),
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              'День ${i + 1}',
                              style: TextStyle(
                                color: i == day
                                    ? context.colors.onAccent
                                    : context.colors.text,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                            const SizedBox(height: 5),
                            Text(
                              shortDate(trip.start.add(Duration(days: i))),
                              style: TextStyle(
                                color: i == day
                                    ? context.colors.onAccent
                                    : context.colors.muted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ),
            SectionHeading(
              'В своём ритме',
              action: '+ Добавить',
              onAction: addPlace,
            ),
            if (visits.isEmpty)
              EmptyMessage(
                title: 'День для новых открытий',
                message: 'Добавь первое место и начни собирать маршрут.',
                action: FilledButton.icon(
                  onPressed: addPlace,
                  icon: const Icon(Icons.add),
                  label: const Text('Добавить место'),
                ),
              ),
            for (final visit in visits)
              Padding(
                padding: const EdgeInsets.only(bottom: 16),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    SizedBox(
                      width: 49,
                      child: Column(
                        children: [
                          const SizedBox(height: 16),
                          InkWell(
                            onTap: () => _editVisitTime(visit),
                            child: Text(
                              visit.time,
                              style: TextStyle(
                                fontSize: 11,
                                color: context.colors.primary,
                                fontWeight: FontWeight.w700,
                              ),
                            ),
                          ),
                          const SizedBox(height: 12),
                          Container(
                            width: 7,
                            height: 7,
                            decoration: BoxDecoration(
                              color: context.colors.primary,
                              shape: BoxShape.circle,
                            ),
                          ),
                          Container(
                            width: 1,
                            height: 95,
                            color: context.colors.line,
                          ),
                        ],
                      ),
                    ),
                    Expanded(
                      child: Material(
                        color: context.colors.surface,
                        borderRadius: BorderRadius.circular(18),
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () => openPlace(context, visit.place),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              TravelPhoto(
                                visit.place.image,
                                height: 128,
                                width: double.infinity,
                              ),
                              Padding(
                                padding: const EdgeInsets.fromLTRB(
                                  16,
                                  12,
                                  8,
                                  14,
                                ),
                                child: Row(
                                  children: [
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment:
                                            CrossAxisAlignment.start,
                                        children: [
                                          Text(
                                            visit.place.name,
                                            style: Theme.of(context)
                                                .textTheme
                                                .titleMedium,
                                          ),
                                          const SizedBox(height: 6),
                                          Text(
                                            visit.place.duration,
                                            style: Theme.of(context)
                                                .textTheme
                                                .bodySmall,
                                          ),
                                        ],
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Изменить время посещения',
                                      onPressed: () => _editVisitTime(visit),
                                      icon: Icon(
                                        Icons.schedule_outlined,
                                        size: 20,
                                        color: context.colors.muted,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: visit.note.isEmpty
                                          ? 'Добавить заметку к месту'
                                          : 'Изменить заметку к месту',
                                      onPressed: () => _editVisitNote(visit),
                                      icon: Icon(
                                        visit.note.isEmpty
                                            ? Icons.note_add_outlined
                                            : Icons.sticky_note_2_outlined,
                                        size: 20,
                                        color: context.colors.muted,
                                      ),
                                    ),
                                    IconButton(
                                      tooltip: 'Удалить из плана',
                                      onPressed: () =>
                                          state.removeVisit(trip, visit),
                                      icon: Icon(
                                        Icons.close,
                                        size: 18,
                                        color: context.colors.muted,
                                      ),
                                    ),
                                  ],
                                ),
                              ),
                              if (visit.note.isNotEmpty)
                                Padding(
                                  padding: const EdgeInsets.fromLTRB(
                                    16,
                                    0,
                                    16,
                                    14,
                                  ),
                                  child: Text(
                                    visit.note,
                                    maxLines: 2,
                                    overflow: TextOverflow.ellipsis,
                                    style: Theme.of(context)
                                        .textTheme
                                        .bodySmall,
                                  ),
                                ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            const SizedBox(height: 8),
            Text(
              'Оставь немного времени для незапланированного.',
              style: TextStyle(color: context.colors.muted, fontSize: 12),
            ),
          ],
        ],
      ),
    );
  }
}
