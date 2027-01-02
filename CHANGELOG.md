# Changelog — ZCode Remote

## 2.1.11

Патч к 2.1.10: загрузка всех воркспейсов и чатов (задач) через `window-controller`.

- Fix: `workspace-list-response` в веб-клиенте 4.2.3+ содержит только активный
  воркспейс и не несёт `tasks`. После `bootstrap-request` приложение открывает
  `workspace-bridge` и запрашивает `window-controller.listTaskList` (`kind: all`,
  `workspaceScopes: host`, `sortBy: updated`), затем объединяет задачи с
  метаданными воркспейсов в снимок Live-экрана.
- Fix: парсер `RemoteTask.fromJson` поддерживает формат controller-элементов
  (`address`, `meta`, `membership`) иlegacy-плоские поля, а снимок сохраняет
  загруженные задачи при последующих `workspace-list-response`.
- Fix: `KICKED` переподключается один раз с задержкой 2–5 с (паритет с вебом
  4.2.3), а повторный `KICKED` в течение 60 с считается конфликтом сессии;
  401 на ws2-апгрейде сразу переводит в `auth-required` вместо бесконечного
  ретрая с тем же JWT.
- Fix: входящие App Links обрабатываются после монтирования `MaterialApp`,
  повторный переход в ту же сессию не создаёт второй `RelayClient`.
- Проверено на телефоне: `auth_ack pair_status=matched`,
  `controller listTaskList items=295`, в снимке 295 чатов по 87 путям проектов.

## 2.1.10

Патч к 2.1.9: исправление handshake ws2 — загрузка проектов и чатов.

- Fix: `auth_init` теперь всегда первый кадр на новом сокете; до `auth_ack`
  не отправляются `mobile-diagnostic` / `state-transition` данные. Сервер
  отклонял handshake с `AUTH_FAILED` / `1013`, из-за чего приложение
  зацикливалось на «Войти в ZCode».
- Fix: `RelayClient` использует `WebSocket.connect` + `IOWebSocketChannel`
  и отправляет `auth_init` после подписки на поток, как в веб-клиенте 4.2.3.
- Проверено на телефоне: `auth_ack pair_status=matched`, `state paired`,
  `workspace-list-response workspaces=4`.

## 2.1.9

Патч к 2.1.8: надёжное сидирование веб-сессии в WebView.

- Fix: `ViewerScreen` проверяет наличие `oauth:browser_session` / `zcodejwttoken`
  в `localStorage` после `onPageFinished` и при необходимости повторяет запись
  и один раз перезагружает страницу — инъекция в `onPageStarted` могла
  выполниться до появления документа и не попасть в `localStorage` реальной
  страницы.

## 2.1.8

Патч к 2.1.7: передача авторизации в веб-интерфейс и повторный вход при `AUTH_FAILED`.

- Fix: `ViewerScreen` (пункт «Открыть веб-интерфейс») загружает уже полученный
  JWT в `localStorage` веб-клиента 4.2.3 (`oauth:browser_session`,
  `zcodejwttoken`, `oauth:active_provider`, `oauth:zai:user_info`) до загрузки
  страницы — WebView больше не показывает «Sign In To Continue» и сразу
  подключается к чатам десктопа через собственный ws2-клиент.
- Fix: `AUTH_FAILED` / `WRONG_PARAM` в нативном `RelayClient` теперь ведут к
  `auth-required` с очисткой старого JWT перед повторным OAuth-входом
  (аналог `switchAccount()` в веб-клиенте), чтобы можно было получить свежий
  JWT без переустановки.
- Fix: диагностические логи `auth_init` и состояния WebView в logcat.

## 2.1.7

Патч к 2.1.6: исправление подключения к Web Remote v4.2.3 и загрузки чатов.

- Fix: relay-токен `/api/v1/remote/token` больше не кешируется — сервер
  выдаёт одноразовый токен (`code=1013: expired or already used`), поэтому
  новый токен запрашивается на каждое подключение; добавлены ретраи при
  временных сетевых ошибках.
