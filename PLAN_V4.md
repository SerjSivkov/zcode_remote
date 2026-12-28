# План актуализации под ZCode Web Remote v4.2.1

Источник истины: публичный бандл веб-клиента `/remote/v4/4.2.1/`
(`https://zcode.z.ai/remote/v4?sid=…&mid=…&name=…&app_version=4.2.1`).

## Что уже есть в проекте (по состоянию на d6796fa)

- `lib/relay/rpc_frame_transport.dart` — почти точная копия v4-транспорта веба:
  CRC-32 (ISO-HDLC), `rpc-frame` / `rpc-frame-ack`, фрагментация,
  `BridgeIdentity` (`bridgeSessionId`, `bridgeGeneration`, `recoveryId`),
  ассемблер с fingerprint-дубликатами и sequence-exhaustion. Константы
  (`1 MiB`, `16 MiB`, `64` фрагмента, `30 s`, `256` символов) совпадают.
- `lib/relay/rpc_bridge.dart` — интеграция фреймов, ACK, деградация при
  терминальных фолтах, legacy bare-frames.
- `lib/relay/chat_cubit.dart` — таймауты RPC (25 s bridge init, 30 s
  resume/snapshot, 60 s интерактивные вызовы).

## Что отстаёт от v4.2.1

1. **Relay-жизненный цикл** (`relay_client.dart`): нет экспоненциального
   backoff reconnect (`500 ms → 10 s`, jitter 20 %), нет `waiting_terminal`,
   heartbeat с ACK-таймаутом (10 s / 3 s), `desktopOfflineGraceMs` (15 s),
   `waitingTimeoutMs` (30 s), `socketGeneration` (защита от гонок),
   ignore oversize-сообщений > 1 MiB, status `reconnecting`.
2. **Bridge-open / bootstrap v4**: нет `terminalClientSessionId`,
   `recoveryId`, `taskHostId`, `project`, `bootstrap-request` / `platform-request`
   / `workspace-reconnect-request` / `mobile-task-view-request`;
   `workspace-bridge-open` не привязан к `requestId` ответа.
3. **Backpressure и replay outbound** (`rpc_bridge.dart` + новый
   `rpc_frame_session.dart`): в вебе `QTr` держит replay-буфер
   (high watermark 1 MiB / low 256 KiB, max 2×16 MiB, grace 45 s),
   повторно отсылает неподтверждённые фреймы при `onSendReady`, не шлёт
   новые сообщения при насыщении и деградирует при превышении grace.
   Сейчас `RpcBridge._sendBody()` отправляет фреймы один раз и забывает.
4. **Протокольная точность `rpc_frame_transport.dart`**: `_isCanonicalBase64`
   принимает неканоничный base64 (допускает не-нулевые младшие биты),
   `bridgeGeneration` в `identityFieldValid` не проверяет верхнюю границу
   `2^53-1`, `rpcEnvelopeBytes` не учитывает `server_ts` только при
   presence; нет проверки `rpcEnvelopeBytes` в `accept` на уровне
   `server_ts`; отстали комментарии со ссылками на старые имена из бандла.
5. **Документация**: README до сих пор описывает `/remote/v3` и утверждает,
   что `rpc-frame` «не реализован»; CHANGELOG `Unreleased` пуст; TODO
   содержит устаревший пункт про `seq`-реассемблинг (`onGap`/`resyncFrom`),
   ссылку на несуществующий код, и не описывает v4.2.1.

## План по пунктам (каждый пункт = отдельный коммит + тесты + доки)

- [ ] **П.1. Точность v4 frame-транспорта**: канонический base64, границы
      `2^53-1`, актуальные комментарии и юнит-тесты. Документация:
      `rpc_frame_transport.dart`, `TODO.md`, `CHANGELOG.md`.
- [ ] **П.2. Outbound replay / backpressure (`RpcFrameSession`)**: порт
      `QTr` — replay-буфер, watermarks, grace-таймер, `replayUnacknowledged`,
      `onSendReady`, деградация; интеграция в `RpcBridge`. Тесты.
      Документация: `rpc_frame_session.dart` + `CHANGELOG.md`.
- [ ] **П.3. Relay lifecycle v4**: backoff reconnect, heartbeat ACK-timeout,
      `waiting_terminal`, `desktopOfflineGraceMs`, `waitingTimeoutMs`,
      `socketGeneration`, oversize guard, состояние `reconnecting`. Тесты.
      Документация: `relay_client.dart`, `README.md`, `CHANGELOG.md`.
- [ ] **П.4. v4 bootstrap / bridge-open / requestId-корреляция**:
      `terminalClientSessionId`, `recoveryId`, `bootstrap-request`,
      `platform-request`, `workspace-reconnect-request`,
      `mobile-task-view-request`, привязка `workspace-bridge-ready` к
      `requestId`, `appVersion` в deviceInfo. Тесты + доки.
- [ ] **П.5. Актуализация документации под v4.2.1**: README (en/ru/zh),
      CHANGELOG (Unreleased → 1.2.0), TODO (снять устаревшие пункты,
      зафиксировать расхождения), описание протокола v4.
- [ ] **П.6. Финальная проверка**: `flutter analyze`, `flutter test`,
      `git status`, сверка коммитов с пунктами плана.

## Что остаётся за рамками (не из бандла веба / отдельные фичи)

- [ ] `PromiseErrorObj` (203) и вложенные Uint8Array в `ipc_codec.dart`.
- [ ] Inline permission approve/deny, steer/interrupt.
- [ ] Виртуализация длинных диффов.
