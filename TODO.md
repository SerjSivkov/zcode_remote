# TODO — zcode_remote

Открытые задачи и идеи по улучшению. Сгруппировано по приоритету.
Выполненные пункты удаляются после реализации; история — в `git log` и
[CHANGELOG.md](CHANGELOG.md).

**Релиз 1.1.0** — тема/локализация, Live organize, новый чат, follow-up,
боковая панель git, панель действий ассистента, проекция истории, фиксы
модели композера и служебных сообщений. Актуализация под веб v4.2.1 —
в [CHANGELOG.md](CHANGELOG.md).

## Легенда статуса протокола
- ✅ Реализовано и проверено вживую
- 🟡 Реализован транспорт, нужен словарь каналов/методов
- ⬜ Не начато

---

## RPC-bridge (нативный стрим сообщений/диффов)

Статус: ✅ транспорт v4.2.1 + словарь + нативный чат + интерактивные команды
проверены вживую; осталась полировка UX.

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
- [ ] Пофиксить рендер очень длинных inline-диффов в сводке файлов (перенос
      строк уже есть; при тысячах строк нужна виртуализация — см. ниже).

## Live-мониторинг (готовый нативный режим)

Статус: ✅ работает. Улучшения:
- [ ] **Pause автообновления workspace-list** когда экран Live не виден
      (`RouteAware` / lifecycle), чтобы не гонять трафик каждые 5 с в фоне.
- [ ] Пуш-уведомления при смене статуса задачи (running → completed/error).
- [ ] Открытие задачи из Live сразу в нужный воркспейс WebView.

## Хранение / модель сессии

- [ ] Мигрировать на устойчивое хранилище с шифрованием токена
      (`flutter_secure_storage`) — `hash` это секрет доступа.
- [ ] Дедупликация: если вставили ссылку с тем же `mid`, но новым `sid` —
      предложить сгруппировать по устройству.
- [ ] Индикация оставшегося времени жизни токена (по `t`, если известен TTL).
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
- [ ] Иконка приложения и splash (сейчас `pubspec.yaml` ссылается на
      `assets/images/app_icon.png`, ассет отсутствует; iOS-иконка отключена).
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

Статус: 🟡 follow-up, панель действий, permission и stop реализованы;
остались retry/очереди и голосовой ввод.

- [ ] Быстрые кнопки retry при ошибках и очередь сообщений (followupMode UI).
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

- [ ] Фильтр задач по статусу (running / completed / error / archived).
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

- [ ] Динамические цвета Material You (поверх zai-палитры).
- [ ] Поддержка accessibility: семантика, labels, контраст, масштабирование.
- [ ] Настраиваемый размер шрифта в чате.

## Улучшения по анализу мобильного веб-клиента v4.2.1

Источник: `/remote/v4?app_version=4.2.1&sid=…&mid=…&name=…` в мобильном
viewport (бандл `/remote/v4/4.2.1/`, мобильная оболочка `b2n`, репортёры
`jUt` / `RDr`, композер `Een` / `Uyn`). Ниже — расхождения между тем, как
веб ведёт себя на телефоне, и текущим нативным приложением.

### Приоритет 1 — мобильный UX и навигация

- [ ] **Мобильная оболочка «home ↔ chat» с историей Back**: в вебе
      `b2n` держит два экрана (`data-mobile-page=home|chat`), upper bar 44 px
      с кнопкой «назад домой», `window.history.pushState({zcodeMobilePage:'chat'})`
      и обработкой `popstate`: системный Back с чата возвращает к списку задач,
      а не закрывает приложение. В нативном `ChatScreen` — отдельный route,
      Back всегда выходит из чата; нет «возврата к Live с сохранением скролла».
- [ ] **Отложенный фокус композера на мобильном**: веб `npn` при
      `isMobileViewport` возвращает `skip` (не вызывает `focus()` авто-матом),
      чтобы не всплывала клавиатура при открытии чата. Проверить/зафиксировать
      поведение `ChatComposer` (сейчас `autofocus` нет, но при refactoring легко
      сломать) и добавить regain-фокус только по явному тапу.
- [ ] **Оверлей боковой панели как полноэкранный слой с `inert`**: в вебе
      при открытом side pane основной чат получает `inert` + `aria-hidden`,
      панель — `w-[min(88vw,28rem)]`, backdrop с blur и анимацией 200 ms.
      В нативном `ChatSidePane` — drawer 88% / max 448 без блокировки
      фокуса/вводов под ним; на узких экранах возможны касания сквозь оверлей.
