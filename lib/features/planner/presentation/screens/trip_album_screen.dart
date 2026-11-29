import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/widgets/travel_widgets.dart';
import '../../data/trip_photo_store.dart';
import '../../domain/trip_photo.dart';

class TripAlbumScreen extends StatefulWidget {
  const TripAlbumScreen({
    super.key,
    required this.ownerId,
    required this.tripId,
    required this.tripTitle,
    this.store,
  });

  final String ownerId, tripId, tripTitle;
  final TripPhotoStore? store;

  @override
  State<TripAlbumScreen> createState() => _TripAlbumScreenState();
}

class _TripAlbumScreenState extends State<TripAlbumScreen> {
  late final TripPhotoStore _store;
  List<TripPhoto> _photos = [];
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _store = widget.store ?? TripPhotoStore();
    _reload();
  }

  Future<void> _reload() async {
    try {
      final photos = await _store.list(widget.ownerId, widget.tripId);
      if (mounted) setState(() => _photos = photos);
    } catch (_) {
      if (mounted) showMessage(context, 'Не удалось открыть фотоальбом.');
    }
  }

  Future<void> _add(ImageSource source) async {
    setState(() => _busy = true);
    try {
      final photo = await _store.add(widget.ownerId, widget.tripId, source);
      if (photo != null) await _reload();
    } on StateError catch (error) {
      if (mounted) showMessage(context, error.message);
    } catch (_) {
      if (mounted) showMessage(context, 'Не удалось добавить фото.');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _delete(TripPhoto photo) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Удалить фото?'),
        content: const Text('Фото будет удалено из альбома этой поездки.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Отмена'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Удалить'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    try {
      await _store.delete(widget.ownerId, widget.tripId, photo.id);
      await _reload();
    } catch (_) {
      if (mounted) showMessage(context, 'Не удалось удалить фото.');
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(title: const Text('Фотоальбом поездки')),
    body: SafeArea(
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          Text(widget.tripTitle, style: Theme.of(context).textTheme.titleLarge),
          const SizedBox(height: 8),
          Text('${_photos.length} фото'),
          const SizedBox(height: 16),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: [
              OutlinedButton.icon(
                onPressed: _busy ? null : () => _add(ImageSource.gallery),
                icon: const Icon(Icons.photo_library_outlined),
                label: const Text('Из галереи'),
              ),
              if (!kIsWeb && defaultTargetPlatform == TargetPlatform.android)
                OutlinedButton.icon(
                  onPressed: _busy ? null : () => _add(ImageSource.camera),
                  icon: const Icon(Icons.photo_camera_outlined),
                  label: const Text('Сделать фото'),
                ),
            ],
          ),
          const SizedBox(height: 16),
          if (_busy) const LinearProgressIndicator(),
          if (_photos.isEmpty)
            const EmptyMessage(
              title: 'Пока без фотографий',
              message: 'Добавь снимки поездки из галереи или камеры.',
              icon: Icons.photo_library_outlined,
            )
          else
            LayoutBuilder(
              builder: (context, constraints) => GridView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: constraints.maxWidth < 500 ? 2 : 3,
                  mainAxisSpacing: 10,
                  crossAxisSpacing: 10,
                ),
                itemCount: _photos.length,
                itemBuilder: (context, index) {
                  final photo = _photos[index];
                  return Stack(
                    fit: StackFit.expand,
                    children: [
                      InkWell(
                        onTap: () => showDialog<void>(
                          context: context,
                          builder: (_) => Dialog(
                            child: InteractiveViewer(
                              child: Image.memory(photo.bytes),
                            ),
                          ),
                        ),
                        child: ClipRRect(
                          borderRadius: BorderRadius.circular(14),
                          child: Image.memory(photo.bytes, fit: BoxFit.cover),
                        ),
                      ),
                      Positioned(
                        top: 4,
                        right: 4,
                        child: IconButton.filledTonal(
                          tooltip: 'Удалить фото',
                          onPressed: () => _delete(photo),
                          icon: const Icon(Icons.delete_outline),
                        ),
                      ),
                    ],
                  );
                },
              ),
            ),
        ],
      ),
    ),
  );
}
