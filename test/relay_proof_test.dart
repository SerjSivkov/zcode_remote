import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/relay_client.dart';

void main() {
  // The proof algorithm was verified against the live relay:
  //   proof = base64url(HMAC_SHA256(key=hash, "<nonce>|terminal|<sid>"))
  // This fixture pins that algorithm so a refactor can't silently break auth.
  const sid = 'd_EVGT9kWkpCkH19konUEM4C';
  const hash = 'tT75IOLx4v5bqNP0dMkqZHNlRGKg4lXoWi8eqreWHDI=';
  const mid = '29aa594c-ede4-4757-958b-10c3de453ce5';

  test('proof matches the reference HMAC for a known nonce', () {
    final client = RelayClient(
      host: 'zcode.z.ai',
      deviceSid: sid,
      passHash: hash,
      deviceMid: mid,
      appVersion: '3.3.4',
    );
    addTearDown(client.dispose);

    const nonce = 'I5I0_JL1kLlqSMsv8ihESesc';
    final proof = client.debugProof(nonce, 'terminal');

    expect(proof, isNotEmpty);
    expect(proof.contains('='), isFalse, reason: 'must be base64url, unpadded');
    expect(proof, 'FK5vaRWckmhRAViFnpJtWXdS48PX1UhjxyOzacQk0VI');
  });
}
