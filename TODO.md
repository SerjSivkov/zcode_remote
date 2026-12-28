# TODO — zcode_remote

Идеи по улучшению. Сгруппировано по приоритету. Отмечай `[x]` по мере
реализации.

**Релиз 1.1.0** — тема/локализация, Live organize, новый чат, follow-up,
боковая панель git, панель действий ассистента, проекция истории, фиксы
модели композера и служебных сообщений. См. [CHANGELOG.md](CHANGELOG.md);
план актуализации под v4.2.1 — [PLAN_V4.md](PLAN_V4.md).

## Легенда статуса протокола
- ✅ Реализовано и проверено вживую
- 🟡 Реализован транспорт, нужен словарь каналов/методов
- ⬜ Не начато

---

## RPC-bridge (нативный стрим сообщений/диффов)

Статус: ✅ транспорт v4.2.1 + словарь + нативный чат проверены вживую;
остались исходящие команды (steer / interrupt / permission) и полировка UX.

Что уже сделано и **проверено на живой сессии**:
- Хэндшейк relay (auth_init → HMAC proof → auth_ack). ✅
- `workspace-list` (живой список задач/воркспейсов). ✅
- `workspace-bridge-open` → `workspace-bridge-ready` (с `requestId`,
  `terminalClientSessionId`, `recoveryId`). ✅
- Приём IPC `Initialize` (первый `rpc-frame`). ✅
- **Формат подтверждён:** `rpc-frame.dataBase64` = сырое IPC-тело
  (header[] + data), без 13-байтного socket-заголовка. ✅
- Dart-кодек IPC (value-теги + varint, reader/writer). ✅ (тесты)
- `RpcBridge.call()` / `.listen()` — сериализация Promise/EventListen. ✅
- **Словарь каналов** (`rpc_dictionary.dart`): все 30 каналов, события
  `onDynamicSessionEvent/TaskEvent/WorkspaceEvent`, типы событий. ✅
- **Живая подписка `onDynamicSessionEvent`** на запущенную задачу: пришёл
  `snapshot` + непрерывные `session.event` (tool/text/reasoning/turn). ✅
- **Транспорт rpc-frame v4.2.1** (`rpc_frame_transport.dart` +
  `rpc_frame_session.dart`): фрагментация до 1 MiB / 16 MiB, CRC-32,
  канонический base64, sequence/checksum/dedup, `rpc-frame-ack`,
  replay-буфер, backpressure (1 MiB / 256 KiB), grace 45 с,
  `replayUnacknowledged` при reconnect. ✅ (тесты)
- **Relay lifecycle v4.2.1** (`relay_client.dart`, `relay_backoff.dart`):
  backoff reconnect 0.5 → 10 с (jitter 20 %), heartbeat 10 с + ACK 3 с,
  `waiting_terminal`, `desktopOfflineGraceMs` 15 с, `waitingTimeoutMs` 30 с,
  `socketGeneration`, лимит конверта 1 MiB. ✅ (тесты)
- **Корреляция запросов** (`relay_requests.dart`): `bootstrap-request`,
  `workspace-reconnect-request`, `workspace-bridge-open` по `requestId`,
  таймаут 10 с и `app-error` по `requestId`. ✅ (тесты)

Осталось для полноценного UI:
- [x] Модели входящих сообщений из `snapshot.messages` (text/reasoning/tool).
- [x] Разбор `snapshot` (история сообщений в `snapshot.messages`).
- [x] Нативный экран чата: лента сообщений, thinking-блоки (сворачиваемые),
      tool-блоки со статусом/входом/выходом. Открывается тапом по задаче в Live.
- [x] ChatCubit: openBridge + subscribe + рендер снапшота, refresh по событиям.
- [x] **Инкрементальный рендер** по `session.event` deltas: `MessageStore`
      накапливает text/reasoning (конкатенация по `assistantMessageId`) и
      upsert tool-части по `toolCallId`, без перезапроса снапшота на каждое
      событие. Снапшот-reconcile (каждые 20с при running) страхует от дрейфа.
