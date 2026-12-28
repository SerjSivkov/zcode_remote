# Changelog — ZCode Remote

## Unreleased

- Fix: боковая панель чата блокирует касания под оверлеем (`AbsorbPointer`)
  и добавляет семантику для закрытия по тапу.
- Feat: приветствие пустого чата по времени суток и индикатор «Working for N»
  с живым таймером.
- Feat: WebView — инъекция темы до загрузки, мобильный user-agent,
  переключатель pinch-to-zoom, сохранение сессионной cookie.
- Feat: безопасность ссылок — подтверждение перед Share, выбор «имя/sid»
  или полная ссылка при копировании, маскировка `hash` в превью.
- Feat: пауза автообновления `workspace-list` в фоне (`RouteAware` +
  `AppLifecycleState`), heartbeat relay остаётся активным.
- Feat: кэш последнего снапшота Live на диск (`SnapshotCache`) — мгновенный
  показ задач/воркспейсов при открытии экрана.
- Feat: актуализация нативного протокола под веб-клиент v4.2.1
  (`/remote/v4/4.2.1`) — `rpc-frame` транспорт, outbound replay/backpressure,
  relay lifecycle и bootstrap.
- Feat: интерактивные ответы на `pendingInteractions` — карточка разрешений /
  ввода (`PendingInteractionBanner`), команды `resolveInteraction` и
  `snoozeInteractionAutoResolution`, V4 command envelope (`conversation_commands.dart`).
- Feat: остановка генерации (`stop`) — кнопка Stop в композере и команда
  `stop` через `zcode-agent.sendConversationCommandV4`.
- Feat: редактирование последнего запроса (`editUserQuery`) и режим
  доставки follow-up (`setFollowupMode`: queue / guide).
- Feat: пагинация истории (`conversationRowsRangeV4` с fallback на
  `readSession`) — кнопка «Загрузить ранние сообщения» больше не no-op.
- Feat: карточка активности в чате — цель (pauseGoal / resumeGoal),
  workflow runs, фоновые задачи (cancelBackgroundWork), subagents.
- Feat: метрики задачи — токены, кэш, контекст, стоимость (`TaskUsage`).
- Feat: загрузка вложений (V4 `attachmentBeginV4` / `ChunkV4` / `CommitV4` /
  `AbortV4`, SHA-256, чанки 384 KiB) и превью списка файлов в композере.
- Feat: публикация ссылки на чат (`conversation-share` `publish` / `preflight`)
  с выбором доступа и копированием/шерингом.
- Feat: поиск по задачам и фильтр архива в Live, трекер уведомлений о смене
  статуса задачи и `pendingInteractionIds`.
- Feat: graceful degradation при несовпадении `desktopAppVersion` из
  `bootstrap-response` — диалог с переходом в WebView.
- Fix: IPC-кодек — `promiseCancel` (101), структурированный
  `PromiseErrorObj` (203), вложенные `__zcode_rpc_nested_uint8array_v1`,
  защита varint от переполнения и усечения.

### Детали

- **Frame-транспорт** (`rpc_frame_transport.dart`): строгий канонический
  base64, проверки верхней границы `2^53-1` для `seq` / `messageSeq` /
  `bridgeGeneration`, ранняя проверка `invalidBase64` / `envelopeTooLarge`,
  актуальные константы и ссылки на схемы v4.2.1.
- **Outbound replay** (`rpc_frame_session.dart`, `rpc_bridge.dart`): буфер
  неподтверждённых фреймов, high/low watermark (1 MiB / 256 KiB),
  «replayUnacknowledged» при reconnect, grace 45 с и деградация при
  `futureAck` / `replayBufferExceeded` / `sendFailed`.
- **Relay lifecycle** (`relay_client.dart`, `relay_backoff.dart`):
  экспоненциальный reconnect backoff (0.5 → 10 с, jitter 20 %), heartbeat
  `pair_status_query` с ACK-таймаутом 3 с, `waiting_terminal`,
  `desktopOfflineGraceMs` (15 с), `waitingTimeoutMs` (30 с), защита от
  устаревших сокетов по `socketGeneration`, лимит конверта 1 MiB, состояние
  `RelayState.reconnecting`.
- **Bootstrap / bridge-open** (`relay_requests.dart`, `rpc_bridge.dart`):
  `terminalClientSessionId`, корреляция ответов по `requestId`,
  `bootstrap-request` / `workspace-reconnect-request`, поля `recoveryId`,
  `taskHostId`, `project` в `workspace-bridge-open`, «app-error» по
  `requestId`.
- Fix: таймауты RPC в `ChatCubit`: молчащий релей больше не подвешивает чат.
- Docs: README (ru/en/zh) и TODO приведены в соответствие с `/remote/v4`
  и v4.2.1.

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
