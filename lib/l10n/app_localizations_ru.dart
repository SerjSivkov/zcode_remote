// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Russian (`ru`).
class AppLocalizationsRu extends AppLocalizations {
  AppLocalizationsRu([String locale = 'ru']) : super(locale);

  @override
  String get appTitle => 'ZCode Remote';

  @override
  String get savedRemoteSessions => 'Сохранённые удалённые сессии';

  @override
  String get aboutTooltip => 'О приложении';

  @override
  String get chooseThemeTooltip => 'Выбрать тему';

  @override
  String get chooseLanguageTooltip => 'Выбрать язык';

  @override
  String get addSession => 'Добавить сессию';

  @override
  String get sessionsInfoBanner =>
      'Вставьте ссылку remote zcode с рабочего стола, чтобы отслеживать воркспейсы и задачи. Если QR-код или токен истекли — скопируйте свежую ссылку и добавьте снова.';

  @override
  String get sessionsOnThisDevice => 'Сессии на этом устройстве';

  @override
  String sessionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count сессии',
      many: '$count сессий',
      few: '$count сессии',
      one: '1 сессия',
    );
    return '$_temp0';
  }

  @override
  String get noSavedSessions => 'Нет сохранённых сессий';

  @override
  String get emptyStateHint =>
      'Скопируйте ссылку трансляции из zcode на компьютере и вставьте её здесь.';

  @override
  String get sessionAdded => 'Сессия добавлена';

  @override
  String get sessionTokenRefreshed => 'Токен сессии обновлён';

  @override
  String get couldNotParseLink => 'Не удалось разобрать ссылку';

  @override
  String get sessionName => 'Имя сессии';

  @override
  String get reset => 'Сбросить';

  @override
  String get cancel => 'Отмена';

  @override
  String get save => 'Сохранить';

  @override
  String get linkCopied => 'Ссылка скопирована';

  @override
  String shareSubject(String name) {
    return 'zcode: $name';
  }

  @override
  String get deleteSessionTitle => 'Удалить сессию?';

  @override
  String deleteSessionBody(String name) {
    return 'Сессия «$name» будет удалена из списка. Это не влияет на сессию на устройстве.';
  }

  @override
  String get delete => 'Удалить';

  @override
  String get aboutTitle => 'О приложении';

  @override
  String versionLabel(String version) {
    return 'Версия $version';
  }

  @override
  String get aboutDescription =>
      'Удобный просмотрщик сессий zcode, транслируемых с устройства. Открывайте сессию во встроенном браузере с масштабом, полноэкранным режимом и обновлением — или используйте нативный Live-монитор.';

  @override
  String get checkForUpdates => 'Проверить обновления';

  @override
  String get licenseTitle => 'Лицензия';

  @override
  String get licenseMitBody =>
      'MIT License\nCopyright (c) 2026 SerjSivkov\n\nPermission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:\n\nThe above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.\n\nTHE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.';

  @override
  String get termsOfUseTitle => 'Условия использования';

  @override
  String get termsOfUseBody =>
      'Проект предназначен для удобного просмотра ваших собственных сессий zcode. Ссылка даёт полный доступ к удалённому управлению — не передавайте её третьим лицам и не добавляйте чужие ссылки. Автор не несёт ответственности за использование приложения.';

  @override
  String get openSourceLicenses => 'Лицензии открытого ПО';

  @override
  String get githubProject => 'Проект на GitHub';

  @override
  String get donate => 'Пожертвовать';

  @override
  String get close => 'Закрыть';

  @override
  String get checkingForUpdates => 'Проверка обновлений…';

  @override
  String get couldNotCheckForUpdates => 'Не удалось проверить обновления';

  @override
  String get latestVersion => 'У вас актуальная версия';

  @override
  String get themeSystemDefault => 'Как в системе';

  @override
  String get themeDark => 'Тёмная тема';

  @override
  String get themeLight => 'Светлая тема';

  @override
  String get languageSystemDefault => 'Как в системе';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageRussian => 'Русский';

  @override
  String get languageChinese => '中文';

  @override
  String get backTooltip => 'Назад';

  @override
  String get remoteControlTitle => 'ZCode remote control';

  @override
  String get relayWaiting => 'Ожидание…';

  @override
  String get relayConnecting => 'Подключение…';

  @override
  String get relayAuthenticating => 'Аутентификация…';

  @override
  String get relayDesktopOffline => 'Десктоп офлайн';

  @override
  String get relayConnected => 'Подключено к этому окну на десктопе';

  @override
  String get relayConnectionLost => 'Соединение потеряно';

  @override
  String get noConnectionToRelay => 'Нет соединения с relay.';

  @override
  String get reconnect => 'Переподключить';

  @override
  String get desktopOfflineDataHint =>
      'Устройство на relay, но десктоп офлайн. Данные появятся, когда zcode на устройстве будет онлайн.';

  @override
  String get noWorkspacesOrTasks =>
      'Нет воркспейсов или задач на этом устройстве.';

  @override
  String get liveInfoBanner =>
      'Это подключение может просматривать проекты, задачи и сессии, открытые на устройстве. Если QR-код истечёт, вернитесь на десктоп и подключитесь снова.';

  @override
  String get workspacesAndTasksTitle =>
      'Воркспейсы и задачи на этом устройстве';

  @override
  String workspaceTaskSummary(int workspaceCount, int taskCount) {
    return '$workspaceCount воркспейсов · $taskCount задач';
  }

  @override
  String get collapseAllWorkspacesTooltip => 'Свернуть все воркспейсы';

  @override
  String get refreshWorkspacesTasksTooltip => 'Обновить воркспейсы и задачи';

  @override
  String get organizeTasks => 'Организация задач';

  @override
  String get byWorkspace => 'По воркспейсу';

  @override
  String get timeline => 'Таймлайн';

  @override
  String get sortBy => 'Сортировка';

  @override
  String get sortCreatedTime => 'Время создания';

  @override
  String get sortUpdatedTime => 'Время обновления';

  @override
  String get workspaceKindLocal => 'Local';

  @override
  String tasksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count задачи',
      many: '$count задач',
      few: '$count задачи',
      one: '1 задача',
    );
    return '$_temp0';
  }

  @override
  String get noTasksInWorkspace => 'В этом воркспейсе нет задач.';

  @override
  String get newChatComingSoon => 'Создание нового чата скоро будет доступно.';

  @override
  String get taskChatTitle => 'Чат задачи';

  @override
  String get newChatGreeting => 'Уже поздно — не торопись';

  @override
  String get chatPlaceholderNewTask =>
      'Спросите ZCode о чём угодно: @ — файлы и папки, / — команды и агенты, \$ — skills, # — связанные чаты';

  @override
  String get chatPlaceholderFollowUp => 'Запросите доработки или уточнения';

  @override
  String get addContextTooltip => 'Добавить контекст';

  @override
  String get insertAtMention => 'Вставить @ mention';

  @override
  String get insertHashSession => 'Вставить # session';

  @override
  String get insertSlashCommand => 'Вставить / command';

  @override
  String get switchModeTooltip => 'Сменить режим';

  @override
  String get modeAskBeforeChanges => 'Спрашивать перед изменениями';

  @override
  String get modeAskBeforeChangesDesc => 'Спрашивать перед правками файлов.';

  @override
  String get modeEditAutomatically => 'Редактировать автоматически';

  @override
  String get modeEditAutomaticallyDesc => 'Править файлы без подтверждения.';

  @override
  String get modePlan => 'Режим плана';

  @override
  String get modePlanDesc => 'Сначала план, потом правки.';

  @override
  String get modeFullAccess => 'Полный доступ';

  @override
  String get modeFullAccessDesc => 'Меньше подтверждений.';

  @override
  String get chooseModelTooltip => 'Выбрать модель';

  @override
  String get noModelsAvailable => 'Нет моделей с десктопа.';

  @override
  String get thoughtLevelTooltip => 'Уровень рассуждений';

  @override
  String get thoughtLevelLow => 'Low';

  @override
  String get thoughtLevelMedium => 'Medium';

  @override
  String get thoughtLevelHigh => 'High';

  @override
  String get thoughtLevelExtraHigh => 'Extra high';

  @override
  String get chooseWorkspaceTooltip => 'Выбрать воркспейс';

  @override
  String get searchWorkspacesHint => 'Поиск воркспейсов';

  @override
  String get switchGitBranchTooltip => 'Сменить ветку Git';

  @override
  String get searchBranchesHint => 'Поиск веток';

  @override
  String get branchesSectionTitle => 'Branches';

  @override
  String get noBranchesAvailable => 'Нет доступных веток.';

  @override
  String get createAndSwitchBranch => 'Создать и переключиться на новую ветку…';

  @override
  String get newBranchNameHint => 'Имя ветки';

  @override
  String get createAction => 'Создать';

  @override
  String get gitGraph => 'Git Graph';

  @override
  String get gitGraphComingSoon =>
      'Git Graph пока недоступен в мобильном клиенте.';

  @override
  String get sendMessage => 'Отправить';

  @override
  String get untitledTask => '(без названия)';

  @override
  String get taskStatusDone => 'Готово';

  @override
  String get taskStatusError => 'Ошибка';

  @override
  String get taskStatusRunning => 'Работает';

  @override
  String get taskStatusIdle => 'Ожидание';

  @override
  String get timelineToday => 'Сегодня';

  @override
  String get timelineYesterday => 'Вчера';

  @override
  String get timelineLastWeek => 'На прошлой неделе';

  @override
  String get timelineEarlierThisMonth => 'Ранее в этом месяце';

  @override
  String get timelineOlder => 'Ранее';

  @override
  String get updatedUnknown => 'Обновлено —';

  @override
  String get updatedJustNow => 'Обновлено только что';

  @override
  String updatedAge(String age) {
    return 'Обновлено $age';
  }

  @override
  String get ageUnknown => '—';

  @override
  String get ageJustNow => 'только что';

  @override
  String ageMinutes(int count) {
    return '$countм';
  }

  @override
  String ageHours(int count) {
    return '$countч';
  }

  @override
  String ageDays(int count) {
    return '$countд';
  }

  @override
  String ageMonths(int count) {
    return '$countмес';
  }

  @override
  String ageYears(int count) {
    return '$countг';
  }

  @override
  String openedLabel(String age) {
    return 'Открыто $age';
  }

  @override
  String tokenLabel(String age) {
    return 'Токен $age';
  }

  @override
  String get tokenMayBeExpired => 'Токен мог истечь';

  @override
  String get sessionActionsTooltip => 'Действия с сессией';

  @override
  String get openWebInterface => 'Открыть веб-интерфейс';

  @override
  String get rename => 'Переименовать';

  @override
  String get copyLink => 'Копировать ссылку';

  @override
  String get share => 'Поделиться';

  @override
  String sessionSidLabel(String shortSid) {
    return 'sid $shortSid';
  }

  @override
  String get addSessionTitle => 'Добавить сессию';

  @override
  String get addSessionDescription =>
      'Вставьте ссылку вида zcode.z.ai/remote/…. Если сессия с таким sid уже есть — токен обновится.';

  @override
  String get pasteFromClipboardTooltip => 'Вставить из буфера';

  @override
  String get clearTooltip => 'Очистить';

  @override
  String get scanQrCode => 'Сканировать QR-код';

  @override
  String get saveSession => 'Сохранить сессию';

  @override
  String get invalidZcodeLink =>
      'Не похоже на ссылку zcode (нет параметра sid).';

  @override
  String get scanQrTitle => 'Сканировать QR';

  @override
  String get flashlightTooltip => 'Вспышка';

  @override
  String get switchCameraTooltip => 'Сменить камеру';

  @override
  String get scanQrHint =>
      'Наведите камеру на QR-код трансляции zcode на экране устройства.';

  @override
  String get cameraPermissionDenied =>
      'Нет доступа к камере. Разрешите доступ в настройках, чтобы сканировать QR-код.';

  @override
  String get cameraUnsupported =>
      'Камера не поддерживается на этом устройстве.';

  @override
  String cameraStartFailed(String errorCode) {
    return 'Не удалось запустить камеру: $errorCode.';
  }

  @override
  String get refreshTooltip => 'Обновить';

  @override
  String get backInSession => 'Назад в сессии';

  @override
  String get forward => 'Вперёд';

  @override
  String get openInBrowser => 'Открыть в браузере';

  @override
  String get zoomOutTooltip => 'Уменьшить';

  @override
  String get zoomInTooltip => 'Увеличить';

  @override
  String get rotateScreenTooltip => 'Повернуть экран';

  @override
  String get fullscreenTooltip => 'Полный экран';

  @override
  String get failedToLoadSession => 'Не удалось загрузить сессию';

  @override
  String get tokenLikelyExpired =>
      'Токен, скорее всего, истёк. Скопируйте свежую ссылку с десктопа и добавьте сессию снова.';

  @override
  String get retry => 'Повторить';

  @override
  String get openInBrowserShort => 'В браузере';

  @override
  String updateAvailableTitle(String version) {
    return 'Доступна версия $version';
  }

  @override
  String get whatsNew => 'Что нового:';

  @override
  String get later => 'Позже';

  @override
  String get openRelease => 'Открыть релиз';

  @override
  String get connectingToSession => 'Подключение к сессии…';

  @override
  String get chatLoadError => 'Ошибка загрузки чата.';

  @override
  String get noMessagesYet => 'Сообщений пока нет.';

  @override
  String get jumpToLastMessageTooltip => 'К последнему сообщению';

  @override
  String get roleYou => 'Вы';

  @override
  String get roleAgent => 'Агент';

  @override
  String get roleSystem => 'Система';

  @override
  String get reasoningTitle => 'Размышления';

  @override
  String get outputTruncated => '… (обрезано)';

  @override
  String get agentWorking => 'Агент работает…';

  @override
  String changedFilesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count файла изменено',
      many: '$count файлов изменено',
      few: '$count файла изменено',
      one: '1 файл изменён',
    );
    return '$_temp0';
  }

  @override
  String get timeAgoNever => 'никогда';

  @override
  String get timeAgoJustNow => 'только что';

  @override
  String timeAgoMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count мин назад',
      many: '$count мин назад',
      few: '$count мин назад',
      one: '1 мин назад',
    );
    return '$_temp0';
  }

  @override
  String timeAgoHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count ч назад',
      many: '$count ч назад',
      few: '$count ч назад',
      one: '1 ч назад',
    );
    return '$_temp0';
  }

  @override
  String timeAgoDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count дн назад',
      many: '$count дн назад',
      few: '$count дн назад',
      one: '1 дн назад',
    );
    return '$_temp0';
  }

  @override
  String timeAgoWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count нед назад',
      many: '$count нед назад',
      few: '$count нед назад',
      one: '1 нед назад',
    );
    return '$_temp0';
  }

  @override
  String timeAgoMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count мес назад',
      many: '$count мес назад',
      few: '$count мес назад',
      one: '1 мес назад',
    );
    return '$_temp0';
  }

  @override
  String timeAgoYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count г назад',
      many: '$count г назад',
      few: '$count г назад',
      one: '1 г назад',
    );
    return '$_temp0';
  }

  @override
  String workedFor(String duration) {
    return 'Работал $duration';
  }

  @override
  String thoughtFor(String duration) {
    return '$duration';
  }

  @override
  String get thoughtLabel => 'Размышление';

  @override
  String get expandSidePane => 'Открыть боковую панель';

  @override
  String get collapseSidePane => 'Скрыть боковую панель';

  @override
  String get openTab => 'Открыть вкладку';

  @override
  String get chooseTabToOpen => 'Выберите вкладку для боковой панели.';

  @override
  String get sidePaneReview => 'Обзор';

  @override
  String get sidePaneTerminal => 'Терминал';

  @override
  String get sidePaneBrowser => 'Браузер';

  @override
  String get gitSourceUnstaged => 'Несохранённые';

  @override
  String get gitSourceStaged => 'В индексе';

  @override
  String get gitReviewEmpty => 'Нет изменений в этом источнике';

  @override
  String get gitDiffUnavailable => 'Дифф для этого файла недоступен';

  @override
  String get browserDesktopOnly =>
      'Панель браузера доступна только на десктопе';

  @override
  String get terminalNativeComingSoon =>
      'Интерактивный терминал в нативном приложении пока недоступен. Используйте web remote для полной поддержки терминала.';

  @override
  String get searchTabsTooltip => 'Поиск вкладок';

  @override
  String get addTabTooltip => 'Добавить вкладку';

  @override
  String get chatBridgeNotReady => 'Ожидание подключения чата…';

  @override
  String get pinTask => 'Закрепить задачу';

  @override
  String get unpinTask => 'Открепить задачу';

  @override
  String get renameTask => 'Переименовать задачу';

  @override
  String get renameTaskHint => 'Название задачи';

  @override
  String get archiveTask => 'Архивировать задачу';

  @override
  String get archiveTaskConfirmTitle => 'Архивировать задачу?';

  @override
  String get archiveTaskConfirmBody =>
      'Задача будет перемещена в архив на рабочем столе.';

  @override
  String get markAsUnread => 'Пометить непрочитанной';

  @override
  String get copyPath => 'Копировать путь';

  @override
  String get copyTaskPath => 'Копировать путь задачи';

  @override
  String get copyLogPath => 'Копировать путь к логу';

  @override
  String get copySessionId => 'Копировать ID сессии';

  @override
  String get viewModelTrajectory => 'Траектория модели';

  @override
  String get reportIssue => 'Сообщить о проблеме';

  @override
  String copiedLabel(String label) {
    return 'Скопировано: $label';
  }

  @override
  String get taskPinned => 'Задача закреплена';

  @override
  String get taskUnpinned => 'Задача откреплена';

  @override
  String get taskPinFailed => 'Не удалось закрепить задачу';

  @override
  String get taskRenamed => 'Задача переименована';

  @override
  String get taskRenameFailed => 'Не удалось переименовать задачу';

  @override
  String get taskArchived => 'Задача архивирована';

  @override
  String get taskArchiveFailed => 'Не удалось архивировать задачу';

  @override
  String get taskMarkedUnread => 'Помечено как непрочитанное';

  @override
  String get taskMarkUnreadFailed => 'Не удалось пометить непрочитанной';

  @override
  String get feedbackOpened => 'Тикет обратной связи создан на рабочем столе';

  @override
  String get feedbackCopiedToClipboard =>
      'Шаблон обратной связи скопирован в буфер';

  @override
  String feedbackTaskTitle(String title) {
    return 'Обратная связь по задаче: $title';
  }

  @override
  String get feedbackTaskHeading => '## Обратная связь по задаче';

  @override
  String get feedbackTaskInfo => 'Информация о задаче:';

  @override
  String feedbackTaskTitleLine(String title) {
    return 'Название: $title';
  }

  @override
  String feedbackTaskIdLine(String id) {
    return 'ID задачи: $id';
  }

  @override
  String feedbackTaskWorkspaceLine(String path) {
    return 'Workspace: $path';
  }

  @override
  String feedbackTaskSessionPathLine(String path) {
    return 'Файл сессии: $path';
  }

  @override
  String feedbackTaskLogPathLine(String path) {
    return 'Файл лога: $path';
  }

  @override
  String get feedbackProblemSection => 'Что пошло не так?';

  @override
  String get feedbackSupplementHint => '(опишите здесь)';

  @override
  String get feedbackExpectedResultSection => 'Что вы ожидали?';

  @override
  String get modelTrajectoryDesktopOnly =>
      'Траектория модели доступна только на десктопе';

  @override
  String get copyMessageTooltip => 'Копировать';

  @override
  String get likeMessageTooltip => 'Нравится';

  @override
  String get likedMessageTooltip => 'Нравится';

  @override
  String get dislikeMessageTooltip => 'Не нравится';

  @override
  String get dislikedMessageTooltip => 'Не нравится';

  @override
  String get forkMessageTooltip => 'Ответвить';

  @override
  String get forkMessageForking => 'Создание ответвления…';

  @override
  String get forkMessageFailed => 'Не удалось создать ответвление';

  @override
  String get loadEarlierMessages => 'Загрузить ранние сообщения';

  @override
  String get scrollToBottom => 'Прокрутить вниз';

  @override
  String get expandChangedFiles => 'Развернуть изменённые файлы';

  @override
  String get expandToolDetails => 'Развернуть детали инструмента';

  @override
  String get toolExplore => 'Поиск';

  @override
  String get toolEdited => 'Изменено';

  @override
  String get durationFewSeconds => 'несколько секунд';

  @override
  String get chatPermissionRequired => 'Агент ждёт вашего решения';

  @override
  String get chatInputRequired => 'Агент ждёт вашего ответа';

  @override
  String get chatPermissionResponseFailed =>
      'Не удалось отправить ответ. Попробуйте снова.';

  @override
  String get chatPermissionFreeTextHint => 'Комментарий (необязательно)…';

  @override
  String get chatPermissionSubmit => 'Отправить';

  @override
  String get chatPermissionSnooze => 'Позже';

  @override
  String get chatStop => 'Остановить';

  @override
  String get chatStopFailed => 'Не удалось остановить агента';

  @override
  String get chatEditLastRequest => 'Изменить последний запрос';

  @override
  String get chatFollowupMode => 'Режим очереди';

  @override
  String get chatFollowupQueue => 'В очередь во время работы';

  @override
  String get chatFollowupGuide => 'Ждать агента';

  @override
  String get chatEditRequestFailed => 'Не удалось изменить последний запрос';

  @override
  String get chatGoalPause => 'Пауза цели';

  @override
  String get chatGoalResume => 'Продолжить цель';

  @override
  String get chatWorkflowRun => 'Запуск workflow';

  @override
  String get chatStatusCardFailed => 'Не удалось обновить активность';

  @override
  String get chatUsageTooltip => 'Расход задачи';

  @override
  String get chatAddAttachment => 'Прикрепить файл';

  @override
  String get chatAttachmentTooLarge => 'Файл больше 20 МиБ';

  @override
  String get chatAttachmentUploadFailed => 'Не удалось загрузить вложение';

  @override
  String get chatShareTitle => 'Поделиться чатом';

  @override
  String get chatShareTitleLabel => 'Заголовок';

  @override
  String get chatShareAccessLabel => 'Доступ';

  @override
  String get chatShareAccessLink => 'По ссылке';

  @override
  String get chatShareAccessPrivate => 'Приватный';

  @override
  String get chatSharePublish => 'Создать ссылку';

  @override
  String get chatShareTooltip => 'Поделиться чатом';

  @override
  String get liveSearchTasks => 'Поиск задач';

  @override
  String get liveSearchHint => 'Название или воркспейс…';

  @override
  String get liveShowArchived => 'Показать архив';

  @override
  String get liveNoMatchingTasks => 'Задачи не найдены';

  @override
  String get protocolMismatchTitle => 'Рекомендуется обновление';

  @override
  String protocolMismatchBody(Object version) {
    return 'Версия ZCode на компьютере — $version. Обновите ZCode Remote для полной совместимости или продолжите в веб-интерфейсе.';
  }

  @override
  String get protocolMismatchOpenWeb => 'Открыть веб-интерфейс';

  @override
  String get protocolMismatchContinue => 'Продолжить';

  @override
  String get sessionShareWarningTitle => 'Поделиться полным доступом?';

  @override
  String get sessionShareWarningBody =>
      'Эта ссылка даёт полный доступ к удалённому управлению устройством. Любой, у кого она есть, сможет управлять компьютером. Продолжить?';

  @override
  String get sessionShareFullLink => 'Поделиться полной ссылкой';

  @override
  String get sessionCopySafeIdentity => 'Скопировать имя / sid';

  @override
  String get sessionShareConfirm => 'Поделиться';

  @override
  String get viewerPinchZoomTooltip => 'Масштаб жестом';

  @override
  String get greetingMorning => 'Доброе утро';

  @override
  String get greetingNoon => 'Добрый день';

  @override
  String get greetingAfternoon => 'Хорошего дня';

  @override
  String get greetingEvening => 'Добрый вечер';

  @override
  String get greetingLateNight => 'Уже поздно — не торопись';

  @override
  String chatWorkingFor(Object duration) {
    return 'Работает $duration';
  }

  @override
  String get relayNoNetwork => 'Нет сети для подключения к relay';

  @override
  String get workspaceSwitching => 'Переключение воркспейса…';

  @override
  String get chatQueueTitle => 'Очередь сообщений';

  @override
  String get chatQueueDelivery => 'Отправка';

  @override
  String get chatQueueSendNow => 'Отправить сейчас';

  @override
  String get chatQueueEnqueue => 'В очередь';

  @override
  String get chatQueueClearAndSend => 'Очистить очередь и отправить';

  @override
  String get chatQueueKeepAndSend => 'Сохранить очередь и отправить';

  @override
  String get chatQueueRunNow => 'Выполнить сейчас';

  @override
  String get chatQueueDelete => 'Удалить';

  @override
  String get chatQueueEdit => 'Изменить';

  @override
  String get chatQueueEmpty => 'Очередь пуста';

  @override
  String chatTodoSteps(Object done, Object total) {
    return 'Шаги ($done/$total)';
  }

  @override
  String get exportDiagnosticLog => 'Экспорт лога диагностики';

  @override
  String get diagnosticLogEmpty => 'Событий диагностики пока нет';

  @override
  String get sessionExpiredTitle => 'Сессия истекла';

  @override
  String get sessionExpiredBody =>
      'Ссылка удалённого управления устарела. На компьютере заново откройте веб-трансляцию и скопируйте новую ссылку, затем вставьте её здесь — история сессии сохранится.';

  @override
  String get sessionConflictTitle => 'Сессию перехватило другое устройство';

  @override
  String get sessionConflictBody =>
      'К тому же компьютеру подключилось другое устройство. Если это вы — скопируйте новую ссылку с компьютера, чтобы вернуть управление.';

  @override
  String get refreshTokenAction => 'Обновить токен';

  @override
  String get liveStatusFilter => 'Фильтр по статусу';

  @override
  String get liveStatusAll => 'Все статусы';

  @override
  String get bookmarkMessage => 'В закладки';

  @override
  String get bookmarkedMessage => 'В закладках';

  @override
  String get sessionSearchHint => 'Поиск сессий…';

  @override
  String get sessionShowArchived => 'Показать архив';

  @override
  String get sessionArchive => 'В архив';

  @override
  String get sessionUnarchive => 'Из архива';

  @override
  String get sessionExport => 'Экспорт сессий';

  @override
  String get sessionImport => 'Импорт сессий';

  @override
  String get sessionSameDeviceHint =>
      'Для этого устройства уже есть ссылка. Добавить всё равно?';

  @override
  String sessionTokenExpiresIn(Object duration) {
    return 'Токен истечёт через $duration';
  }

  @override
  String get sessionTokenExpired => 'Токен истёк';

  @override
  String get sessionOnboardingTitle => 'Как подключиться';

  @override
  String get sessionOnboardingBody =>
      'Включите веб-трансляцию на компьютере, скопируйте ссылку или отсканируйте QR, затем вставьте её здесь. Когда ссылка истечёт, скопируйте новую с тем же sid — история сохранится.';

  @override
  String get viewerShareScreenshot => 'Поделиться скриншотом';

  @override
  String get viewerScreenshotFailed => 'Не удалось сделать скриншот';

  @override
  String get chatFontSize => 'Размер шрифта в чате';

  @override
  String get dynamicColors => 'Динамические цвета (Material You)';

  @override
  String get foreignLinkWarningTitle => 'Полный доступ к устройству';

  @override
  String get foreignLinkWarningBody =>
      'Эта ссылка даёт полное удалённое управление устройством. Добавляйте только свои ссылки или ссылки с явного разрешения владельца. Продолжить?';

  @override
  String get foreignLinkConfirm => 'Это моё устройство';

  @override
  String get biometricLock => 'Биометрическая блокировка';

  @override
  String get biometricUnlockTitle => 'Разблокировать ZCode Remote';

  @override
  String get biometricUnlockSubtitle =>
      'Подтвердите личность для доступа к сессиям';

  @override
  String get biometricUnlockButton => 'Разблокировать';

  @override
  String get voiceInput => 'Голосовой ввод';

  @override
  String get voiceListening => 'Слушаю…';

  @override
  String get chatSearchHistory => 'Поиск по чату';

  @override
  String get chatShareMessage => 'Поделиться сообщением';

  @override
  String get crashReportingOptIn => 'Отчёты о сбоях (по желанию)';

  @override
  String get anonymousAnalyticsOptIn => 'Анонимная статистика (по желанию)';

  @override
  String get feedbackTitle => 'Сообщить о проблеме';

  @override
  String get feedbackDescription => 'Опишите, что произошло';

  @override
  String get feedbackIncludeLogs => 'Включить диагностику';

  @override
  String get feedbackSubmit => 'Отправить по почте';

  @override
  String get feedbackNoMail => 'Почтовое приложение не найдено';

  @override
  String get inAppUpdateAvailable => 'Обновление готово к установке';

  @override
  String get inAppUpdateInstall => 'Установить обновление';

  @override
  String shortcutOpenSession(Object name) {
    return 'Открыть $name';
  }

  @override
  String get terminalStart => 'Запустить терминал';

  @override
  String get terminalInputHint => 'Команда…';

  @override
  String get terminalExited => 'Терминал завершён';

  @override
  String get terminalSend => 'Отправить';

  @override
  String get browserOpenExternal => 'Открыть во внешнем браузере';

  @override
  String get gitGraphTitle => 'Git Graph';

  @override
  String get gitGraphRefresh => 'Обновить';

  @override
  String get gitGraphLoadMore => 'Загрузить ещё';

  @override
  String get gitGraphEmpty => 'Коммитов нет';

  @override
  String get gitGraphCommit => 'Коммит';

  @override
  String get gitGraphFiles => 'Изменённые файлы';

  @override
  String get reactionLike => 'Нравится';

  @override
  String get reactionDislike => 'Не нравится';

  @override
  String get reactionClear => 'Убрать реакцию';

  @override
  String get settingsNotifications => 'Уведомления';

  @override
  String get settingsPerformance => 'Производительность';

  @override
  String get layoutCompact => 'Компактный';

  @override
  String get layoutStacked => 'Списком';

  @override
  String get taskDescriptionHint => 'Описание задачи';

  @override
  String get zcodeSignInTitle => 'Вход в ZCode';

  @override
  String get zcodeSignInBody =>
      'Web Remote v4.2.3 требует входа в аккаунт ZCode. Откроется браузер для авторизации, после чего приложение получит короткоживущий токен relay.';
}
