# План: фичи веб-клиента v4.2.1, отсутствующие в нативном приложении

Источник: `/remote/v4/4.2.1` (бандл веб-клиента). Каждый пункт — отдельный
коммит + юнит-тесты + обновление README/CHANGELOG/TODO.

## Что уже есть (после предыдущего цикла)
- relay v4.2.1 (auth, heartbeat, backoff, requestId, `rpc-frame` + replay)
- базовый нативный Live + чат (snapshot / session.event, follow-up, git,
  like/dislike/fork, тема, l10n, QR, WebView, update checker)

## Фичи веба, которых нет в приложении

Выполнено (каждый пункт — отдельный коммит):

| № | Фича | Коммит |
|---|---|---|
| 1 | `pendingInteractions` + `resolveInteraction` / `snoozeInteractionAutoResolution` + sticky-баннер | `304a23d` |
| 2 | Stop generation (команда `stop` + кнопка Stop) | `5eeae4e` |
| 3 | `editUserQuery` + `setFollowupMode` | `708b8d0` |
| 4 | Load earlier messages (`conversationRowsRangeV4`) | `d67a7c9` |
| 5 | Goal / Workflow runs / Background works / Subagents | `7d5625d` |
| 6 | Usage / токены / кэш / стоимость (`TaskUsage`) | `4e9392c` |
| 7 | Attachments V4 + превью файлов | `e412684` |
| 8 | Conversation share | `196661a` |
| 9 | Live-поиск, фильтр архива, уведомления о статусах | `cad1cdd` |
| 10 | Graceful degradation bootstrap version mismatch + WebView fallback | `2e17e39` |
| 11 | IPC codec: promiseCancel, PromiseErrorObj, nested Uint8Array, varint guard | `c5ef423` |
| 12 | Документация и TODO | текущий коммит |

---

1. **Обработка `pendingInteractions` и ответы на разрешения / elicitation**
   (`permission.request`, `userInput.request`, `state.updated` с
   `pendingInteractions`) + команды `resolveInteraction` / `snoozeInteractionAutoResolution`
   + UI: sticky-баннер «Агент ждёт ответа» в чате и на задаче Live, карточка
   разрешения с вариантами (allow / deny / allowAlways / custom response),
   форма ввода для `userInput`.
2. **Остановка генерации (`stop`)**: кнопка Stop в композере при running,
   команда `stop` через `zcode-agent` / V4 command envelope, откат optimistic
   состояния.
3. **Редактирование / переотправка последнего сообщения (`editUserQuery`)** и
   **очередь сообщений (`followupMode`: enqueue / steer / clearQueueAndSend /
   keepQueueAndSend)**: в вебе композер умеет ставить сообщения в очередь и
   редактировать последний запрос.
4. **История постранично (`conversationRowsRangeV4` / `load earlier messages`)**:
   кнопка «Загрузить предыдущие сообщения» в чате сейчас no-op.
5. **План (independentPlanState / `plan` в композере)**: индикатор плана,
   команды `planApproval` через `resolveInteraction`, переключение plan mode.
6. **Цели / Goal (pauseGoal / resumeGoal / sendGoalCommand)** и
   **фоновые задачи (cancelBackgroundWork)** — отображение статуса цели и
   кнопки паузы/возобновления.
7. **Workflow Runs (workflowRuns, workflowRunDeltas, артефакты,
   `resumeWorkflowRun` / `amendWorkflowRunSettings` / `startSavedWorkflow`)**:
   в чате веба есть карточки запусков workflow с графом фаз и артефактами.
8. **Subagents / Background works**: отображение вложенных/subagent-сообщений
   и фоновых работ в ленте чата.
9. **Usage /_tokens / стоимость задачи**: в вебе есть статистика токенов и
   стоимости в шапке/профиле; в приложении метрики задачи помечены TODO.
10. **Attachments в композере** (`attachmentBeginV4` / `attachmentChunkV4` /
    `attachmentCommitV4` / `attachmentAbortV4` / `attachmentReadV4` /
    `attachmentPreviewSourceV4`) — загрузка файлов и预просмотр медиа.
11. **Шаринг / экспорт чата (`conversationShare`)**: создание share-ссылки на
    задачу/сообщение с выбором scope (conversation/tools/generated).
12. **Интерактивная панель терминала и браузера** (side pane Terminal/Browser):
    сейчас заглушки; нативном можно подключить `terminal` IPC-канал + V4
    `backgroundBashOutputV4`, а для браузера — открытие во внешнем браузере.
13. **Git Graph** (сейчас заглушка «not available in mobile client yet») —
    через `git` / `git-checkpoint` IPC.
14. **Поиск по задачам и фильтр архива** в Live (архив уже парсится в
    `RemoteTask`, но не фильтруется); поиск по истории чата.
15. **Уведомления о смене статуса задачи / permission_request**
    (`task-notification` + `notification.permissionRequired` из веба).
16. **Graceful degradation при смене протокола** (`bootstrap-response`
    `desktopAppVersion` mismatch → баннер «обновите приложение» + WebView fallback).
17. **Улучшения IPC-кодека**: `IpcRequest.promiseCancel` (101), неизвестные
    теги, `PromiseErrorObj` (203) и вложенные Uint8Array
    (`__zcode_rpc_nested_uint8array_v1`), защита varint от переполнения.
18. **WebView-режим**: инъекция темы до загрузки, сохранение cookies/сессии,
    pinch-to-zoom, кнопка «поделиться скриншотом».
19. **Хранение / безопасность**: `flutter_secure_storage` для `hash`,
    маскирование `hash` в UI, предупреждение перед Share, дедупликация
    устройств, индикатор TTL токена, share intent / deep link.
20. **Прочие UI-фичи веба**: смена имени/описания задачи, Slack-эмодзи-реакции
    (`reaction-burst`), выбор шрифта/размера текста, настройки уведомлений,
    настройки производительности, выбор интерфейса (compact/stacked).

> Порядок и объём реализаций уточняются по мере проверки доступности IPC-методов
> на десктопе: часть V4-методов (`*V4`) может требовать отдельный handshake
> (`helloConversationV4` / `initializeConversationV4`), поэтому для каждой фичи
> предусматривается fallback на уже работающие `zcode-task` / `zcode-session`.
