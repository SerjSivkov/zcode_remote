import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/utils/relay_diagnostic_log.dart';

void main() {
  test('redacts secrets and bounds ring buffer', () {
    final log = RelayDiagnosticLog(maxEntries: 3);
    log.log('state', {'from': 'idle', 'to': 'paired'});
    log.log('auth', {'hash': 'SECRET', 'proof': 'SECRET2', 'ok': true});
    log.log('data', {'zcode_type': 'rpc-frame'});
    log.log('failure', {'reason': 'no-network'});
    expect(log.lines, hasLength(3));
    expect(log.lines.join(' '), isNot(contains('SECRET')));
    expect(log.lines.join(' '), contains('ok=true'));
    expect(log.lines.join(' '), contains('no-network'));
  });
}
