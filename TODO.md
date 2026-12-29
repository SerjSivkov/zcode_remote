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

## Live-мониторинг (готовый нативный режим)

Статус: ✅ работает. Улучшения:

## Хранение / модель сессии

- [ ] Импорт ссылки через share intent (кидать из браузера/мессенджера).
- [ ] Deep link `zcode-remote://` для мгновенного добавления сессии.

## WebView-режим

- [ ] Кнопка «поделиться скриншотом» текущего экрана задачи.

## Качество / инфраструктура

- [ ] Виджет-тесты для экранов (список сессий, Live).

## Безопасность

- [ ] Предупреждение при добавлении чужой ссылки (это полный доступ к
      удалённому управлению устройством).
- [ ] Опциональный биометрический замок на вход в приложение.
- [ ] Автоматическая очистка буфера обмена после вставки/сканирования ссылки.
- [ ] Таймаут бездействия сессии: закрытие relay-подключения при долгом фоне.

## Двусторонняя коммуникация с агентом

Статус: 🟡 follow-up, панель действий, permission и stop реализованы;
остались retry/очереди и голосовой ввод.

- [ ] Голосовой ввод сообщений (`speech_to_text`) для мобильного удобства.
- [ ] Шеринг отдельных сообщений / результата задачи.
- [ ] Поиск по истории чата.

## UX и управление сессиями


## Live monitoring и чат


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

## За рамками протокола v4.2.1 (перенесено из PLAN_V4 и PLAN_WEB_FEATURES)

Источник: публичный бандл `/remote/v4/4.2.1/`. Отдельные фичи, требующие
собственного IPC-протокола, платформенных разрешений или дополнительной
нативной реализации.

- [ ] **Интерактивная панель терминала и браузера** (side pane Terminal/Browser):
      подключить `terminal` IPC-канал + V4 `backgroundBashOutputV4`; для
      браузера — открытие во внешнем браузере. Сейчас заглушки.
- [ ] **Git Graph** (сейчас заглушка «not available in mobile client yet») —
      через `git` / `git-checkpoint` IPC.
- [ ] **Прочие UI-фичи веба**: редактирование имени/описания задачи,
      эмодзи-реакции (`reaction-burst`), выбор размера шрифта, настройки
      уведомлений и производительности, compact/stacked layout.
