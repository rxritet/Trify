import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:trip_planner/core/theme/app_theme.dart';
import 'package:trip_planner/features/auth/data/user_repository.dart';
import 'package:trip_planner/features/auth/presentation/auth_controller.dart';
import 'package:trip_planner/features/auth/presentation/auth_screen.dart';

class _UnusedUserRepository extends Fake implements UserRepository {}

void main() {
  testWidgets('auth screen fits a narrow display in both modes', (
    tester,
  ) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(320, 700);
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    final auth = AuthController(_UnusedUserRepository());
    addTearDown(auth.dispose);

    await tester.pumpWidget(
      AuthScope(
        controller: auth,
        child: MaterialApp(theme: AppTheme.dark, home: const AuthScreen()),
      ),
    );
    await tester.pumpAndSettle();
    expect(
      find.image(
        const AssetImage('assets/branding/trify-avatar-concept-04.png'),
      ),
      findsOneWidget,
    );
    expect(tester.takeException(), isNull);

    await tester.ensureVisible(find.text('Создать аккаунт').last);
    await tester.tap(find.text('Создать аккаунт').last);
    await tester.pumpAndSettle();
    expect(find.text('Имя'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
