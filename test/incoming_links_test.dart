import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/utils/incoming_links.dart';

void main() {
  test('normalize accepts plain https links and zcode-remote:// wrappers', () {
    const plain = 'https://zcode.z.ai/remote/v4?sid=d_ABC&mid=dev1&hash=SECRET';
    expect(IncomingLinks.normalize(plain), plain);
    expect(
      IncomingLinks.normalize('zcode-remote://open?url=${Uri.encodeComponent(plain)}'),
      plain,
    );
    expect(IncomingLinks.normalize('zcode-remote://zcode.z.ai/remote/v4?sid=d_ABC'),
      contains('https://zcode.z.ai/remote/v4?sid=d_ABC'));
    expect(IncomingLinks.normalize('not a link'), isNull);
    expect(IncomingLinks.normalize(''), isNull);
  });
}
