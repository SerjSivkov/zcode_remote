import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/relay_backoff.dart';

void main() {
  test('bridge rebuild retry ladder follows web [1s, 2s, 5s] then stops', () {
    expect(
      List.generate(5, RelayBackoff.bridgeRebuildDelay),
      [1000, 2000, 5000, null, null],
    );
  });
}
