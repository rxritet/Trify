import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image_picker/image_picker.dart';
import 'package:trip_planner/core/theme/app_theme.dart';
import 'package:trip_planner/features/planner/data/trip_photo_store.dart';
import 'package:trip_planner/features/planner/domain/trip_photo.dart';
import 'package:trip_planner/features/planner/presentation/screens/trip_album_screen.dart';

class _MemoryPhotos extends Fake implements TripPhotoStore {
  _MemoryPhotos(this.bytes);

  final Uint8List bytes;
  final photos = <TripPhoto>[];

  @override
  Future<List<TripPhoto>> list(String ownerId, String tripId) async =>
      List.of(photos);

  @override
  Future<TripPhoto?> add(
    String ownerId,
    String tripId,
    ImageSource source,
  ) async {
    final photo = TripPhoto(id: 'one', bytes: bytes);
    photos.insert(0, photo);
    return photo;
  }

  @override
  Future<void> delete(String ownerId, String tripId, String photoId) async {
    photos.removeWhere((photo) => photo.id == photoId);
  }
}

void main() {
  testWidgets('album adds and removes a photo on a narrow screen', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final bytes = (await rootBundle.load('assets/images/almaty.jpg')).buffer
        .asUint8List();
    final store = _MemoryPhotos(bytes);
    await tester.pumpWidget(
      MaterialApp(
        theme: AppTheme.dark,
        home: TripAlbumScreen(
          ownerId: 'local-42',
          tripId: 'trip-1',
          tripTitle: 'Тестовая поездка',
          store: store,
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('0 фото'), findsOneWidget);
    await tester.tap(find.text('Из галереи'));
    await tester.pumpAndSettle();
    expect(find.text('1 фото'), findsOneWidget);
    await tester.tap(find.byTooltip('Удалить фото'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Удалить').last);
    await tester.pumpAndSettle();
    expect(find.text('0 фото'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
