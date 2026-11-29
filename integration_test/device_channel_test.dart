import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('Android battery channel returns a valid percentage', (
    tester,
  ) async {
    const channel = MethodChannel('trify/device');
    final level = await channel.invokeMethod<int>('batteryLevel');
    expect(level, isNotNull);
    expect(level!, inInclusiveRange(0, 100));
  });
}