- [x] Обработка `PromiseErrorObj` (203) и вложенных Uint8Array
      (`__zcode_rpc_nested_uint8array_v1` + base64) в object-тегах;
      `IpcRequest.promiseCancel` (101), защита varint от усечения/переполнения.
- [x] **Надёжная доставка `rpc-frame` v4.2.1**: `RpcFrameAssembler` (порядок
      `seq`/`messageSeq`, dedup по fingerprint, CRC-32, таймаут сборки 30 с) +
      `RpcFrameSession` (replay-буфер, `rpc-frame-ack`, backpressure 1 MiB /
      256 KiB, grace 45 с, `replayUnacknowledged` при reconnect). Терминальные
      фолты деградируют мост и эмитят `onBridgeError`; `ChatCubit` тянет
      recovery-снапшот вместо `resyncFrom` из старой схемы. ✅
- [x] **Диффы с подсветкой**: `tool_diff.dart` строит построчный дифф из
      Edit (`old_string`/`new_string`), MultiEdit (`edits[]`), Write
      (`content` целиком как добавления) через LCS-выравнивание; для
      patch/git tool-ов парсит unified-diff из вывода. `_ToolBubble`
      рендерит зелёные добавления / красные удаления с гаттером `+`/`−`,
      счётчиком `+N −M` и горизонтальным скроллом. Тесты в `tool_diff_test`.
- [x] **Markdown-форматирование ответов**: `utils/markdown.dart` — свой
      парсер (без зависимостей) для абзацев, заголовков, `code`/blocks,
      списков (вложенных), цитат, `**жирного**`/`*курсива*`/ссылок; виджет
      `MarkdownText` рендерит выделяемый rich-text, ссылки открываются через
      `url_launcher`. Применён к тексту ассистента в `_TextBubble`. Тесты в
      `markdown_test`.
- [x] **Сводка изменённых файлов**: под сообщением ассистента —
      сворачиваемая панель «N файлов изменено +X −Y» (`ChatMessage.changedFiles`
      агрегирует `ToolDiff` по путям). Тап по файлу раскрывает подсвеченный
      дифф; показаны имя/директория и `+/−` по каждому файлу. Тесты в
      `changed_files_test`. Кнопки Open/Review в вебе ведут в десктоп — на
      телефоне пока раскрытие диффа инлайн (полноценные Open/Review — позже).
- [x] **Инлайн permission-ответы и elicitation** — `PendingInteractionBanner`
      (варианты allow/deny/allowAlways, freeText), `resolveInteraction` и
      `snoozeInteractionAutoResolution` через V4 command envelope. ✅
- [x] **Отправка команд через bridge** (`conversation_commands.dart`): `stop`
      (остановка генерации), `editUserQuery`, `setFollowupMode`, `pauseGoal`,
      `resumeGoal`, `cancelBackgroundWork`, `resumeWorkflowRun`,
      `sendConversationCommandV4`. ✅
- [x] **Баннер «Агент ждёт ответа»** — sticky-карточка при
      `pendingInteractions` / `permission.request` / `userInput.request`,
      блокирующая композер до ответа. ✅
- [x] **Пагинация истории** — кнопка «Загрузить ранние сообщения» вызывает
      `conversationRowsRangeV4` (fallback `readSession`), `prependOlderMessages`
      дедуплицирует по messageId. ✅
- [x] **Goal / Workflow Runs / Background works / Subagents** —
      `ActivityStatusCard` + парсинг снапшота + команды pause/resume/cancel. ✅
- [x] **Метрики задачи** — `TaskUsage` (токены, cache read/write, контекст,
      стоимость), отображение в чипе чата. ✅
- [x] **Вложения в композере** — V4 `attachmentBeginV4` / `ChunkV4` /
      `CommitV4` / `AbortV4` (384 KiB, SHA-256), список файлов с удалением. ✅
- [x] **Conversation share** — `conversation-share.publish` / `preflight`,
      шторка публикации с accessMode и копированием/шерингом ссылки. ✅