- Fix: `auth_init` отправляет минимальный `meta: {'platform':'web'}` —
  многопольный `meta` (`version`/`name`) отклоняется релеем с
  `WRONG_PARAM`/`AUTH_FAILED`. Проверено на живом сервере: `auth_ack` с
  `pair_status: matched` и ответ `workspace-list-response` с чатами/воркспейсами.
- Fix: устранено двойное подключение к ws2 при открытии Live-экрана
  (`enablePushNotifications` больше не перезапускает `RelayClient`).
- Fix: добавлен `onUnknownRoute` в `MaterialApp` — Android App Link
  `https://zcode.z.ai/remote/v4?...` больше не падает с
  `Null check operator used on a null value`.
- Test: `every reconnect mints a fresh one-time relay token`.

## 2.1.6

Патч к 2.1.5: соответствие handshake веб-клиенту 4.2.3 и отказ от бесконечного реконнекта.

- Fix: все поля `client_ts` в `RelayClient` отправляются в epoch-секундах
  (`Math.floor(Date.now() / 1e3)` в веб 4.2.3, схема `max=253402300799`)
  вместо миллисекунд, из-за которых релей отклонял `auth_init` с `AUTH_FAILED`.
- Fix: `AUTH_FAILED` / `WRONG_PARAM` больше не вызывают бесконечный цикл
  обновления relay-токена и «Подключение… → Аутентификация…». Как и в веб 4.2.3,
  `AUTH_FAILED` завершает подключение с `device-not-owned` и показывает
  приглашение «Вход в ZCode» для смены аккаунта.
- Fix: `device-not-owned` открывает `ZcodeSignInSheet`, а не экран истёкшей сессии.
- Test: `flutter analyze` и `flutter test` (204 теста).

## 2.1.5

Патч к 2.1.4: сохранение JWT между запусками приложения.

- Fix: `ZcodeAuthService` лениво получает `SharedPreferences`, поэтому JWT
  сохраняется и читается всеми экземплярами сервиса (Live, RelayClient, диалог
  входа) — устранён цикл «Подключение… → Аутентификация…» после OAuth-входа.
- Fix: диагностика relay-состояний и причин сбоя в logcat.

## 2.1.4

Патч к 2.1.3: устойчивый OAuth-опрос после возврата из браузера.

- Fix: `ZcodeAuthService.waitForLogin` повторяет запрос `/api/v1/oauth/cli/poll/{flow_id}`
  при временных сетевых ошибках / сбое DNS после возврата из браузера
  вместо немедленного провала (`ClientException with SocketException:
  Failed host lookup`).
- Fix: JWT сохраняется в `SharedPreferences` с fallback на
  `flutter_secure_storage`, что исключает потерю токена при ошибке
  платформенного хранилища.
- Test: ретраи OAuth-опроса при временном отказе DNS.

## 2.1.3

Патч к 2.1.2: однократная разблокировка по отпечатку.

- Fix: `ZcodeRemoteApp` хранит состояние `_unlocked` и запускает
  `BiometricPrompt` один раз при старте; после успешного отпечатка экран
  «Разблокировать ZCode Remote» больше не показывается до перезапуска
  приложения.
- Fix: `_BiometricGate` стал StatelessWidget — убран второй параллельный
  вызов `authenticate()`, который вызывал `auth_in_progress` и зацикливал
  запрос отпечатка.

## 2.1.2

Патч к 2.1.1: исправление OAuth-входа и повторного запроса отпечатка.

- Fix: `ZcodeAuthService.startLogin` читает `flow_id` из ответа
  `/api/v1/oauth/cli/init` (API возвращает snake_case) — ошибка
  «OAuth init missing flowId/authorize_url» устранена.
- Fix: убран параллельный вызов `BiometricPrompt` при старте
  (`_authenticateOnStart`); автозапрос отпечатка выполняет только
  `_BiometricGate` — ошибка `PlatformException(auth_in_progress)` устранена.

## 2.1.1

Патч к 2.1.0: разблокировка по отпечатку и переход в нативный Live-экран.

