import 'dart:io';
import 'dart:ui';

/// Builds the `deviceInfo` payload sent with `mobile-view-state-update`
/// (web `fDr` in `/remote/v4/4.2.1/`).
///
/// The desktop uses viewport / screen / locale / online fields to adapt
/// remote-control hints for the connected phone.
class MobileDeviceInfo {
  MobileDeviceInfo({
    required this.appVersion,
    String? platform,
    this.viewport,
    this.screen,
    this.language,
    this.languages = const [],
    this.browserPlatform,
    this.timezone,
    this.online,
    int Function()? now,
  })  : platform = platform ?? (Platform.isIOS ? 'ios' : 'android'),
        _now = now ?? (() => DateTime.now().millisecondsSinceEpoch);

  final String appVersion;
  final String platform;
  final ({double width, double height, double devicePixelRatio})? viewport;
  final ({double width, double height})? screen;
  final String? language;
  final List<String> languages;
  final String? browserPlatform;
  final String? timezone;
  final bool? online;
  final int Function() _now;

  /// Captures the current Flutter view / window metrics.
  static MobileDeviceInfo capture({
    required String appVersion,
    int Function()? now,
  }) {
    final view = PlatformDispatcher.instance.views.firstOrNull;
    final size = view?.physicalSize;
    final dpr = view?.devicePixelRatio ?? 1.0;
    double? width = size?.width;
    double? height = size?.height;
    if (width != null && height != null && dpr > 0 && view != null) {
      // Web `fDr` reports CSS viewport pixels, not physical pixels.
      width /= dpr;
      height /= dpr;
    }
    final locale = PlatformDispatcher.instance.locale;
    return MobileDeviceInfo(
      appVersion: appVersion,
      viewport: width != null && height != null
          ? (width: width, height: height, devicePixelRatio: dpr)
          : null,
      language: locale.languageCode,
      languages: [locale.toString()],
      browserPlatform: Platform.isIOS ? 'iOS' : 'Android',
      timezone: DateTime.now().timeZoneName,
      online: true,
      now: now,
    );
  }

  Map<String, dynamic> toJson() => {
        'platform': platform,
        'version': appVersion.isEmpty ? 'mobile' : appVersion,
        'name': 'zcode-remote-mobile',
        'browserPlatform': ?browserPlatform,
        'viewport': viewport == null
            ? null
            : {
                'width': viewport!.width,
                'height': viewport!.height,
                'devicePixelRatio': viewport!.devicePixelRatio,
              },
        'screen': screen == null
            ? null
            : {'width': screen!.width, 'height': screen!.height},
        'language': ?language,
        'languages': languages,
        'timezone': ?timezone,
        'online': ?online,
        'updatedAt': _now(),
      };
}
