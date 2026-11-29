import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../domain/trip_photo.dart';

class TripPhotoStore {
  final _preferences = SharedPreferencesAsync();
  final _picker = ImagePicker();

  String _key(String ownerId, String tripId) =>
      'trify_album_${sha256.convert(utf8.encode(jsonEncode([ownerId, tripId])))}';

  Future<List<TripPhoto>> list(String ownerId, String tripId) async {
    final raw = await _preferences.getString(_key(ownerId, tripId));
    if (raw == null) return [];
    final entries = jsonDecode(raw) as List;
    return entries.map((entry) {
      final value = entry as Map<String, dynamic>;
      return TripPhoto(
        id: value['id'] as String,
        bytes: base64Decode(value['bytes'] as String),
      );
    }).toList();
  }

  Future<TripPhoto?> add(
    String ownerId,
    String tripId,
    ImageSource source,
  ) async {
    final photos = await list(ownerId, tripId);
    if (photos.length >= 8) {
      throw StateError('В web-альбоме можно сохранить до 8 фото.');
    }
    final picked = await _picker.pickImage(
      source: ImageSource.gallery,
      maxWidth: 1000,
      imageQuality: 65,
    );
    if (picked == null) return null;
    final bytes = await picked.readAsBytes();
    if (bytes.lengthInBytes > 450000) {
      throw StateError('Для web-альбома выбери фото меньшего размера.');
    }
    final photo = TripPhoto(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      bytes: bytes,
    );
    photos.insert(0, photo);
    await _write(ownerId, tripId, photos);
    return photo;
  }

  Future<void> delete(String ownerId, String tripId, String photoId) async {
    final photos = await list(ownerId, tripId);
    photos.removeWhere((photo) => photo.id == photoId);
    await _write(ownerId, tripId, photos);
  }

  Future<void> _write(String ownerId, String tripId, List<TripPhoto> photos) =>
      _preferences.setString(
        _key(ownerId, tripId),
        jsonEncode([
          for (final photo in photos)
            {'id': photo.id, 'bytes': base64Encode(photo.bytes)},
        ]),
      );

  Future<Uint8List?> load(String ownerId, String tripId) async => null;
  Future<Uint8List?> capture(String ownerId, String tripId) async => null;
  Future<void> recover() async {}
}