- Fix: `MainActivity` переведён на `FlutterFragmentActivity` с AppCompat-темой —
  `local_auth` / `BiometricPrompt` теперь работает на Android (ранее вызов
  молча возвращал `NOT_FRAGMENT_ACTIVITY`).
- Fix: `BiometricLock` проверяет зарегистрированные отпечатки, показывает
  понятную ошибку; экран блокировки запрашивает отпечаток автоматически.
- Fix: `SessionsScreen` получает `SharedPreferences` явно вместо отсутствующего
  провайдера — тап по карточке сессии больше не падает и открывает нативный
  Live-экран с чатами.
- Fix: при `auth-required` приоритет у экрана «Вход в ZCode», а не «Соединение
  потеряно».
- Fix: восстановлен `SessionCard.onTap = onLive` (WebView остаётся в меню «…»).

## 2.1.0

Миграция на relay-протокол веб-клиента `/remote/v4/4.2.3` (`ws2`).

- Feat: `ZcodeAuthService` — OAuth-вход в аккаунт ZCode по device/CLI-флоу
  (`POST /api/v1/oauth/cli/init` → браузер → `GET /api/v1/oauth/cli/poll/{flowId}`),
  сохранение JWT в `flutter_secure_storage` и обмен на короткоживущий relay-токен
  (`POST /api/v1/remote/token`, `role: terminal`).
- Feat: `ZcodeSignInSheet` — диалог входа, повторная авторизация по требованию
  relay и автообновление токена при `AUTH_FAILED`.
- Feat: `RelayClient` переведён на `wss://<host>/api/v1/remote/ws2?token=...&mid=...`
  с новым handshake (`auth_init` → `auth_ack`, без HMAC-proof из `hash`).
- Feat: поддержка `https://zcode.z.ai/remote/v4?...` в Android `AndroidManifest.xml`
  и автоматическое открытие Live-монитора после перехода по ссылке.
- Test: `ws2` URI, OAuth-исключения и health-check с моком relay-токена.

## 2.0.0

Полная актуализация под веб-клиент ZCode `/remote/v4/4.2.1` и мобильный UX
(84 коммита после `v1.1.0`).

### Протокол и транспорт v4.2.1

- Feat: точность `rpc-frame` (`rpc_frame_transport.dart`) — канонический
  base64, проверки `2^53-1` для `seq` / `messageSeq` / `bridgeGeneration`,
  ранние `invalidBase64` / `envelopeTooLarge`, актуальные схемы v4.2.1.
- Feat: `RpcFrameSession` — outbound replay-буфер, high/low watermark
  (1 MiB / 256 KiB), `replayUnacknowledged` при reconnect, grace 45 с,
  деградация при `futureAck` / `replayBufferExceeded` / `sendFailed`.
- Feat: relay lifecycle v4.2.1 (`relay_client.dart`, `relay_backoff.dart`) —
  экспоненциальный reconnect (0.5 → 10 с, jitter 20 %), heartbeat
  `pair_status_query` с ACK-таймаутом 3 с, `waiting_terminal`,
  `desktopOfflineGraceMs` 15 с, `waitingTimeoutMs` 30 с, `socketGeneration`,
  лимит конверта 1 MiB, состояние `RelayState.reconnecting`.
- Feat: `RelayRequestRegistry` — `terminalClientSessionId`, корреляция по
  `requestId`, `bootstrap-request` / `workspace-reconnect-request`, поля
  `recoveryId`, `taskHostId`, `project` в `workspace-bridge-open`,
  `app-error` по `requestId`.
- Feat: `MobileTaskViewReporter` — `mobile-task-view-request` →
  `mobile-task-view-update` (`epoch`/`seq`/`view`, `view: null` при suspend).
- Feat: `MobileDeviceInfo` — полная веб-схема `fDr` (`viewport`, `screen`,
  `language`, `timezone`, `online`, `updatedAt`).
- Feat: `MobileDiagnosticReporter` — `mobile-diagnostic` (`state-transition`,
  `pair-status`, `failure`, `visibility` с `hiddenDurationMs`).
