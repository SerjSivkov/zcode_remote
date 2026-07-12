# Changelog — ZCode Remote

## Unreleased

- Feat: тема zai (светлая / тёмная / системная) — `ThemeController` +
  `ZaiColors` ThemeExtension; переключатель на экране сессий.
- Feat: локализация en / ru / zh (+ «как в системе») — ARB + `LocaleController`,
  переключатель языка рядом с темой на экране сессий.
- Feat: Live UI как веб remote-control — Organize (By workspace / Timeline),
  Sort by (Created / Updated), collapse-all, refresh; карточки задач со
  статусами Done/Error/Running.
- Feat: новый чат из Live — кнопка «+» открывает Task chat; createTask +
  sendPrompt по RPC, затем нативный чат. Панель настроек композера: mode,
  model (из model-provider), thoughtLevel, insert @/#/. Выбор workspace и
  git-ветки над полем ввода.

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