- [ ] **Скелетон переключения workspace / задачи**: веб показывает
      «переход» overlay (`z-40`, `backdrop-blur`, спиннер, `aria-busy`) пока
      `switchWorkspace` пересобирает bridge. В нативном при тапе по задаче
      из другого воркспейса загрузка идёт без индикатора переключения.
- [ ] **Приветствие пустого чата по времени суток** (веб `chat.empty.greeting.*`:
      morning / noon / afternoon / evening / lateNight, «It's late, take it easy»).
      У нас статичный `_EmptyHero`; локализовать по en/ru/zh.
- [ ] **Мобильный компактный режим шапки**: веб в `compactForRemoteControl`
      скрывает «Open with» / лишние действия, ограничивает ширину заголовка
      (`titleMaxWidth`), сворачивает branch picker. Проверить 320–360 px
      (`_ChatWorkspaceHeader` + `ComposerContextBar` + `ChatTaskMenu`) на
      переполнение.

### Приоритет 2 — синхронизация состояния просмотра с десктопом

- [ ] **`mobile-task-view-request` → `mobile-task-view-update`**: веб отвечает
      на запрос десктопа `{epoch, seq, bridgeSessionId, bridgeGeneration, view}`
      и при `suspend` / `pagehide` / `freeze` отправляет `view: null`.
      Сейчас `RelayClient` игнорирует `mobile-task-view-request`, а
      `mobile-view-state-update` шлётся только при открытии bridge и follow-up.
      Нужно: хранить `{epoch, seq, view}`, отвечать по запросу, слать
      `mobile-task-view-update` при смене чата/задачи и при уходе в фон.
- [ ] **Расширить `deviceInfo` в `mobile-view-state-update`** до веб-схемы
      `fDr`: `platform`, `version`, `name`, `viewport{width,height,devicePixelRatio}`,
      `screen`, `language`, `languages`, `timezone`, `online`, `updatedAt`.
      Сейчас шлётся минимальный `{platform,version,name}` — десктоп не знает
      мобильный viewport и не адаптирует подсказки.
- [ ] **Отправка `mobile-diagnostic`** (события socket/state/pair-status/failure
      с `visibilityState`, `online`, `hiddenDurationMs`) — в вебе это основной
      канал диагностики десктопом состояния телефона; у нас логируются только
      локальные ошибки.
- [ ] **Пауза heartbeat/refresh в фоне + resume при возврате**: веб слушает
      `visibilitychange` / `freeze` / `resume` / `pagehide` / `pageshow` и
      вызывает `suspend()` / `recoverConnection()`. В нативном
      `RelayClient` продолжает слать `pair_status_query` и
      `workspace-list-request` каждые 5 с в фоне (см. также пункт про
      RouteAware в Live).

### Приоритет 3 — композер и очереди сообщений (веб-парность)

- [ ] **UI очереди сообщений (`followupMode`)**: веб при `followupMode=queue`
      показывает кнопку «Enqueue» и панель confirmation
      (`clearQueueAndSend` / `keepQueueAndSend`), а также «Run now» для
      элементов очереди. У нас `setFollowupMode` реализован в протоколе,
      но в композере нет переключателя и отображения очереди.
- [ ] **UI редактирования элемента очереди (`editQueueItem`)**: веб умеет
      редактировать и очередь, и последний user query; у нас реализован только
      `editUserQuery` для последнего сообщения.
- [ ] **Режимы ввода с клавиатуры/модификаторов**: веб `Een` даёт
      `Ctrl/Cmd+Enter` для enqueue/startNow в зависимости от `followupMode`.
      На телефоне заменить на явную кнопку-переключатель «В очередь /
      Отправить сейчас» в панели композера.
- [ ] **Полноценное превью вложений + выбор файла через системный picker**:
      веб поддерживает `attachmentReadV4` / `attachmentPreviewSourceV4` и
      превью медиа; у нас загрузка идёт по введённому пути, нет выбора файла
      и нет превью миниатюр/размера/прогресса загрузки.
- [ ] **Индикатор `usage` прямо в композере** (веб передаёт `usage`
      в `ConversationComposer` — токены/контекст видны до отправки).
      У нас `TaskUsage` показывается в чипе поверх чата и скрывается при
      скролле.

### Приоритет 4 — живой чат и медиа

- [ ] **Полноэкранный оверлей blocking-взаимодействий**: веб для
      `userInput` / `elicitation` показывает модальный dialog
      (`fixed inset-0 z-[100]`, `IQn`), а для permission — карточку с
      нумерацией вариантов, горячими клавишами и description к каждому
      варианту. У нас `PendingInteractionBanner` — компактная inline-карточка
      без описаний опций и без отдельного полноэкранного режима.
- [ ] **Авто-пауза auto-resolution при первом действии** (`snoozeInteractionAutoResolution`
      в вебе вызывается при первом взаимодействии с AskUserQuestion /
      ExitPlanMode, чтобы таймер не закрыл запрос). У нас вызывается только
      по явной кнопке «Позже».
- [ ] **Todos / Steps в ленте чата** (`messageStreamShowTodos`,
      `AgentEventType` / `ProjectedType` из `rpc_dictionary.dart` объявлены,
      но не рендерятся): веб показывает прогресс шагов и плана, у нас —
      только text/reasoning/tool.
- [ ] **Индикатор «Working for N» и таймер хода** в шапке turn
      (`chat.history.workingFor`): у нас есть `formatWorkDuration`, но в
      чате при running показывается только «Agent is working…».
- [ ] **Виртуализация длинных сообщений и tool-выводов** (веб
      `subscriberBufferMaxOps` / `rowsRangeMaxLimit`, у нас `_maxDiffLines=600`
      и полный `ListView.builder` по turn-ам).
- [ ] **Переключение темы и языка из чата** (веб на мобильном имеет
      быстрый доступ к настройкам из оболочки; у нас только на экране сессий).

### Приоритет 5 — надёжность и диагностика

- [ ] **Bridge rebuild retry ladder при деградации** (`RelayBackoff.bridgeRebuildDelay`
      `[1s, 2s, 5s]` уже реализован, но не подключён к `ChatCubit`):
      веб при `onDegraded` пересобирает bridge с recoveryId и лимитом
      попыток, а не просто показывает ошибку.
- [ ] **Переподключение при смене сети (Wi-Fi ↔ LTE)** с сохранением
      `terminalClientSessionId` и `recoveryId`, без сброса подписки чата.
- [ ] **Файловая диагностика relay/bridge** (уровень `traceRelayMessages`
      в вебе): экспорт лога из меню About для репортов.
- [ ] **ONBOARDING: подсказка «обновить токен» при `session-expired` /
      `session-conflict`** — веб показывает отдельные экраны с понятными
      шагами (`UDr` в бандле), у нас общий `relayConnectionLost` + text.

## За рамками протокола v4.2.1 (перенесено из PLAN_V4 и PLAN_WEB_FEATURES)

Источник: публичный бандл `/remote/v4/4.2.1/`. Отдельные фичи, требующие
собственного IPC-протокола, платформенных разрешений или дополнительной
нативной реализации.

- [ ] **Интерактивная панель терминала и браузера** (side pane Terminal/Browser):
      подключить `terminal` IPC-канал + V4 `backgroundBashOutputV4`; для
      браузера — открытие во внешнем браузере. Сейчас заглушки.
- [ ] **Git Graph** (сейчас заглушка «not available in mobile client yet») —
      через `git` / `git-checkpoint` IPC.
- [ ] **WebView: инъекция темы** (`localStorage['zcode-theme']`) до загрузки,
      чтобы не мигал светлый фон (в бандле уже есть bootstrap-логика темы).
- [ ] **WebView: сохранение cookies/сессии** между запусками.
- [ ] **WebView: pinch-to-zoom** вдобавок к кнопкам масштаба.
- [ ] **WebView: кнопка «поделиться скриншотом»** текущего экрана задачи.
- [ ] **Хранение/безопасность**: `flutter_secure_storage` для `hash`,
      маскирование `hash` в UI, предупреждение перед Share, дедупликация
      устройств, индикатор TTL токена, share intent / deep link.
- [ ] **Прочие UI-фичи веба**: редактирование имени/описания задачи,
      эмодзи-реакции (`reaction-burst`), выбор размера шрифта, настройки
      уведомлений и производительности, compact/stacked layout.
