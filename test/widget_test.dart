import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/models/zcode_session.dart';

void main() {
  const sampleLink =
      'https://zcode.z.ai/remote/v3?sid=d_F1Q1GWYNPv4YKgVdJW6A1M'
      '&hash=l5V2ISjLZXX7VpTjhu5Y6ppvNChIiVsBDp2aPLNHk4o%3D'
      '&t=1783801549043&mid=29aa594c-ede4-4757-958b-10c3de453ce5'
      '&name=MacBookPro&app_version=3.3.4';

  group('ZcodeSession.tryParse', () {
    test('parses a valid remote link', () {
      final session = ZcodeSession.tryParse(sampleLink);
      expect(session, isNotNull);
      expect(session!.sid, 'd_F1Q1GWYNPv4YKgVdJW6A1M');
      expect(session.deviceName, 'MacBookPro');
      expect(session.deviceId, '29aa594c-ede4-4757-958b-10c3de453ce5');
      expect(session.appVersion, '3.3.4');
      expect(session.issuedAt, isNotNull);
    });

    test('returns null when sid is missing', () {
      expect(ZcodeSession.tryParse('https://zcode.z.ai/remote/v3'), isNull);
    });

    test('returns null for non-url input', () {
      expect(ZcodeSession.tryParse('not a link'), isNull);
      expect(ZcodeSession.tryParse(''), isNull);
    });
  });

  group('refresh & serialization', () {
    test('refreshedFrom keeps identity but updates the token', () {
      final original = ZcodeSession.tryParse(sampleLink)!
          .copyWith(label: 'My Mac');
      final freshLink = sampleLink.replaceFirst(
        't=1783801549043',
        't=1783901549043',
      );
      final fresh = ZcodeSession.tryParse(freshLink)!;

      final merged = original.refreshedFrom(fresh);
      expect(merged.sid, original.sid);
      expect(merged.label, 'My Mac');
      expect(merged.addedAt, original.addedAt);
      expect(merged.issuedAt, fresh.issuedAt);
      expect(merged.url, fresh.url);
    });

    test('round-trips through json', () {
      final session = ZcodeSession.tryParse(sampleLink)!;
      final decoded = ZcodeSession.decodeList(
        ZcodeSession.encodeList([session]),
      );
      expect(decoded, hasLength(1));
      expect(decoded.first.sid, session.sid);
      expect(decoded.first.deviceName, session.deviceName);
    });
  });
}
