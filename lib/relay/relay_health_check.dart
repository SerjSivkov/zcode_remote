import 'dart:io';

/// Early reachability probe for the relay host before opening a WebSocket.
///
/// A failed TCP connect to `host:443` fails fast with a clear "no network"
/// state instead of leaving the UI spinning on `connecting`.
typedef RelayHealthProbe = Future<bool> Function(String host);

Future<bool> defaultRelayHealthCheck(String host, {int timeoutMs = 3000}) async {
  try {
    final socket = await Socket.connect(
      host,
      443,
      timeout: Duration(milliseconds: timeoutMs),
    );
    await socket.close();
    return true;
  } catch (_) {
    return false;
  }
}
