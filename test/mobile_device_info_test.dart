import 'package:flutter_test/flutter_test.dart';
import 'package:zcode_remote/relay/mobile_device_info.dart';

void main() {
  test('deviceInfo matches web fDr schema', () {
    final info = MobileDeviceInfo(
      appVersion: '4.2.1',
      viewport: (width: 390, height: 844, devicePixelRatio: 3),
      screen: (width: 390, height: 844),
      language: 'ru',
      languages: ['ru_RU'],
      browserPlatform: 'Android',
      timezone: 'Europe/Moscow',
      online: true,
      now: () => 1700000000000,
    );
    final json = info.toJson();
    expect(json['platform'], 'android');
    expect(json['version'], '4.2.1');
    expect(json['name'], 'zcode-remote-mobile');
    expect(json['viewport'], {
      'width': 390,
      'height': 844,
      'devicePixelRatio': 3,
    });
    expect(json['screen'], {'width': 390, 'height': 844});
    expect(json['language'], 'ru');
    expect(json['languages'], ['ru_RU']);
    expect(json['timezone'], 'Europe/Moscow');
    expect(json['online'], isTrue);
    expect(json['updatedAt'], 1700000000000);
  });

  test('capture returns viewport and locale fields', () {
    final info = MobileDeviceInfo.capture(appVersion: '1.2.0');
    expect(info.toJson()['version'], '1.2.0');
    expect(info.toJson()['viewport'], isA<Map>());
    expect(info.toJson()['language'], isNotEmpty);
  });
}
