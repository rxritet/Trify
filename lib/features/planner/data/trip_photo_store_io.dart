import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path/path.dart' as path;
import 'package:path_provider/path_provider.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/trip_photo.dart';

class TripPhotoStore {
  static const _pendingKey = 'trify_pending_trip_photo';
  late final _preferences = SharedPreferencesAsync();
  final _picker = ImagePicker();

  String _photoId(String ownerId, String tripId) =>
      sha256.convert(utf8.encode(jsonEncode([ownerId, tripId]))).toString();

  Future<File> _file(String id) async {
    final directory = await getApplicationDocumentsDirectory();
    return File(path.join(directory.path, 'trip_photo_$id.jpg'));
  }

  Future<Uint8List?> load(String ownerId, String tripId) async {
    final file = await _file(_photoId(ownerId, tripId));
    return await file.exists() ? file.readAsBytes() : null;
  }

  Future<List<TripPhoto>> list(String ownerId, String tripId) async {
    final id = _photoId(ownerId, tripId);
    final directory = await getApplicationDocumentsDirectory();
    final files = await directory
        .list()
        .where(
          (entry) =>
              entry is File &&
              path.basename(entry.path).startsWith('trip_album_${id}_') &&
              entry.path.endsWith('.jpg'),
        )
        .cast<File>()
        .toList();
    files.sort((a, b) => b.path.compareTo(a.path));
    final photos = <TripPhoto>[];
    for (final file in files) {
      photos.add(
        TripPhoto(
          id: path.basenameWithoutExtension(file.path).split('_').last,
          bytes: await file.readAsBytes(),
        ),
      );
    }
    final cover = await load(ownerId, tripId);
    if (cover != null) photos.add(TripPhoto(id: 'cover', bytes: cover));
    return photos;
  }

  Future<TripPhoto?> add(
    String ownerId,
    String tripId,
    ImageSource source,
  ) async {
    final id = DateTime.now().microsecondsSinceEpoch.toString();
    final key = '${_photoId(ownerId, tripId)}_$id';
    await _preferences.setString(_pendingKey, 'album_$key');
    try {
      final picked = await _picker.pickImage(
        source: source,
        maxWidth: 1600,
        imageQuality: 75,
      );
      if (picked == null) return null;
      final bytes = await picked.readAsBytes();
      await _saveAlbum(key, bytes);
      return TripPhoto(id: id, bytes: bytes);
    } finally {
      await _preferences.remove(_pendingKey);
    }
  }

  Future<void> _saveAlbum(String key, Uint8List bytes) async {
    final directory = await getApplicationDocumentsDirectory();
    final file = File(path.join(directory.path, 'trip_album_$key.jpg'));
    await file.writeAsBytes(bytes, flush: true);
  }

  Future<void> delete(String ownerId, String tripId, String photoId) async {
    if (photoId == 'cover') {
      final file = await _file(_photoId(ownerId, tripId));
      if (await file.exists()) await file.delete();
      return;
    }
    if (!RegExp(r'^\d+$').hasMatch(photoId)) return;
    final directory = await getApplicationDocumentsDirectory();
    final file = File(
      path.join(
        directory.path,
        'trip_album_${_photoId(ownerId, tripId)}_$photoId.jpg',
      ),
    );
    if (await file.exists()) await file.delete();
  }

  Future<Uint8List?> capture(String ownerId, String tripId) async {
    final id = _photoId(ownerId, tripId);
    await _preferences.setString(_pendingKey, id);
    try {
      final photo = await _picker.pickImage(
        source: ImageSource.camera,
        maxWidth: 1920,
        imageQuality: 85,
      );
      if (photo == null) {
        await _preferences.remove(_pendingKey);
        return null;
      }
      final bytes = await _save(id, photo);
      await _preferences.remove(_pendingKey);
      return bytes;
    } on Exception {
      await _preferences.remove(_pendingKey);
      rethrow;
    }
  }

  Future<Uint8List> _save(String id, XFile photo) async {
    final destination = await _file(id);
    final temp = File('${destination.path}.tmp');
    await photo.saveTo(temp.path);
    final bytes = await temp.readAsBytes();
    await temp.rename(destination.path);
    return bytes;
  }

  Future<void> recover() async {
    final id = await _preferences.getString(_pendingKey);
    final result = await _picker.retrieveLostData();
    if (id == null) return;
    final files = result.files;
    if (files != null && files.isNotEmpty) {
      if (id.startsWith('album_')) {
        await _saveAlbum(id.substring(6), await files.first.readAsBytes());
      } else {
        await _save(id, files.first);
      }
    }
    await _preferences.remove(_pendingKey);
  }
}
