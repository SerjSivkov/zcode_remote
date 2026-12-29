import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:zcode_remote/utils/diagnostics_collector.dart';

void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  test('opt-in gating and secret scrubbing', () async {
    final prefs = await SharedPreferences.getInstance();
    final collector = DiagnosticsCollector(prefs);
    collector.record('ignored', {'hash': 'SECRET'});
    expect(collector.events, isEmpty);

    await collector.setTelemetryEnabled(true);
    collector.record('open', {'hash': 'SECRET', 'sid': 'd_ABC'});
    expect(collector.events, hasLength(1));
    expect(collector.events.single['sid'], 'd_ABC');
    expect(collector.events.single.containsKey('hash'), isFalse);
    expect(collector.exportReport(), isNot(contains('SECRET')));
  });
}
