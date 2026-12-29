import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/models/zcode_session.dart';
import 'package:zcode_remote/utils/session_organization.dart';

void main() {
  ZcodeSession session(String sid, String mid, {bool archived = false}) =>
      ZcodeSession(
        sid: sid,
        url: 'https://zcode.z.ai/remote/v4?sid=$sid&mid=$mid&name=Mac',
        deviceName: 'Mac',
        deviceId: mid,
        appVersion: '4.2.1',
        hash: '',
        issuedAt: DateTime.now().subtract(const Duration(hours: 2)),
        addedAt: DateTime.now(),
        lastOpenedAt: null,
        archived: archived,
      );

  test('filter supports query, archived and device group', () {
    final sessions = [session('s1', 'm1'), session('s2', 'm2', archived: true)];
    expect(SessionOrganization.filter(sessions: sessions, query: ''), hasLength(1));
    expect(
      SessionOrganization.filter(sessions: sessions, query: '', showArchived: true),
      hasLength(2),
    );
    expect(SessionOrganization.filter(sessions: sessions, query: 's2', showArchived: true), hasLength(1));
    expect(
      SessionOrganization.filter(sessions: sessions, query: '', deviceGroup: 'm1'),
      hasLength(1),
    );
  });

  test('groupByDevice and duplicatesForDevice work by mid', () {
    final sessions = [session('s1', 'm1'), session('s2', 'm1')];
    expect(SessionOrganization.groupByDevice(sessions).keys, ['m1']);
    expect(SessionOrganization.duplicatesForDevice(sessions, sessions.first), [
      sessions.last,
    ]);
  });

  test('encode/decode export round-trips sessions', () {
    final sessions = [session('s1', 'm1')];
    final decoded = SessionOrganization.decodeImport(
      SessionOrganization.encodeExport(sessions),
    );
    expect(decoded.single.sid, 's1');
    expect(decoded.single.archived, isFalse);
  });

  test('ttlRemaining reports positive before 24h and zero after', () {
    expect(session('s1', 'm1').ttlRemaining!.inHours, 21);
    final expired = ZcodeSession.tryParse(
      'https://zcode.z.ai/remote/v4?sid=s1&t=1000',
    )!;
    expect(expired.ttlRemaining, Duration.zero);
  });
}