- [x] **Шапка чата** — workspace, git branch, меню задачи (pin/rename/archive/
      unread/report issue, пути session/log).
- [ ] Пофиксить рендер очень длинных inline-диффов в сводке файлов (перенос
      строк уже есть; при тысячах строк нужна виртуализация — см. ниже).
- [x] **Таймаут подключения к bridge** — `ChatCubit` вооружает таймаут
      инициализации (25 с), `RpcBridge` деградирует при терминальном фолте
      фреймов, а relay request (`RelayRequestRegistry`) — при отсутствии
      `workspace-bridge-ready` за 10 с.
- [x] **Автопрокрутка** к последнему сообщению: `_MessageList` держит
      `ScrollController` с «прилипанием» к низу — при новом контенте/дельтах
      лента следует за последним сообщением, только если пользователь уже
      внизу. Ушёл читать историю вверх — автоскролл выключается и показывается
      FAB «↓ к последнему сообщению».
- [x] **Проекция истории как на вебе** (`message_projection.dart`): скрытие
      model-only / goal-continuation / `<system-reminder>` / nudge TodoWrite;
      слияние последовательных assistant-сообщений; reconcile через
      `readSession` без re-subscribe во время активного turn.
- [x] **Боковая панель чата** — git changes, просмотр диффа файла
      (`ChatSidePane`, `GitService.getChanges` / `getDiff`).
- [x] **Панель действий под ответом ассистента** — copy / like / dislike /
      fork + время (`ChatMessageActionBar`, `TaskService`, `SessionService`).
- [x] **Follow-up из композера** — отправка текста с телефона без сброса
      модели/mode/thought на десктопе (настройки уходят в RPC только при
      явном изменении в мобильном композере).

### Реализованные фичи веб-клиента v4.2.1 (партия 2)

См. [PLAN_WEB_FEATURES.md](PLAN_WEB_FEATURES.md) и [CHANGELOG.md](CHANGELOG.md):
- [x] `pendingInteractions` + `resolveInteraction` / `snoozeInteractionAutoResolution`
- [x] `stop` generation + кнопка Stop в композере
- [x] `editUserQuery` + `setFollowupMode`
- [x] `conversationRowsRangeV4` (пагинация истории)
- [x] Goal / Workflow runs / Background works / Subagents
- [x] `TaskUsage` (токены, кэш, контекст, стоимость)
- [x] V4 chunked attachments (SHA-256, 384 KiB)
- [x] `conversation-share` (публикация ссылки)
- [x] Live-поиск, фильтр архива, `TaskNotificationTracker`
- [x] `desktopAppVersion` mismatch → WebView fallback
- [x] IPC codec: `promiseCancel`, `PromiseErrorObj`, nested Uint8Array, varint guard

## Live-мониторинг (готовый нативный режим)

Статус: ✅ работает. Улучшения:
- [ ] Кэшировать последний снапшот на диск (мгновенный показ при открытии).
- [x] **Группировка по воркспейсу**: задачи Live сгруппированы в сворачиваемые
      карточки директорий (`WorkspaceGroup` + `groupTasksByWorkspace`) как в
      веб-версии — иконка папки, бейдж kind, путь, «Обновлено», счётчик задач с
      русской плюрализацией. Раскрытие по тапу показывает чаты внутри; группа с
      активной задачей раскрыта по умолчанию. Кнопка «+» создаёт новый чат
      (черновик → RPC createTask/sendPrompt). Тесты в `workspace_group_test`.
- [x] **Organize / Timeline / Sort**: меню настроек (By workspace | Timeline,
      Created | Updated), collapse-all только в режиме By workspace, refresh
      списка, Timeline — плоский список задач с группировкой Today/Yesterday/….
      Хелперы в `task_organize.dart`, тесты в `task_organize_test`.
- [x] Фильтр/поиск по задачам: поле поиска (title / workspace / taskId) и
      скрытие `archived: true` по умолчанию с пунктом «Показать архив» в меню
      Organize. ✅
