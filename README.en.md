<!-- LANGUAGE_SWITCHER -->
[Русский](README.md) · **English** · [中文](README.zh.md)
<!-- /LANGUAGE_SWITCHER -->

# ZCode Remote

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
  same `sid`, and keeps history locally. QR scan and clipboard paste supported.
- **Live mode (native)** — connects directly to the zcode relay and shows
  tasks/workspaces in the web remote-control style: statuses
  (running / completed / error), **By workspace** or **Timeline** organize,
  Created/Updated sort, collapse-all, refresh. «+» opens a new Task chat with
  mode / model / thoughtLevel controls. Tap a task to open native chat.
  No WebView.
- **Native chat** — streams agent messages (text / reasoning / tool), markdown,
  highlighted diffs, and a changed-files summary; follow-up from the phone;
  header (workspace, git branch, task menu); side pane with git changes;
  action bar under replies (copy / like / dislike / fork). History is
  projected like the web UI (model-only reminders hidden).
- **WebView mode** — embedded browser with mobile comforts: zoom, fullscreen,
  rotation, pull-to-refresh, open in external browser.
- **zai theme** — light / dark / system (matching the site), switcher on the
  sessions screen; `theme-zai-*` palette via `ZaiColors`.
- **Localization** — English, Russian, Chinese (+ follow system); language
  switcher on the sessions screen (`lib/l10n/`, `flutter gen-l10n`).
- **About** — version, MIT license, terms, GitHub, donate, update check via
  GitHub Releases.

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
- `shared_preferences` — local session storage, theme and language preference
- `flutter_localizations` + `intl` — i18n (en / ru / zh)
- `mobile_scanner` — QR scan for broadcast links
- `package_info_plus` / `url_launcher` / `share_plus` — version, links, share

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
├── main.dart                 # ThemeController, LocaleController, DI
├── theme/                    # ZaiColors (ThemeExtension), ThemeController
├── l10n/                     # ARB (en/ru/zh), AppLocalizations, LocaleController
├── models/                   # ZcodeSession (link parsing)
├── data/                     # SessionRepository (shared_preferences)
├── cubit/                    # SessionsCubit — session list
├── relay/                    # native protocol
│   ├── relay_client.dart     #   WS + HMAC auth
│   ├── rpc_bridge.dart       #   VS Code IPC tunnel
│   ├── ipc_codec.dart        #   binary codec (varint + tags)
│   ├── rpc_dictionary.dart   #   channel/event dictionary
│   ├── live_monitor_cubit.dart
│   ├── chat_cubit.dart       #   chat stream / MessageStore
│   ├── message_projection.dart # web-like history filtering
│   ├── git_service.dart      #   branches, changes, diffs
│   ├── task_service.dart     #   rename/archive/feedback RPC
│   ├── session_service.dart  #   session fork
│   └── models/               #   RemoteTask, WorkspaceGroup, ChatMessage…
├── screens/                  # sessions, Live, chat, new chat, WebView, QR
├── widgets/                  # composer, side pane, action bar, task menu…
└── utils/                    # markdown, task_organize, update_checker…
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
