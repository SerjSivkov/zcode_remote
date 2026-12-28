<!-- LANGUAGE_SWITCHER -->
[Русский](README.md) · **English** · [中文](README.zh.md)
<!-- /LANGUAGE_SWITCHER -->

# ZCode Remote

A native mobile client (Flutter) for monitoring and managing
[zcode](https://zcode.z.ai) sessions broadcast from a device to the browser.

> The web remote-control view opens via a link like
> `https://zcode.z.ai/remote/v4?sid=…&mid=…&name=…&app_version=4.2.1`
> (older links may use `/remote/v3`), but it's awkward to use on a phone.
> This app makes viewing comfortable and adds a **native Live mode** built
> directly on top of zcode's real v4.2.1 protocol.

> ⚠️ **Unofficial project.** Not affiliated with z.ai. The protocol was
> reconstructed from the public web client and may change at any time.

## Features

- **Session manager** — saves and parses zcode links (`sid`, device, version,
  token issue time), refreshes the token when you paste a fresh link with the
  same `sid`, and keeps history locally. QR scan and clipboard paste supported.
- **Live mode (native)** — connects directly to the zcode relay and shows
  tasks/workspaces in the web remote-control style: statuses
  (running / completed / error), **By workspace** or **Timeline** organize,
  Created/Updated sort, collapse-all, task search, archive filter, task-status
  notifications, refresh. «+» opens a new Task chat with mode / model /
  thoughtLevel controls. Tap a task to open native chat. No WebView.
- **Native chat** — streams agent messages (text / reasoning / tool), markdown,
  highlighted diffs, and a changed-files summary; follow-up from the phone,
  last-request editing (`editUserQuery`), stop generation, history pagination;
  permission / user-input responses (`pendingInteractions`) via a sticky banner;
  activity card (goal, workflow runs, background works); token/cache/cost usage;
  V4 chunked attachments; conversation share links; header (workspace, git
  branch, task menu); side pane with git changes; action bar under replies
  (copy / like / dislike / fork). History is projected like the web UI
  (model-only reminders hidden).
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
   (`workspace-bridge-open` with `terminalClientSessionId`, `requestId`,
   `bridgeGeneration`, `recoveryId`), carrying the VS Code IPC protocol over
   the reliable v4 `rpc-frame` transport.
6. `rpc-frame` splits an IPC body into physical frames of at most 1 MiB
   (up to 16 MiB per message, 64 fragments), verifies CRC-32, assigns global
   `seq` / logical `messageSeq`, and acknowledges each completed message with
   `rpc-frame-ack`. Outbound frames stay in a replay buffer and are resent on
   reconnect; saturation (>1 MiB) applies backpressure, and sequence/checksum
   violations or the 45 s grace timeout degrade the bridge with a clear reason.
7. Relay lifecycle matches web v4.2.1: `pair_status_query` heartbeat every
   10 s with a 3 s ACK timeout, exponential reconnect backoff (0.5 → 10 s,
   20 % jitter), `waiting_terminal`, `desktopOfflineGraceMs` (15 s), and
   `waitingTimeoutMs` (30 s).
8. Interactive commands (`resolveInteraction`, `stop`, `editUserQuery`,
   `pauseGoal` / `resumeGoal`, `cancelBackgroundWork`, `setFollowupMode`,
   `sendConversationCommandV4`) travel in a V4 command envelope over
   `zcode-agent` (`commandId` / `clientId` / `issuedAt`). Attachments use
   `attachmentBeginV4` / `ChunkV4` / `CommitV4` / `AbortV4` (384 KiB chunks,
   SHA-256). A `desktopAppVersion` mismatch from `bootstrap-response` shows a
   warning with a WebView fallback.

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
│   ├── relay_client.dart       #   WS + HMAC auth + v4 lifecycle
│   ├── relay_backoff.dart      #   reconnect backoff + heartbeat ACK
│   ├── relay_requests.dart     #   requestId correlation (bootstrap / bridge)
│   ├── conversation_commands.dart # V4 command envelope + resolveInteraction
│   ├── conversation_share.dart #   conversation share publishing
│   ├── attachment_upload.dart  #   V4 chunked attachment upload
│   ├── task_notifications.dart #   task status notifications
│   ├── rpc_bridge.dart         #   VS Code IPC tunnel
│   ├── rpc_frame_transport.dart#   v4 frames, CRC-32, fragmentation, assembler
│   ├── rpc_frame_session.dart  #   outbound replay, ACK, backpressure, grace
│   ├── ipc_codec.dart          #   binary codec (varint + tags)
│   ├── rpc_dictionary.dart     #   channel/event dictionary
│   ├── live_monitor_cubit.dart
│   ├── chat_cubit.dart         #   chat stream / MessageStore
│   ├── message_projection.dart #   web-like history filtering
│   ├── git_service.dart        #   branches, changes, diffs
│   ├── task_service.dart       #   rename/archive/feedback RPC
│   ├── session_service.dart    #   session fork
│   └── models/                 #   RemoteTask, WorkspaceGroup, ChatMessage, TaskUsage…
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
