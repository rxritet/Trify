import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trip_planner/core/theme/app_theme.dart';
import 'package:trip_planner/features/auth/data/user_repository.dart';
import 'package:trip_planner/features/auth/domain/app_user.dart';
import 'package:trip_planner/features/auth/presentation/auth_controller.dart';
import 'package:trip_planner/features/auth/presentation/auth_screen.dart';

class _TestUsers extends Fake implements UserRepository {
  @override
  Future<AppUser?> signIn({
    required String email,
    required String password,
  }) async {
    if (email != 'traveler@example.com' || password != 'correct-password') {
      return null;
    }
    return AppUser(
      id: 42,
      plannerOwnerId: 'local-42',
      name: 'Путешественник',
      email: email,
      createdAt: DateTime(2026),
    );
  }
}

void main() {
  testWidgets('traveler sees errors and signs in with correct credentials', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(390, 844);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final auth = AuthController(_TestUsers());
    addTearDown(auth.dispose);
    await tester.pumpWidget(
      AuthScope(
        controller: auth,
        child: MaterialApp(
          theme: AppTheme.dark,
          home: AnimatedBuilder(
            animation: auth,
            builder: (_, _) => auth.user == null
                ? const AuthScreen()
                : const Scaffold(body: Text('Вход выполнен')),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.ensureVisible(find.text('Войти'));
    await tester.tap(find.text('Войти'));
    await tester.pumpAndSettle();
    expect(find.text('Введи корректный email'), findsOneWidget);
    expect(
      find.text('Пароль должен содержать не менее 6 символов'),
      findsOneWidget,
    );

    await tester.enterText(
      find.byType(TextFormField).at(0),
      'traveler@example.com',
    );
    await tester.enterText(find.byType(TextFormField).at(1), 'wrong-password');
    await tester.ensureVisible(find.text('Войти'));
    await tester.tap(find.text('Войти'));
    await tester.pumpAndSettle();
    expect(find.text('Неверный email или пароль.'), findsOneWidget);
    expect(auth.user, isNull);

    await tester.enterText(
      find.byType(TextFormField).at(1),
      'correct-password',
    );
    await tester.ensureVisible(find.text('Войти'));
    await tester.tap(find.text('Войти'));
    await tester.pumpAndSettle();
    expect(find.text('Вход выполнен'), findsOneWidget);
    expect(auth.user?.email, 'traveler@example.com');
  });
}
