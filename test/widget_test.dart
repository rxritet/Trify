import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trip_planner/features/auth/data/user_repository.dart';
import 'package:trip_planner/features/auth/domain/app_user.dart';
import 'package:trip_planner/features/auth/presentation/auth_controller.dart';
import 'package:trip_planner/features/planner/data/demo_places_repository.dart';
import 'package:trip_planner/features/planner/presentation/planner_state.dart';
import 'package:trip_planner/features/planner/presentation/screens/trip_screen.dart';
import 'package:trip_planner/main.dart';

class _TestUsers extends Fake implements UserRepository {
  @override
  Future<AppUser?> signIn({
    required String email,
    required String password,
  }) async => AppUser(
    id: 42,
    plannerOwnerId: 'local-42',
    name: 'Тестовый пользователь',
    email: email,
    createdAt: DateTime(2026, 1, 1),
  );
}

void main() {
  testWidgets('an empty account can create a place from home', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      TrifyApp(
        placesRepository: const DemoPlacesRepository(),
        plannerState: PlannerState(trips: [], favorites: {}),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('Пока нет поездок'), findsOneWidget);
    await tester.ensureVisible(find.text('Создать своё место'));
    await tester.tap(find.text('Создать своё место'));
    await tester.pumpAndSettle();
    expect(find.text('Сохранить место'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  Future<void> start(WidgetTester tester, Size size) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = size;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(
      const TrifyApp(placesRepository: DemoPlacesRepository()),
    );
    await tester.pumpAndSettle();
  }

  for (final size in [
    const Size(320, 700),
    const Size(390, 844),
    const Size(844, 390),
    const Size(1024, 768),
  ]) {
    testWidgets('main sections fit ${size.width} x ${size.height}', (
      tester,
    ) async {
      await start(tester, size);
      expect(find.text('trify'), findsOneWidget);
      expect(tester.takeException(), isNull);
      for (final section in ['Открывать', 'Поездки', 'Профиль', 'Главная']) {
        await tester.ensureVisible(find.text(section));
        await tester.tap(find.text(section));
        await tester.pumpAndSettle();
        expect(tester.takeException(), isNull, reason: section);
      }
    });
  }

  testWidgets('search empty state can be reset', (tester) async {
    await start(tester, const Size(390, 844));
    await tester.tap(find.text('Открывать'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Несуществующее место');
    await tester.pump(const Duration(milliseconds: 500));
    await tester.pumpAndSettle();
    expect(find.text('Место не найдено'), findsOneWidget);
    await tester.tap(find.text('Сбросить фильтры'));
    await tester.pumpAndSettle();
    expect(find.text('Мест: 3'), findsOneWidget);
    expect(find.text('Место не найдено'), findsNothing);
  });

  testWidgets('saved places stay consistent across sections', (tester) async {
    await start(tester, const Size(390, 844));
    await tester.tap(find.byTooltip('Сохранённые места'));
    await tester.pumpAndSettle();
    expect(find.text('Мест: 1'), findsOneWidget);
    await tester.tap(find.byTooltip('Убрать из избранного').first);
    await tester.pumpAndSettle();
    expect(find.text('Пока ничего не сохранено'), findsOneWidget);
    await tester.tap(find.text('Профиль'));
    await tester.pumpAndSettle();
    expect(find.text('0'), findsOneWidget);
  });

  testWidgets('different places can be added to the same day', (tester) async {
    await start(tester, const Size(390, 844));
    await tester.tap(find.text('Поездки'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Выше только горы'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('+ Добавить'));
    await tester.tap(find.text('+ Добавить'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Чарынский каньон').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Прогулка по Астане').last);
    await tester.pumpAndSettle();
    await tester.tap(find.text('Добавить выбранные'));
    await tester.pumpAndSettle();
    expect(find.text('Чарынский каньон'), findsOneWidget);
    expect(find.text('Прогулка по Астане'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('place note, trip summary and album open from a trip', (
    tester,
  ) async {
    await start(tester, const Size(390, 844));
    await tester.tap(find.text('Поездки'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Выше только горы'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.byTooltip('Добавить заметку к месту'));
    await tester.tap(find.byTooltip('Добавить заметку к месту'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Встретить рассвет');
    await tester.tap(find.text('Сохранить заметку'));
    await tester.pumpAndSettle();
    expect(find.text('Встретить рассвет'), findsOneWidget);
    await tester.ensureVisible(find.text('Итоги путешествия'));
    await tester.tap(find.text('Итоги путешествия'));
    await tester.pumpAndSettle();
    expect(find.textContaining('Встретить рассвет'), findsOneWidget);
    await tester.tap(find.text('Добавить итоги'));
    await tester.pumpAndSettle();
    await tester.enterText(find.byType(TextField), 'Лучшее путешествие года');
    await tester.tap(find.text('Сохранить итоги'));
    await tester.pumpAndSettle();
    expect(find.text('Лучшее путешествие года'), findsOneWidget);
  });

  testWidgets('trip routes retain the signed-in photo owner', (tester) async {
    final auth = AuthController(_TestUsers());
    await auth.signIn('test@trify.local', 'password');
    await tester.pumpWidget(
      TrifyApp(
        placesRepository: const DemoPlacesRepository(),
        authController: auth,
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text('Поездки'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Выше только горы'));
    await tester.pumpAndSettle();
    final owner = AuthScope.maybeOf(tester.element(find.byType(TripScreen)))
        ?.user
        ?.plannerOwnerId;
    expect(owner, 'local-42');
  });

  testWidgets('trip has different days and validates an empty form', (
    tester,
  ) async {
    await start(tester, const Size(390, 844));
    await tester.tap(find.text('Поездки'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Выше только горы'));
    await tester.pumpAndSettle();
    await tester.scrollUntilVisible(
      find.text('День 3'),
      150,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(find.text('День 3'));
    await tester.pumpAndSettle();
    expect(find.text('День для новых открытий'), findsOneWidget);
    await tester.tap(find.byType(BackButton));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Новая поездка'));
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Создать поездку'));
    await tester.tap(find.text('Создать поездку'));
    await tester.pumpAndSettle();
    expect(find.text('Придумай название поездки'), findsOneWidget);
    expect(find.text('Укажи направление'), findsOneWidget);
    expect(find.text('Выбери даты поездки'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
