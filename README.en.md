<!-- LANGUAGE_SWITCHER -->
[Русский](README.md) · **English** · [中文](README.zh.md)
<!-- /LANGUAGE_SWITCHER -->

# zcode remote

A native mobile client (Flutter) for monitoring and managing
[zcode](https://zcode.z.ai) sessions broadcast from a device to the browser.

> The web remote-control view opens via a link like
> `https://zcode.z.ai/remote/v3?sid=…&hash=…&mid=…`, but it's awkward to use on
> a phone. This app makes viewing comfortable and adds a **native Live mode**
> built directly on top of zcode's real protocol.

> ⚠️ **Unofficial project.** Not affiliated with z.ai. The protocol was
> reconstructed from the public web client and may change at any time.

## Features

- **Session manager** — saves and parses zcode links (`sid`, device, version,
  token issue time), refreshes the token when you paste a fresh link with the
  same `sid`, and keeps history locally.
- **Live mode (native)** — connects directly to the zcode relay over the
  reconstructed protocol and shows a live task list with statuses
  (running / completed / error), the active task, and workspaces. No WebView.
- **WebView mode** — embedded browser with mobile comforts: zoom, fullscreen,
  rotation, pull-to-refresh, open in external browser.
- **RPC bridge** — an implementation of the tunneled VS Code IPC protocol over
  the relay for streaming agent messages, thoughts, diffs, and permission
  requests (transport and channel dictionary are ready; UI is in progress —
  see [TODO.md](TODO.md)).

## How it works

The app talks to the zcode relay server over WebSocket:

1. `wss://zcode.z.ai/ws?mid=<deviceMid>` — connect.
2. `auth_init` → the server replies `auth_challenge` with a `nonce`.
3. The client replies `auth_response` with
   `proof = base64url(HMAC_SHA256(key=hash, "<nonce>|terminal|<sid>"))`.
4. After `auth_ack`, the task list is requested over the `data` channel
   (`workspace-list-request`).
5. To stream a specific task, an RPC bridge is opened
   (`workspace-bridge-open`), carrying the VS Code IPC protocol on top.

All key steps are verified against a live session. The `sid`/`hash`/`mid`
parameters are access credentials — treat the link as a secret.

## Stack

- Flutter 3.44+ / Dart 3.12+
- `flutter_bloc` — state management (Cubit)
- `webview_flutter` — embedded browser
- `web_socket_channel` + `crypto` — native relay client and HMAC auth
- `shared_preferences` — local session storage

## Quick start

```bash
flutter pub get
flutter run
```

Requirements: Flutter SDK (stable channel 3.44+), an Android / iOS device or
emulator.

### Adding a session

1. In the zcode desktop app, enable broadcasting and copy the link.
2. In the app, tap "Add" and paste the link (or it's picked up from the
   clipboard).
3. Tap a card for Live mode; use the card menu for the web interface.

The link token is short-lived. When a session stops opening, copy a fresh link
with the same `sid` — the app refreshes the token while keeping the history.

## Structure

```
lib/
├── main.dart                 # theme, DI, entry point
├── models/                   # ZcodeSession (link parsing)
├── data/                     # SessionRepository (shared_preferences)
├── cubit/                    # SessionsCubit — session list
├── relay/                    # native protocol
│   ├── relay_client.dart     #   WS + HMAC auth
│   ├── rpc_bridge.dart       #   VS Code IPC tunnel
│   ├── ipc_codec.dart        #   binary codec (varint + tags)
│   ├── rpc_dictionary.dart   #   channel/event dictionary
│   ├── live_monitor_cubit.dart
│   └── models/               #   RemoteTask, WorkspaceListSnapshot
├── screens/                  # session list, Live, WebView
├── widgets/                  # session card, add sheet
└── utils/
```

## Tests

```bash
flutter analyze
flutter test
```

## Contributing

Contributions are welcome! See [CONTRIBUTING.md](CONTRIBUTING.md). Ideas and
plans live in [TODO.md](TODO.md).

## License

[MIT](LICENSE) © [SerjSivkov](https://github.com/SerjSivkov)

## Disclaimer

This project is built to conveniently view **your own** zcode sessions. The
link grants full remote control over the device — do not share it with others
and do not add links you don't own. The author is not responsible for how the
app is used.
