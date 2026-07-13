# Changelog — ZCode Remote

## Unreleased

_Нет записей._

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
