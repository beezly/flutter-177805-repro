import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';
import 'package:p3_decode_repro/benchmark.dart';

void main() {
  final binding = IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('decode benchmark', (tester) async {
    late String result;
    await tester.runAsync(() async => result = await runAll());
    binding.reportData = {'markdown': result};
  }, timeout: const Timeout(Duration(minutes: 10)));
}
