# TODO — zcode_remote

Идеи по улучшению. Сгруппировано по приоритету. Отмечай `[x]` по мере
реализации.

## Легенда статуса протокола
- ✅ Реализовано и проверено вживую
- 🟡 Реализован транспорт, нужен словарь каналов/методов
- ⬜ Не начато

---

## RPC-bridge (нативный стрим сообщений/диффов)

Статус: 🟡 транспорт + словарь готовы и проверены вживую; осталось UI и модели.

Что уже сделано и **проверено на живой сессии**:
- Хэндшейк relay (auth_init → HMAC proof → auth_ack). ✅
- `workspace-list` (живой список задач/воркспейсов). ✅
- `workspace-bridge-open` → `workspace-bridge-ready`. ✅
- Приём IPC `Initialize` (первый rpc-frame). ✅
- **Формат подтверждён:** `rpc-frame.dataBase64` = сырое IPC-тело
  (header[] + data), без 13-байтного socket-заголовка. ✅
- Dart-кодек IPC (value-теги + varint, reader/writer). ✅ (тесты)
- `RpcBridge.call()` / `.listen()` — сериализация Promise/EventListen. ✅
- **Словарь каналов** (`rpc_dictionary.dart`): все 30 каналов, события
  `onDynamicSessionEvent/TaskEvent/WorkspaceEvent`, типы событий. ✅
- **Живая подписка `onDynamicSessionEvent`** на запущенную задачу: пришёл
  `snapshot` + непрерывные `session.event` (tool/text/reasoning/turn). ✅

Осталось для полноценного UI:
- [ ] Модели входящих событий из `session.event` (inner: `turn.started`,
      `text`, `reasoning`, `tool`, `compaction`) и проекций
      (`agent_message_chunk`, `thought`, `tool_call_update`,
      `permission_request`, `task_complete`, …).
- [ ] Разбор `snapshot` (top-level: session, settings, projection, runtime,
      **messages**, todos, todoGroups, slashCommands) — история сообщений
      лежит в `snapshot.messages`.
- [ ] Обработка `PromiseErrorObj` (203) и вложенных Uint8Array
      (`__zcode_rpc_nested_uint8array_v1` + base64) в object-тегах.
- [ ] Реассемблинг по `seq` (проверка пропусков; в web maxBufferedFrames=50).
- [ ] Нативный экран задачи: лента сообщений, thinking-блоки, диффы с
      подсветкой, инлайн permission-ответы (approve/deny) через `call`.
- [ ] Отправка команд: steer/interrupt/permission-response через bridge.
- [ ] LiveMonitorCubit: тап по задаче → openBridge + subscribe + рендер.

## Live-мониторинг (готовый нативный режим)

Статус: ✅ работает. Улучшения:
- [ ] Кэшировать последний снапшот на диск (мгновенный показ при открытии).
- [ ] Фильтр/поиск по задачам, скрытие archived, группировка по воркспейсу.
- [ ] Экспоненциальный backoff при reconnect (сейчас ручной reconnect).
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
- [ ] Локализация: сейчас строки только на русском — вынести в ARB, добавить
      английский (relay-логи в бандле двуязычны).
- [ ] Иконка приложения и splash.
- [ ] README с описанием протокола (ценный артефакт реверса).

## Безопасность

- [ ] Не логировать `hash`/`proof` в проде.
- [ ] Предупреждение при добавлении чужой ссылки (это полный доступ к
      удалённому управлению устройством).
- [ ] Опциональный биометрический замок на вход в приложение.
