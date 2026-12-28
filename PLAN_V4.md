# План актуализации под ZCode Web Remote v4.2.1

Источник истины: публичный бандл веб-клиента `/remote/v4/4.2.1/`
(`https://zcode.z.ai/remote/v4?sid=…&mid=…&name=…&app_version=4.2.1`).

Все пункты плана реализованы (коммиты `148abbf`, `45d7da2`, `d168942`,
`d47783a`, `e0e3dd3`). Детали — в [CHANGELOG.md](CHANGELOG.md) и
[README.md](README.md).

## Что осталось за рамками плана (не из бандла веба / отдельные фичи)

- [ ] Виртуализация длинных inline-диффов.
- [ ] Интерактивная панель терминала и браузера, Git Graph.
- [ ] WebView: инъекция темы, сохранение cookies, pinch-to-zoom.
- [ ] Безопасность: `flutter_secure_storage`, маскирование `hash`,
      предупреждение перед Share.