- Feat: `suspendForBackground` / `resumeFromBackground` — пауза heartbeat,
  refresh и view reporting в фоне.
- Feat: bridge rebuild retry ladder `[1s, 2s, 5s]` в `ChatCubit` при
  деградации транспорта.
- Feat: health-check relay перед подключением — быстрый отказ «нет сети».
- Feat: автопереподключение relay при смене сети (Wi-Fi ↔ LTE) через
  `connectivity_plus` с сохранением identity.
- Feat: IPC-кодек — `promiseCancel` (101), `PromiseErrorObj` (203), вложенные
  `__zcode_rpc_nested_uint8array_v1`, защита varint от переполнения.
- Fix: таймауты RPC в `ChatCubit` — молчащий релей больше не подвешивает чат.

### Интерактивные команды и чат

- Feat: `pendingInteractions` + `resolveInteraction` /
  `snoozeInteractionAutoResolution`, `PendingInteractionBanner` и
  полноэкранный `PendingInteractionDialog`, авто-пауза auto-resolution.
- Feat: `stop` generation — кнопка Stop в композере.
- Feat: `editUserQuery`, `setFollowupMode`, UI очереди сообщений
  (`MessageQueuePanel`: Enqueue / Run now / Edit / Remove,
  `clearQueueAndSend` / `keepQueueAndSend`).
- Feat: пагинация истории (`conversationRowsRangeV4` + `prependOlderMessages`).
- Feat: карточка активности — цель (`pauseGoal`/`resumeGoal`), workflow runs,
  фоновые задачи (`cancelBackgroundWork`), subagents, `TodoStepsCard`.
- Feat: `TaskUsage` — токены, кэш, контекст, стоимость (в чипе и композере).
- Feat: V4 chunked attachments (`attachmentBeginV4`/`ChunkV4`/`CommitV4`/
  `AbortV4`, SHA-256, 384 KiB) + системный `file_picker` + прогресс.
- Feat: `conversation-share` (`publish`/`preflight`) — публикация ссылки на чат.
- Feat: `RemoteTerminal` (`terminal` IPC) и открытие воркспейса во внешнем
  браузере в боковой панели; Git Graph (`git.getCommitGraph`).
- Feat: голосовой ввод (`speech_to_text`), поиск по истории чата, шеринг
  отдельных сообщений, закладки (`BookmarkStore`), кнопка Retry при ошибке.
- Perf: `VirtualizedToolOutput` и виртуализация `ToolDiffView`.
- Fix: блокировка ввода под оверлеем боковой панели (`AbsorbPointer`).

### Мобильный UX и синхронизация

- Feat: оболочка home↔chat — системный Back закрывает side pane, затем
  возвращает в Live с сохранением скролла; отложенный фокус композера;
  скелетон переключения воркспейса; компактная шапка на 320–360 px.
- Feat: приветствие пустого чата по времени суток, индикатор «Working for N».
- Feat: кэш последнего снапшота Live на диск (`SnapshotCache`), пауза
  автообновления в фоне (`RouteAware` + lifecycle), фильтр по статусам,
  поиск по задачам, фильтр архива, долгое нажатие → открытие в WebView.
- Feat: пуш-уведомления о смене статуса задачи (`flutter_local_notifications`),
  трекер уведомлений, onboarding «Обновить токен» при истечении/конфликте.
- Feat: `DisplayPreferences` — размер шрифта чата, динамические цвета
  Material You, accessibility; `WebUiPreferences` — реакции, уведомления,
  производительность, compact/stacked layout; меню темы/языка в чате.
- Feat: WebView — инъекция темы до загрузки, мобильный user-agent,
  pinch-to-zoom, сохранение cookie, «Поделиться скриншотом».

### Хранение, безопасность и платформа

- Feat: `SecureSessionRepository` (`flutter_secure_storage`) — `hash` в
  Keychain/Keystore, миграция legacy-ссылок и очистка токена из prefs.
