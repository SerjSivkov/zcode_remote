<!-- LANGUAGE_SWITCHER -->
**Русский** · [English](README.en.md) · [中文](README.zh.md)
<!-- /LANGUAGE_SWITCHER -->

# ZCode Remote

Нативный мобильный клиент (Flutter) для отслеживания и управления сессиями
[zcode](https://zcode.z.ai), которые транслируются с устройства в браузер.

> Веб-версия удалённого управления открывается по ссылке вида
> `https://zcode.z.ai/remote/v4?sid=…&mid=…&name=…&app_version=4.2.1` (в
> старых ссылках встречается `/remote/v3`), но пользоваться ей с телефона
> неудобно. Это приложение делает просмотр удобным и добавляет
> **нативный Live-режим** прямо поверх реального протокола zcode v4.2.1.

> ⚠️ **Неофициальный проект.** Не аффилирован с z.ai. Протокол
> реконструирован из публичного веб-клиента и может измениться в любой момент.

## Возможности

- **Менеджер сессий** — сохраняет и парсит ссылки zcode (`sid`, устройство,
  версия, время выпуска токена), обновляет токен при вставке свежей ссылки с
  тем же `sid`, хранит историю локально. Вход по QR-коду и из буфера обмена.
- **Live-режим (нативный)** — подключается напрямую к relay zcode и показывает
  список задач/воркспейсов в стиле веб remote-control: статусы
  (running / completed / error), группировка **By workspace** или **Timeline**,
  сортировка по Created/Updated, collapse-all, поиск по задачам, фильтр архива,
  уведомления о смене статуса, refresh. «+» открывает новый Task chat с панелью
  mode / model / thoughtLevel. Тап по задаче открывает нативный чат. Без WebView.
- **Нативный чат** — стрим сообщений агента (text / reasoning / tool), markdown,
  подсвеченные диффы и сводка изменённых файлов; отправка follow-up с телефона,
  редактирование последнего запроса (`editUserQuery`), остановка генерации
  (`stop`), пагинация истории; ответы на разрешения и запросы ввода
  (`pendingInteractions` / `resolveInteraction`) через sticky-баннер; карточка
  активности (цель, workflow runs, фоновые задачи); метрики токенов/кэша/
  стоимости; вложения (V4 chunked upload); публикация ссылки на чат
  (`conversation-share`); шапка (workspace, git-ветка, меню задачи); боковая
  панель с git-изменениями; панель действий под ответом (copy / like / dislike /
  fork). История проецируется как на вебе (без служебных model-only напоминаний).
- **WebView-режим** — встроенный браузер с мобильными удобствами: масштаб,
  полноэкранный режим, поворот, pull-to-refresh, открытие во внешнем браузере.
- **Тема zai** — светлая / тёмная / системная (как на сайте), переключатель на
  экране сессий; палитра `theme-zai-*` через `ZaiColors`.
- **Локализация** — русский, английский, китайский (+ «как в системе»);
  переключатель языка на экране сессий (`lib/l10n/`, `flutter gen-l10n`).
- **О приложении** — версия, лицензия MIT, условия, GitHub, donate, проверка
  обновлений через GitHub Releases.

## Как это работает

Приложение общается с relay-сервером zcode по WebSocket:

1. `wss://zcode.z.ai/ws?mid=<deviceMid>` — подключение.
2. `auth_init` → сервер отвечает `auth_challenge` с `nonce`.
3. Клиент отвечает `auth_response` с
   `proof = base64url(HMAC_SHA256(key=hash, "<nonce>|terminal|<sid>"))`.
4. После `auth_ack` по каналу `data` запрашивается список задач
   (`workspace-list-request`).
5. Для стрима конкретной задачи открывается RPC-мост
   (`workspace-bridge-open` с `terminalClientSessionId`, `requestId`,
   `bridgeGeneration`, `recoveryId`), поверх которого идёт протокол VS Code IPC,
   инкапсулированный в надёжный транспорт `rpc-frame` v4.
6. `rpc-frame` фрагментирует IPC-тело до 1 MiB на физический фрейм
   (до 16 MiB на сообщение, до 64 фрагментов), проверяет CRC-32, нумерует
   фреймы global `seq` / логическим `messageSeq` и подтверждает каждое
   сообщение через `rpc-frame-ack`. Исходящие фреймы хранятся в replay-буфере
   и переотправляются после reconnect; при насыщении (>1 MiB) включается
   backpressure, при нарушении sequence/checksum или grace 45 с мост
   деградирует с понятной ошибкой.
7. Жизненный цикл соединения повторяет веб v4.2.1: heartbeat
   `pair_status_query` каждые 10 с с ACK-таймаутом 3 с, экспоненциальный
   reconnect backoff (0.5 → 10 с, jitter 20 %), `waiting_terminal`,
   `desktopOfflineGraceMs` (15 с) и `waitingTimeoutMs` (30 с).
8. Интерактивные команды (`resolveInteraction`, `stop`, `editUserQuery`,
   `pauseGoal` / `resumeGoal`, `cancelBackgroundWork`, `setFollowupMode`,
   `sendConversationCommandV4`) идут через `zcode-agent` в V4 command envelope
   с `commandId` / `clientId` / `issuedAt`. Загрузка вложений использует
   `attachmentBeginV4` / `ChunkV4` / `CommitV4` / `AbortV4` (чанки 384 KiB,
   SHA-256). При несовпадении `desktopAppVersion` из `bootstrap-response`
   показывается предупреждение с переходом в WebView.

Все ключевые шаги проверены на живой сессии. Параметры `sid`/`hash`/`mid` —
это полномочия доступа: относитесь к ссылке как к секрету.

## Стек

- Flutter 3.44+ / Dart 3.12+
- `flutter_bloc` — управление состоянием (Cubit)
- `webview_flutter` — встроенный браузер
- `web_socket_channel` + `crypto` — нативный relay-клиент и HMAC-аутентификация
- `shared_preferences` — локальное хранилище сессий, темы и языка
- `flutter_localizations` + `intl` — i18n (en / ru / zh)
- `mobile_scanner` — сканирование QR трансляции
- `package_info_plus` / `url_launcher` / `share_plus` — версия, ссылки, шеринг

## Быстрый старт

```bash
flutter pub get
flutter run
```

Требования: установленный Flutter SDK (стабильный канал 3.44+), устройство или
эмулятор Android / iOS.

### Добавление сессии

1. В приложении zcode на десктопе включите трансляцию и скопируйте ссылку.
2. В приложении нажмите «Добавить» и вставьте ссылку (или подхватится из
   буфера обмена).
3. Тап по карточке — Live-режим; в меню карточки — веб-интерфейс.

Токен в ссылке живёт недолго. Когда сессия перестанет открываться, скопируйте
свежую ссылку с тем же `sid` — приложение обновит токен, сохранив историю.

## Структура

```
lib/
├── main.dart                 # ThemeController, LocaleController, DI
├── theme/                    # ZaiColors (ThemeExtension), ThemeController
├── l10n/                     # ARB (en/ru/zh), AppLocalizations, LocaleController
├── models/                   # ZcodeSession (парсинг ссылки)
├── data/                     # SessionRepository (shared_preferences)
├── cubit/                    # SessionsCubit — список сессий
├── relay/                    # нативный протокол
│   ├── relay_client.dart       #   WS + HMAC-аутентификация + lifecycle v4
│   ├── relay_backoff.dart      #   reconnect backoff + heartbeat ACK
│   ├── relay_requests.dart     #   корреляция requestId (bootstrap / bridge)
│   ├── conversation_commands.dart # V4 command envelope + resolveInteraction
│   ├── conversation_share.dart #   публикация share-ссылки на чат
│   ├── attachment_upload.dart  #   V4 chunked upload вложений
│   ├── task_notifications.dart #   уведомления о смене статуса задачи
│   ├── rpc_bridge.dart         #   туннель VS Code IPC
│   ├── rpc_frame_transport.dart#   v4 фреймы, CRC-32, фрагментация, ассемблер
│   ├── rpc_frame_session.dart  #   outbound replay, ACK, backpressure, grace
│   ├── ipc_codec.dart          #   бинарный кодек (varint + теги)
│   ├── rpc_dictionary.dart     #   словарь каналов/событий
│   ├── live_monitor_cubit.dart
│   ├── chat_cubit.dart         #   стрим чата / MessageStore
│   ├── message_projection.dart #   фильтрация истории как на вебе
│   ├── git_service.dart        #   ветки, изменения, диффы
│   ├── task_service.dart       #   rename/archive/feedback RPC
│   ├── session_service.dart    #   fork сессии
│   └── models/                 #   RemoteTask, WorkspaceGroup, ChatMessage, TaskUsage…
├── screens/                  # сессии, Live, чат, new chat, WebView, QR
├── widgets/                  # composer, side pane, action bar, task menu…
└── utils/                    # markdown, task_organize, update_checker…
```

## Тесты

```bash
flutter analyze
flutter test
```

CI (`.github/workflows/ci.yml`) на каждый push в `master` и pull request запускает
`flutter analyze` и `flutter test`. При pushes тега `v*` дополнительно собираются
релизные APK (universal + split-per-abi) и публикуются как артефакты workflow.

## Релиз

Релизные артефакты собираются скриптом [`scripts/flutter_build_release.sh`](scripts/flutter_build_release.sh).

Скрипт читает версию из `pubspec.yaml` и требует, чтобы в `CHANGELOG.md` была
соответствующая секция вида `## X.Y.Z`. Для версии `2.0.0` секция должна
начинаться с `## 2.0.0`. Если секция отсутствует, сборка прерывается с ошибкой.

### Подготовка окружения

- Flutter SDK 3.47.9+ (stable), `flutter doctor` без критичных ошибок.
- JDK 21.
- Android SDK (platform 37, build-tools 37, NDK 28.2.13676358) как в `flutter doctor`.
- Для iOS/macOS: Xcode + CocoaPods (`cd ios && pod install`).

### Подпись Android

Для публикации в Google Play или установки на реальные устройства нужен release
keystore. Скопируйте шаблон и отредактируйте:

```bash
cp android/key.properties.example android/key.properties
# отредактируйте пароли и alias
# положите keystore.jks в android/app/
```

`android/key.properties`:

```properties
storePassword=***
keyPassword=***
keyAlias=***
storeFile=app/keystore.jks
```

Без `key.properties` сборка пройдёт, но APK/AppBundle будет подписан debug
keystore — такой артефакт нельзя публиковать в магазинах.

### Имена артефактов

Скрипт копирует собранные файлы в `dist/<platform>/` и переименовывает их
в релизный формат: `<Prefix>-<platform>-<tag>.<ext>`. По умолчанию
префикс — `ZcodeRemote`, а тег берётся из `pubspec.yaml` (например, `v1.0.0`).

Можно переопределить переменные окружения:

```bash
ARTIFACT_PREFIX=ZcodeRemote APP_RELEASE_LABEL=v1.0.0 \
  ./scripts/flutter_build_release.sh apk
```

### Сборка Android

```bash
chmod +x scripts/flutter_build_release.sh
```

#### Универсальный APK

```bash
./scripts/flutter_build_release.sh apk
```

Результат:

```
dist/android/ZcodeRemote-android-v1.0.0-universal.apk
```

#### Split APK по архитектурам

```bash
./scripts/flutter_build_release.sh android-split \
  --target-platform android-arm,android-arm64,android-x64
```

| Файл | Архитектура |
|------|-------------|
| `ZcodeRemote-android-v1.0.0-armeabi-v7a.apk` | armeabi-v7a |
| `ZcodeRemote-android-v1.0.0-arm64-v8a.apk` | arm64-v8a |
| `ZcodeRemote-android-v1.0.0-x86_64.apk` | x86_64 |

Результат в `dist/android/`.

#### Android App Bundle (Google Play)

```bash
./scripts/flutter_build_release.sh appbundle
```

Результат:

```
dist/android/ZcodeRemote-android-v1.0.0.aab
```

### Сборка iOS (unsigned .ipa)

На macOS, без Apple Developer аккаунта — для сайдлоада:

```bash
./scripts/flutter_build_release.sh ios
```

Готовое приложение: `dist/ios/ZcodeRemote-ios-v1.0.0.app`.
Для упаковки в `.ipa` скопируйте его в `Payload/Runner.app` и заархивируйте.

### Сборка macOS

```bash
flutter config --enable-macos-desktop
./scripts/flutter_build_release.sh macos
```

Приложение: `dist/macos/ZcodeRemote-macos-v1.0.0.app`

### Сборка Windows

```bash
./scripts/flutter_build_release.sh windows
```

Архив: `dist/windows/ZcodeRemote-windows-v1.0.0.zip` (если доступен `zip`).
Если `zip` не установлен, копируется папка `dist/windows/ZcodeRemote-windows-v1.0.0/`.

### Краткий чеклист релиза

1. Обновить `version:` в `pubspec.yaml` (например `2.0.0+6`).
2. Добавить секцию `## 2.0.0` в `CHANGELOG.md` с описанием изменений.
3. Убедиться, что `scripts/flutter_build_release.sh` находит версию в `CHANGELOG.md` (скрипт проверяет это автоматически).
4. `git commit` и `git tag v2.0.0`.
5. Android: `./scripts/flutter_build_release.sh apk` (или `android-split` / `appbundle`).
6. iOS/macOS/Windows: `./scripts/flutter_build_release.sh <platform>`.
7. Публиковать артефакты в GitHub Releases, Google Play, TestFlight или другой канал.

## Вклад в проект

Приветствуется! См. [CONTRIBUTING.md](CONTRIBUTING.md). Идеи и планы —
в [TODO.md](TODO.md).

## Лицензия

[MIT](LICENSE) © [SerjSivkov](https://github.com/SerjSivkov)

## Дисклеймер

Проект создан для удобного просмотра **собственных** сессий zcode. Ссылка даёт
полный доступ к удалённому управлению устройством — не передавайте её третьим
лицам и не добавляйте чужие ссылки. Автор не несёт ответственности за
использование приложения.
