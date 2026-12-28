import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/relay_backoff.dart';

void main() {
  group('RelayBackoff', () {
    test('doubles base delay up to maxMs with deterministic jitter', () {
      final backoff = RelayBackoff(
        initialMs: 500,
        maxMs: 10000,
        jitter: 0.2,
        random: () => 0.5, // zero jitter offset
      );
      expect(backoff.nextDelay(), 500);
      expect(backoff.nextDelay(), 1000);
      expect(backoff.nextDelay(), 2000);
      expect(backoff.nextDelay(), 4000);
      expect(backoff.nextDelay(), 8000);
      expect(backoff.nextDelay(), 10000);
      expect(backoff.nextDelay(), 10000);
      backoff.reset();
      expect(backoff.nextDelay(), 500);
    });

    test('applies ±20% jitter around the base', () {
      final low = RelayBackoff(
        initialMs: 1000,
        maxMs: 10000,
        jitter: 0.2,
        random: () => 0.0,
      );
      final high = RelayBackoff(
        initialMs: 1000,
        maxMs: 10000,
        jitter: 0.2,
        random: () => 1.0,
      );
      expect(low.nextDelay(), 800);
      expect(high.nextDelay(), 1200);
    });

    test('bridge rebuild retry ladder matches web v4.2.1', () {
      expect(
        List.generate(5, RelayBackoff.bridgeRebuildDelay),
        [1000, 2000, 5000, null, null],
      );
    });
  });

  group('RelayHeartbeat', () {
    test('sends pair_status_query immediately and on interval', () async {
      var pings = 0;
      var acks = 0;
      final heartbeat = RelayHeartbeat(
        onPing: () => pings++,
        onTimeout: () => acks++,
        intervalMs: 15,
        ackTimeoutMs: 100,
        random: () => 0.5,
      );
      heartbeat.start();
      expect(pings, 1);
      heartbeat.acknowledged();
      await Future<void>.delayed(const Duration(milliseconds: 40));
      expect(pings, greaterThanOrEqualTo(2));
      expect(acks, 0);
      heartbeat.stop();
    });

    test('invokes onTimeout and stops when ACK is missing', () async {
      var pings = 0;
      var timeouts = 0;
      final heartbeat = RelayHeartbeat(
        onPing: () => pings++,
        onTimeout: () => timeouts++,
        intervalMs: 500,
        ackTimeoutMs: 15,
      );
      heartbeat.start();
      await Future<void>.delayed(const Duration(milliseconds: 45));
      expect(timeouts, 1);
      expect(heartbeat.isRunning, isFalse);
      expect(pings, 1);
    });
  });
}
