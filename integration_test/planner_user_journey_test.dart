import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:trip_planner/features/planner/data/planner_repository.dart';

import '../test/support/planner_user_journey.dart';

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('traveler can save and reopen a trip on the device', (
    tester,
  ) async {
    final owner = 'integration_${DateTime.now().microsecondsSinceEpoch}';
    final preferences = SharedPreferencesAsync();
    final store = PlannerRepository(ownerId: owner, preferences: preferences);
    try {
      await runPlannerUserJourney(tester, store);
    } finally {
      await tester.runAsync(
        () => preferences.remove('trify_planner_v2_$owner'),
      );
    }
  });
}