- [ ] **Pause автообновления workspace-list** когда экран Live не виден
      (`RouteAware` / lifecycle), чтобы не гонять трафик каждые 5 с в фоне.
- [x] **Новый чат (кнопка «+»)**: экран черновика Task chat + RPC
      `zcode-task.createTask` / `sendPrompt` (`TaskFactory`), затем переход в
      нативный чат. Панель композера: context (+/@/#/), mode, model
      (`model-provider.getAll`), thoughtLevel — уходят в createTask.
      Верхняя полоса: выбор workspace + git branch (`git.getLocalBranches` /
      `switchBranch` / `createBranchAndSwitch`).
- [x] Экспоненциальный backoff при reconnect — `RelayBackoff` (0.5 → 10 с,
      jitter 20 %) + heartbeat ACK-таймаут, как в вебе v4.2.1.
- [ ] Пуш-уведомления при смене статуса задачи (running → completed/error).
- [ ] Открытие задачи из Live сразу в нужный воркспейс WebView.

## Хранение / модель сессии

- [ ] Мигрировать на устойчивое хранилище с шифрованием токена
      (`flutter_secure_storage`) — `hash` это секрет доступа.
- [ ] Дедупликация: если вставили ссылку с тем же `mid`, но новым `sid` —
      предложить сгруппировать по устройству.
- [ ] Индикация оставшегося времени жизни токена (по `t`, если известен TTL).
- [x] **Вход по QR-коду**: сканирование QR трансляции с ПК камерой
      (`mobile_scanner`) в листе добавления — распознаёт ссылку и заполняет
      поле для превью/подтверждения. Валидация через `ZcodeSession.tryParse`.
- [ ] Импорт ссылки через share intent (кидать из браузера/мессенджера).
- [ ] Deep link `zcode-remote://` для мгновенного добавления сессии.

## WebView-режим

- [ ] Инъекция темы (`localStorage['zcode-theme']`) до загрузки, чтобы не
      мигал светлый фон (в бандле уже есть bootstrap-логика темы).
- [ ] Сохранение cookies/сессии между запусками WebView.
- [ ] Кнопка «поделиться скриншотом» текущего экрана задачи.
- [ ] Жест pinch-to-zoom вдобавок к кнопкам масштаба.

## Качество / инфраструктура

- [ ] CI: `flutter analyze` + `flutter test` на пуш.
- [ ] Виджет-тесты для экранов (список сессий, Live).
- [ ] Обработка смены сети (Wi-Fi ↔ LTE) с авто-reconnect relay.
- [ ] Логирование relay-диагностики в файл (для отладки протокола).
- [x] Локализация: en / ru / zh (+ «как в системе») через ARB /
      `flutter gen-l10n`, `LocaleController`, переключатель на экране сессий.
- [ ] Иконка приложения и splash (сейчас `pubspec.yaml` ссылается на
      `assets/images/app_icon.png`, ассет отсутствует; iOS-иконка отключена).
- [x] **О приложении / обновления**: диалог About (версия через
      `package_info_plus`, лицензия MIT, условия, GitHub, donate) и проверка
      обновлений по GitHub Releases (`update_checker.dart`).
- [x] README с описанием протокола (ценный артефакт реверса) — раздел
      «Как это работает» в README.md / README.en.md / README.zh.md описывает
      auth, `rpc-frame` v4.2.1, lifecycle и bootstrap.
- [x] **Graceful degradation при смене версии десктопа** — `bootstrap-request`
      сверяет `desktopAppVersion` с `app_version` в ссылке и показывает диалог
      с переходом в WebView (`LiveMonitorScreen.showMismatchDialog`). ✅
- [ ] **Health-check relay** перед подключением — раннее сообщение «нет сети»
      вместо зависшего `connecting` (сейчас есть `handshakeTimeoutMs` 10 с и
      `waitingTimeoutMs` 30 с, но нет отдельного пре-чекa).

## Безопасность

- [ ] Не логировать `hash`/`proof` в проде.
- [ ] Предупреждение при добавлении чужой ссылки (это полный доступ к
      удалённому управлению устройством).
- [ ] Опциональный биометрический замок на вход в приложение.
- [ ] Автоматическая очистка буфера обмена после вставки/сканирования ссылки.
- [ ] Таймаут бездействия сессии: закрытие relay-подключения при долгом фоне.
- [ ] **Предупреждение перед Share** — диалог «ссылка даёт полный доступ к
      устройству, продолжить?» перед `SharePlus.share`, чтобы случайно не
      утек `hash` в мессенджер.
- [ ] **Копирование без токена** — опция «скопировать sid/имя устройства»
      отдельно от полной ссылки.
- [ ] **Маскирование `hash` в UI** — не отображать токен в превью добавления
      сессии и в debug/about-экранах.

## Двусторонняя коммуникация с агентом

Статус: 🟡 follow-up и панель действий есть; permission/steer — в планах.

- [x] Отправка текстовых сообщений и follow-up-команд в активный чат.
- [x] Копирование отдельных сообщений (кнопка Copy под ответом ассистента).
- [ ] Быстрые кнопки approve / deny / interrupt / retry для
      permission-запросов и ошибок.
- [ ] Голосовой ввод сообщений (`speech_to_text`) для мобильного удобства.
- [ ] Шеринг отдельных сообщений / результата задачи.
- [ ] Поиск по истории чата.

## UX и управление сессиями

- [ ] Поиск, фильтр и сортировка сохранённых сессий (по имени, устройству,
      дате открытия).
- [ ] Группировка сессий по устройствам / воркспейсам.
- [ ] Архивирование старых сессий с отдельным списком и автоочисткой по TTL.
- [ ] Экспорт / импорт списка сессий (бэкап и миграция между телефонами).
- [ ] Онбординг для первого запуска: как скопировать ссылку, QR,
      обновление токена.
- [ ] Подсказка «Обновить токен» когда сессия почти истекла или не открывается.

## Live monitoring и чат

- [x] Метрики задачи: токены, cache hit rate, заполнение контекста, стоимость
      (`TaskUsage`). Время выполнения и прогресс — см. ниже.
- [ ] Фильтр задач по статусу (running / completed / error / archived).
- [x] Сортировка воркспейсов/задач (Created / Updated) и сворачивание всех
      групп (collapse-all в режиме By workspace); Timeline-группировка.
- [x] Пагинация истории чата (load earlier messages). Lazy loading при
      тысячах строк — остаётся в рамках виртуализации.
- [ ] Виртуализация строк в больших диффах (избежать тормозов на тысячах строк).
- [ ] Закладки на важные сообщения / tool-вызовы.

## Платформенные интеграции

- [ ] Home screen widget (Android/iOS) с последними задачами и статусом.
- [ ] Android App Shortcuts / iOS Siri Shortcuts для быстрого открытия сессии.
- [ ] Wear OS / Apple Watch companion для статуса активной задачи.
- [ ] App Links / Universal Links для `zcode-remote://`
      (дополнение к standalone deep link).
- [ ] Widget-тесты и golden-тесты для критичных экранов.

## Монетизация, рост и стабильность

- [ ] Crash reporting (Firebase Crashlytics / Sentry) с opt-in.
- [ ] Анонимная аналитика использования с opt-in.
- [ ] Pro-подписка: несколько устройств, бесконечная история, пуши,
      приоритетная поддержка.
- [ ] Встроенная форма обратной связи / баг-репорта.
- [ ] Автоматические обновления через Google Play / App Store in-app updates.

## Доступность и темизация

- [x] Системная тема (светлая / тёмная / авто) в палитре zai
      (`ThemeController` + `ZaiColors`); переключатель на экране сессий.
- [ ] Динамические цвета Material You (поверх zai-палитры).
- [ ] Поддержка accessibility: семантика, labels, контраст, масштабирование.
- [ ] Настраиваемый размер шрифта в чате.