- Feat: поиск, группировка по устройству, архив, экспорт/импорт, TTL токена,
  onboarding и предупреждение о дубле `mid`; share intent и deep link
  `zcode-remote://` (`IncomingLinks`).
- Feat: предупреждение о полном доступе при добавлении ссылки, копирование
  «имя/sid» без токена, маскировка `hash`, очистка clipboard, опциональный
  биометрический замок (`local_auth`), таймаут бездействия в фоне.
- Feat: opt-in crash reporting и анонимной аналитики (`DiagnosticsCollector`),
  файловая диагностика relay с экспортом, форма баг-репорта в About.
- Feat: Google Play In-App Updates, Android App Shortcuts / iOS Quick Actions,
  Android home screen widget + Wear OS companion bridge.
- Feat: иконки приложения для Android/iOS и тёмный splash; CI workflow
  (`flutter analyze` + `flutter test`).
- Test: widget-тесты `SessionCard`, `ActivityStatusCard`, `TodoStepsCard`,
  темы и группировки задач; 202 unit/widget теста при релизе.
- Docs: README (ru/en/zh), TODO и CHANGELOG актуализированы под v4.2.1.

## 1.1.0

- Feat: тема zai (светлая / тёмная / системная) — `ThemeController` +
  `ZaiColors` ThemeExtension; переключатель на экране сессий.
- Feat: локализация en / ru / zh (+ «как в системе») — ARB + `LocaleController`,
  переключатель языка рядом с темой на экране сессий.
- Feat: Live UI как веб remote-control — Organize (By workspace / Timeline),
  Sort by (Created / Updated), collapse-all, refresh; карточки задач со
  статусами Done/Error/Running.
- Feat: новый чат из Live — кнопка «+» открывает Task chat; `createTask` +
  `sendPrompt` по RPC, затем нативный чат. Панель композера: mode, model
  (из `model-provider`), thoughtLevel, insert @/#/. Выбор workspace и
  git-ветки над полем ввода.
- Feat: follow-up в нативном чате — отправка сообщений с телефона
  (`sendPrompt` / `resumeTask`), композер с mode / model / thought level.
- Feat: шапка чата — workspace, git-ветка (переключение / создание),
  меню задачи (pin, rename, archive, unread, report issue, пути сессии/лога).
- Feat: боковая панель чата — git changes, просмотр диффов (`ChatSidePane`,
  `GitService`, `ToolDiffView`).
- Feat: панель действий под ответом ассистента — Copy, Like, Dislike, Fork,
  время (иконки Lucide, RPC `setAssistantMessageFeedback` / `forkSession`).
- Feat: проекция истории как на вебе — `message_projection.dart`: скрытие
  model-only / goal-continuation / `<system-reminder>` / nudge TodoWrite,
  слияние последовательных assistant-сообщений в один ход.
- Fix: история чата на телефоне совпадает с браузером (без дублей user и
  лишних промежуточных блоков ассистента); reconcile через `readSession`
  без re-subscribe во время активного turn.
- Fix: отправка с телефона не сбрасывает модель / mode / thought level на
  десктопе — настройки композера уходят в RPC только если пользователь
  явно менял их в мобильном композере.
- Fix: рендер inline-диффов в сводке изменённых файлов (перенос длинных строк
  вместо пустого блока под безграничной шириной).

## 1.0.0

- Feat: менеджер сессий zcode — сохранение, парсинг ссылок, обновление токена.
- Feat: нативный Live-режим с группировкой задач по воркспейсам и статусами.
- Feat: нативный экран чата с text/reasoning/tool-блоками и подсвеченными диффами.
- Feat: WebView-режим с масштабом, полноэкранным режимом и поворотом.
- Feat: вход по QR-коду и автоподстановка ссылки из буфера обмена.
- Feat: экран «О приложении» — версия, лицензия MIT, условия эксплуатации,
  GitHub, кнопка «Пожертвовать», проверка обновлений через GitHub Releases.
- Feat: скрипт сборки релиза `scripts/flutter_build_release.sh` для Android,
  iOS, macOS и Windows.
