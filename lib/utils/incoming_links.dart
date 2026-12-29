import 'dart:async';

import 'package:app_links/app_links.dart';
import 'package:quick_actions/quick_actions.dart';
import 'package:receive_sharing_intent/receive_sharing_intent.dart';

import '../models/zcode_session.dart';

/// Listens for incoming `zcode-remote://` deep links and shared text links
/// (share intent) and emits raw zcode URLs.
class IncomingLinks {
  IncomingLinks({AppLinks? appLinks, Stream<String>? sharedText})
      : _appLinks = appLinks ?? AppLinks(),
        _sharedText = sharedText ?? ReceiveSharingIntent.instance.getMediaStream().map(
              (files) => files
                  .where((f) => f.type == SharedMediaType.text)
                  .map((f) => f.path)
                  .firstWhere((_) => true, orElse: () => ''),
            );

  final AppLinks _appLinks;
  final Stream<String> _sharedText;
  final QuickActions _quickActions = const QuickActions();
  final _controller = StreamController<String>.broadcast();
  Stream<String> get links => _controller.stream;
  StreamSubscription<dynamic>? _uriSub;
  StreamSubscription<String>? _shareSub;

  static String? normalize(String? raw) {
    if (raw == null || raw.trim().isEmpty) return null;
    var text = raw.trim();
    if (text.startsWith('zcode-remote://')) {
      final uri = Uri.tryParse(text);
      if (uri?.host == 'open' && uri?.path == '/last') {
        return 'zcode-remote://open/last';
      }
      final forwarded = uri?.queryParameters['url'] ??
          uri?.queryParameters['link'] ??
          (uri != null && uri.host.isNotEmpty && uri.host != 'open'
              ? 'https://${uri.host}${uri.path}${uri.hasQuery ? '?${uri.query}' : ''}'
              : null);
      if (forwarded != null) text = forwarded;
    }
    return ZcodeSession.tryParse(text) != null ? text : null;
  }

  Future<void> start() async {
    _quickActions.initialize((type) {
      if (type == 'open_last_session') {
        _controller.add('zcode-remote://open/last');
      }
    });
    _quickActions.setShortcutItems([
      const ShortcutItem(
        type: 'open_last_session',
        localizedTitle: 'Open last session',
        icon: 'app_icon',
      ),
    ]);
    final initial = await _appLinks.getInitialLink();
    final link = normalize(initial?.toString());
    if (link != null) _controller.add(link);

    _uriSub = _appLinks.uriLinkStream.listen((uri) {
      final value = normalize(uri.toString());
      if (value != null) _controller.add(value);
    });
    _shareSub = _sharedText.listen((text) {
      final value = normalize(text);
      if (value != null) _controller.add(value);
    });
    final initialShared =
        await ReceiveSharingIntent.instance.getInitialMedia();
    for (final file in initialShared) {
      final value = normalize(file.path);
      if (value != null) _controller.add(value);
    }
  }

  Future<void> dispose() async {
    await _uriSub?.cancel();
    await _shareSub?.cancel();
    await _controller.close();
  }
}
