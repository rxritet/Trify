import 'dart:typed_data';

class TripPhoto {
  const TripPhoto({required this.id, required this.bytes});

  final String id;
  final Uint8List bytes;
}
