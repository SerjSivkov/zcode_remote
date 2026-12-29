import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/mobile_diagnostics.dart';

void main() {
  test('pairStatus deduplicates by state:pairStatus', () {
    final sent = <Map<String, dynamic>>[];
    final reporter = MobileDiagnosticReporter(sent.add, now: () => 1000);
    reporter.pairStatus(state: 'paired', pairStatus: 'matched');
    reporter.pairStatus(state: 'paired', pairStatus: 'matched');
    reporter.pairStatus(state: 'waiting', pairStatus: 'waiting');
    expect(sent, hasLength(2));
    expect(sent.first['zcode_type'], 'mobile-diagnostic');
    expect(sent.first['event'], 'pair-status');
    expect(sent.first['pairStatus'], 'matched');
    expect(sent.last['pairStatus'], 'waiting');
  });

  test('visibility tracks hiddenDurationMs on resume', () {
    var clock = 1000;
    final sent = <Map<String, dynamic>>[];
    final reporter = MobileDiagnosticReporter(sent.add, now: () => clock);
    reporter.setVisibility(false, state: 'reconnecting');
    clock += 5000;
    reporter.setVisibility(true, state: 'paired');
    expect(sent.last['visibilityState'], 'visible');
    expect(sent.last['hiddenDurationMs'], 5000);
  });

  test('failure includes reason and message', () {
    final sent = <Map<String, dynamic>>[];
    final reporter = MobileDiagnosticReporter(sent.add, now: () => 1000);
    reporter.failure(state: 'error', reason: 'no-network', message: 'offline');
    expect(sent.single['event'], 'failure');
    expect(sent.single['failureReason'], 'no-network');
    expect(sent.single['failureMessage'], 'offline');
  });
}
