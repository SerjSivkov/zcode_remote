// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for English (`en`).
class AppLocalizationsEn extends AppLocalizations {
  AppLocalizationsEn([String locale = 'en']) : super(locale);

  @override
  String get appTitle => 'ZCode Remote';

  @override
  String get savedRemoteSessions => 'Saved remote sessions';

  @override
  String get aboutTooltip => 'About';

  @override
  String get chooseThemeTooltip => 'Choose theme';

  @override
  String get chooseLanguageTooltip => 'Choose language';

  @override
  String get addSession => 'Add session';

  @override
  String get sessionsInfoBanner =>
      'Paste a zcode remote link from your desktop to monitor workspaces and tasks. If the QR code or token expires, copy a fresh link and add it again.';

  @override
  String get sessionsOnThisDevice => 'Sessions on this device';

  @override
  String sessionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count sessions',
      one: '1 session',
    );
    return '$_temp0';
  }

  @override
  String get noSavedSessions => 'No saved sessions';

  @override
  String get emptyStateHint =>
      'Copy a broadcast link from zcode on your desktop and paste it here.';

  @override
  String get sessionAdded => 'Session added';

  @override
  String get sessionTokenRefreshed => 'Session token refreshed';

  @override
  String get couldNotParseLink => 'Could not parse the link';

  @override
  String get sessionName => 'Session name';

  @override
  String get reset => 'Reset';

  @override
  String get cancel => 'Cancel';

  @override
  String get save => 'Save';

  @override
  String get linkCopied => 'Link copied';

  @override
  String shareSubject(String name) {
    return 'zcode: $name';
  }

  @override
  String get deleteSessionTitle => 'Delete session?';

  @override
  String deleteSessionBody(String name) {
    return 'Session «$name» will be removed from the list. This does not affect the session on the device.';
  }

  @override
  String get delete => 'Delete';

  @override
  String get aboutTitle => 'About';

  @override
  String versionLabel(String version) {
    return 'Version $version';
  }

  @override
  String get aboutDescription =>
      'Convenient viewer for zcode sessions streamed from a device. Open a session in the built-in browser with zoom, fullscreen, and refresh — or use the native Live monitor.';

  @override
  String get checkForUpdates => 'Check for updates';

  @override
  String get licenseTitle => 'License';

  @override
  String get licenseMitBody =>
      'MIT License\nCopyright (c) 2026 SerjSivkov\n\nPermission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:\n\nThe above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.\n\nTHE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.';

  @override
  String get termsOfUseTitle => 'Terms of use';

  @override
  String get termsOfUseBody =>
      'This project is for conveniently viewing your own zcode sessions. The link grants full remote-control access — do not share it with third parties or add someone else\'s links. The author is not responsible for how the app is used.';

  @override
  String get openSourceLicenses => 'Open-source licenses';

  @override
  String get githubProject => 'GitHub project';

  @override
  String get donate => 'Donate';

  @override
  String get close => 'Close';

  @override
  String get checkingForUpdates => 'Checking for updates…';

  @override
  String get couldNotCheckForUpdates => 'Could not check for updates';

  @override
  String get latestVersion => 'You have the latest version';

  @override
  String get themeSystemDefault => 'System default';

  @override
  String get themeDark => 'Dark theme';

  @override
  String get themeLight => 'Light theme';

  @override
  String get languageSystemDefault => 'System default';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageRussian => 'Русский';

  @override
  String get languageChinese => '中文';

  @override
  String get backTooltip => 'Back';

  @override
  String get remoteControlTitle => 'ZCode remote control';

  @override
  String get relayWaiting => 'Waiting…';

  @override
  String get relayConnecting => 'Connecting…';

  @override
  String get relayAuthenticating => 'Authenticating…';

  @override
  String get relayDesktopOffline => 'Desktop offline';

  @override
  String get relayConnected => 'Connected to this desktop window';

  @override
  String get relayConnectionLost => 'Connection lost';

  @override
  String get noConnectionToRelay => 'No connection to the relay.';

  @override
  String get reconnect => 'Reconnect';

  @override
  String get desktopOfflineDataHint =>
      'Device is on the relay, but the desktop is offline. Data will appear when zcode on the device is online.';

  @override
  String get noWorkspacesOrTasks => 'No workspaces or tasks on this device.';

  @override
  String get liveInfoBanner =>
      'This connection can view the projects, tasks, and sessions currently open on this device. If the QR code expires, return to desktop and connect again.';

  @override
  String get workspacesAndTasksTitle => 'Workspaces and tasks on this device';

  @override
  String workspaceTaskSummary(int workspaceCount, int taskCount) {
    return '$workspaceCount workspaces · $taskCount tasks';
  }

  @override
  String get collapseAllWorkspacesTooltip => 'Collapse all workspaces';

  @override
  String get refreshWorkspacesTasksTooltip => 'Refresh workspaces and tasks';

  @override
  String get organizeTasks => 'Organize tasks';

  @override
  String get byWorkspace => 'By workspace';

  @override
  String get timeline => 'Timeline';

  @override
  String get sortBy => 'Sort by';

  @override
  String get sortCreatedTime => 'Created time';

  @override
  String get sortUpdatedTime => 'Updated time';

  @override
  String get workspaceKindLocal => 'Local';

  @override
  String tasksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count tasks',
      one: '1 task',
    );
    return '$_temp0';
  }

  @override
  String get noTasksInWorkspace => 'No tasks in this workspace.';

  @override
  String get newChatComingSoon => 'Creating a new chat is coming soon.';

  @override
  String get taskChatTitle => 'Task chat';

  @override
  String get newChatGreeting => 'It\'s late, take it easy';

  @override
  String get chatPlaceholderNewTask =>
      'Ask ZCode anything, @ for files, folders, or whiteboards, / for commands or agents, \$ for skills, # for related conversations';

  @override
  String get chatPlaceholderFollowUp => 'Ask for follow-up changes';

  @override
  String get addContextTooltip => 'Add context';

  @override
  String get insertAtMention => 'Insert @ mention';

  @override
  String get insertHashSession => 'Insert # session';

  @override
  String get insertSlashCommand => 'Insert / command';

  @override
  String get switchModeTooltip => 'Switch mode';

  @override
  String get modeAskBeforeChanges => 'Ask before changes';

  @override
  String get modeAskBeforeChangesDesc => 'Ask before file changes.';

  @override
  String get modeEditAutomatically => 'Edit automatically';

  @override
  String get modeEditAutomaticallyDesc => 'Edit files automatically.';

  @override
  String get modePlan => 'Plan mode';

  @override
  String get modePlanDesc => 'Plan before editing.';

  @override
  String get modeFullAccess => 'Full access';

  @override
  String get modeFullAccessDesc => 'Run with fewer confirmations.';

  @override
  String get chooseModelTooltip => 'Choose model';

  @override
  String get noModelsAvailable => 'No models available from desktop.';

  @override
  String get thoughtLevelTooltip => 'Thought level';

  @override
  String get thoughtLevelLow => 'Low';

  @override
  String get thoughtLevelMedium => 'Medium';

  @override
  String get thoughtLevelHigh => 'High';

  @override
  String get thoughtLevelExtraHigh => 'Extra high';

  @override
  String get chooseWorkspaceTooltip => 'Choose workspace';

  @override
  String get searchWorkspacesHint => 'Search workspaces';

  @override
  String get switchGitBranchTooltip => 'Switch Git branch';

  @override
  String get searchBranchesHint => 'Search branches';

  @override
  String get branchesSectionTitle => 'Branches';

  @override
  String get noBranchesAvailable => 'No branches available.';

  @override
  String get createAndSwitchBranch => 'Create and switch to new branch...';

  @override
  String get newBranchNameHint => 'Branch name';

  @override
  String get createAction => 'Create';

  @override
  String get gitGraph => 'Git Graph';

  @override
  String get gitGraphComingSoon =>
      'Git Graph is not available in the mobile client yet.';

  @override
  String get sendMessage => 'Send';

  @override
  String get untitledTask => '(untitled)';

  @override
  String get taskStatusDone => 'Done';

  @override
  String get taskStatusError => 'Error';

  @override
  String get taskStatusRunning => 'Running';

  @override
  String get taskStatusIdle => 'Idle';

  @override
  String get timelineToday => 'Today';

  @override
  String get timelineYesterday => 'Yesterday';

  @override
  String get timelineLastWeek => 'Last week';

  @override
  String get timelineEarlierThisMonth => 'Earlier this month';

  @override
  String get timelineOlder => 'Older';

  @override
  String get updatedUnknown => 'Updated —';

  @override
  String get updatedJustNow => 'Updated just now';

  @override
  String updatedAge(String age) {
    return 'Updated $age';
  }

  @override
  String get ageUnknown => '—';

  @override
  String get ageJustNow => 'just now';

  @override
  String ageMinutes(int count) {
    return '${count}m';
  }

  @override
  String ageHours(int count) {
    return '${count}h';
  }

  @override
  String ageDays(int count) {
    return '${count}d';
  }

  @override
  String ageMonths(int count) {
    return '${count}mo';
  }

  @override
  String ageYears(int count) {
    return '${count}y';
  }

  @override
  String openedLabel(String age) {
    return 'Opened $age';
  }

  @override
  String tokenLabel(String age) {
    return 'Token $age';
  }

  @override
  String get tokenMayBeExpired => 'Token may be expired';

  @override
  String get sessionActionsTooltip => 'Session actions';

  @override
  String get openWebInterface => 'Open web interface';

  @override
  String get rename => 'Rename';

  @override
  String get copyLink => 'Copy link';

  @override
  String get share => 'Share';

  @override
  String sessionSidLabel(String shortSid) {
    return 'sid $shortSid';
  }

  @override
  String get addSessionTitle => 'Add session';

  @override
  String get addSessionDescription =>
      'Paste a link like zcode.z.ai/remote/…. If a session with the same sid already exists, its token will be refreshed.';

  @override
  String get pasteFromClipboardTooltip => 'Paste from clipboard';

  @override
  String get clearTooltip => 'Clear';

  @override
  String get scanQrCode => 'Scan QR code';

  @override
  String get saveSession => 'Save session';

  @override
  String get invalidZcodeLink =>
      'This does not look like a zcode link (missing sid).';

  @override
  String get scanQrTitle => 'Scan QR';

  @override
  String get flashlightTooltip => 'Flashlight';

  @override
  String get switchCameraTooltip => 'Switch camera';

  @override
  String get scanQrHint =>
      'Point the camera at the zcode broadcast QR code on the device screen.';

  @override
  String get cameraPermissionDenied =>
      'No camera access. Allow access in Settings to scan QR codes.';

  @override
  String get cameraUnsupported => 'Camera is not supported on this device.';

  @override
  String cameraStartFailed(String errorCode) {
    return 'Could not start the camera: $errorCode.';
  }

  @override
  String get refreshTooltip => 'Refresh';

  @override
  String get backInSession => 'Back in session';

  @override
  String get forward => 'Forward';

  @override
  String get openInBrowser => 'Open in browser';

  @override
  String get zoomOutTooltip => 'Zoom out';

  @override
  String get zoomInTooltip => 'Zoom in';

  @override
  String get rotateScreenTooltip => 'Rotate screen';

  @override
  String get fullscreenTooltip => 'Fullscreen';

  @override
  String get failedToLoadSession => 'Failed to load the session';

  @override
  String get tokenLikelyExpired =>
      'The token has likely expired. Copy a fresh link from the desktop and add the session again.';

  @override
  String get retry => 'Retry';

  @override
  String get openInBrowserShort => 'In browser';

  @override
  String updateAvailableTitle(String version) {
    return 'Version $version is available';
  }

  @override
  String get whatsNew => 'What\'s new:';

  @override
  String get later => 'Later';

  @override
  String get openRelease => 'Open release';

  @override
  String get connectingToSession => 'Connecting to session…';

  @override
  String get chatLoadError => 'Failed to load chat.';

  @override
  String get noMessagesYet => 'No messages yet.';

  @override
  String get jumpToLastMessageTooltip => 'Jump to latest message';

  @override
  String get roleYou => 'You';

  @override
  String get roleAgent => 'Agent';

  @override
  String get roleSystem => 'System';

  @override
  String get reasoningTitle => 'Reasoning';

  @override
  String get outputTruncated => '… (truncated)';

  @override
  String get agentWorking => 'Agent is working…';

  @override
  String changedFilesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count files changed',
      one: '1 file changed',
    );
    return '$_temp0';
  }

  @override
  String get timeAgoNever => 'never';

  @override
  String get timeAgoJustNow => 'just now';

  @override
  String timeAgoMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count min ago',
      one: '1 min ago',
    );
    return '$_temp0';
  }

  @override
  String timeAgoHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count h ago',
      one: '1 h ago',
    );
    return '$_temp0';
  }

  @override
  String timeAgoDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count d ago',
      one: '1 d ago',
    );
    return '$_temp0';
  }

  @override
  String timeAgoWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count wk ago',
      one: '1 wk ago',
    );
    return '$_temp0';
  }

  @override
  String timeAgoMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count mo ago',
      one: '1 mo ago',
    );
    return '$_temp0';
  }

  @override
  String timeAgoYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count y ago',
      one: '1 y ago',
    );
    return '$_temp0';
  }

  @override
  String workedFor(String duration) {
    return 'Worked for $duration';
  }

  @override
  String thoughtFor(String duration) {
    return 'for $duration';
  }

  @override
  String get thoughtLabel => 'Thought';

  @override
  String get expandSidePane => 'Expand side pane';

  @override
  String get collapseSidePane => 'Collapse side pane';

  @override
  String get openTab => 'Open tab';

  @override
  String get chooseTabToOpen => 'Choose a tab to open in the side pane.';

  @override
  String get sidePaneReview => 'Review';

  @override
  String get sidePaneTerminal => 'Terminal';

  @override
  String get sidePaneBrowser => 'Browser';

  @override
  String get gitSourceUnstaged => 'Unstaged';

  @override
  String get gitSourceStaged => 'Staged';

  @override
  String get gitReviewEmpty => 'No changes in this source';

  @override
  String get gitDiffUnavailable => 'Diff unavailable for this file';

  @override
  String get browserDesktopOnly => 'Browser pane is available on desktop only';

  @override
  String get terminalNativeComingSoon =>
      'Interactive terminal is not yet available in the native app. Use web remote for full terminal support.';

  @override
  String get searchTabsTooltip => 'Search tabs';

  @override
  String get addTabTooltip => 'Add tab';

  @override
  String get chatBridgeNotReady => 'Waiting for chat connection…';

  @override
  String get pinTask => 'Pin task';

  @override
  String get unpinTask => 'Unpin task';

  @override
  String get renameTask => 'Rename task';

  @override
  String get renameTaskHint => 'Task title';

  @override
  String get archiveTask => 'Archive task';

  @override
  String get archiveTaskConfirmTitle => 'Archive task?';

  @override
  String get archiveTaskConfirmBody =>
      'This task will be moved to the archive on your desktop.';

  @override
  String get markAsUnread => 'Mark as unread';

  @override
  String get copyPath => 'Copy path';

  @override
  String get copyTaskPath => 'Copy task path';

  @override
  String get copyLogPath => 'Copy log path';

  @override
  String get copySessionId => 'Copy session ID';

  @override
  String get viewModelTrajectory => 'View model trajectory';

  @override
  String get reportIssue => 'Report issue';

  @override
  String copiedLabel(String label) {
    return 'Copied $label';
  }

  @override
  String get taskPinned => 'Task pinned';

  @override
  String get taskUnpinned => 'Task unpinned';

  @override
  String get taskPinFailed => 'Could not pin task';

  @override
  String get taskRenamed => 'Task renamed';

  @override
  String get taskRenameFailed => 'Could not rename task';

  @override
  String get taskArchived => 'Task archived';

  @override
  String get taskArchiveFailed => 'Could not archive task';

  @override
  String get taskMarkedUnread => 'Marked as unread';

  @override
  String get taskMarkUnreadFailed => 'Could not mark as unread';

  @override
  String get feedbackOpened => 'Feedback ticket created on desktop';

  @override
  String get feedbackCopiedToClipboard =>
      'Feedback template copied to clipboard';

  @override
  String feedbackTaskTitle(String title) {
    return 'Task feedback: $title';
  }

  @override
  String get feedbackTaskHeading => '## Task feedback';

  @override
  String get feedbackTaskInfo => 'Task info:';

  @override
  String feedbackTaskTitleLine(String title) {
    return 'Title: $title';
  }

  @override
  String feedbackTaskIdLine(String id) {
    return 'Task ID: $id';
  }

  @override
  String feedbackTaskWorkspaceLine(String path) {
    return 'Workspace: $path';
  }

  @override
  String feedbackTaskSessionPathLine(String path) {
    return 'Session file: $path';
  }

  @override
  String feedbackTaskLogPathLine(String path) {
    return 'Log file: $path';
  }

  @override
  String get feedbackProblemSection => 'What went wrong?';

  @override
  String get feedbackSupplementHint => '(describe here)';

  @override
  String get feedbackExpectedResultSection => 'What did you expect?';

  @override
  String get modelTrajectoryDesktopOnly =>
      'Model trajectory is available on desktop only';

  @override
  String get copyMessageTooltip => 'Copy';

  @override
  String get likeMessageTooltip => 'Like';

  @override
  String get likedMessageTooltip => 'Liked';

  @override
  String get dislikeMessageTooltip => 'Dislike';

  @override
  String get dislikedMessageTooltip => 'Disliked';

  @override
  String get forkMessageTooltip => 'Fork';

  @override
  String get forkMessageForking => 'Forking…';

  @override
  String get forkMessageFailed => 'Failed to fork session';

  @override
  String get loadEarlierMessages => 'Load earlier messages';

  @override
  String get scrollToBottom => 'Scroll to bottom';

  @override
  String get expandChangedFiles => 'Expand changed files';

  @override
  String get expandToolDetails => 'Expand tool details';

  @override
  String get toolExplore => 'Explore';

  @override
  String get toolEdited => 'Edited';

  @override
  String get durationFewSeconds => 'a few seconds';

  @override
  String get chatPermissionRequired => 'Agent awaits your decision';

  @override
  String get chatInputRequired => 'Agent awaits your input';

  @override
  String get chatPermissionResponseFailed =>
      'Could not send your response. Try again.';

  @override
  String get chatPermissionFreeTextHint => 'Optional note…';

  @override
  String get chatPermissionSubmit => 'Submit';

  @override
  String get chatPermissionSnooze => 'Later';

  @override
  String get chatStop => 'Stop';

  @override
  String get chatStopFailed => 'Could not stop the agent';

  @override
  String get chatEditLastRequest => 'Edit last request';

  @override
  String get chatFollowupMode => 'Follow-up delivery';

  @override
  String get chatFollowupQueue => 'Queue while running';

  @override
  String get chatFollowupGuide => 'Wait for agent';

  @override
  String get chatEditRequestFailed => 'Could not edit the last request';

  @override
  String get chatGoalPause => 'Pause goal';

  @override
  String get chatGoalResume => 'Resume goal';

  @override
  String get chatWorkflowRun => 'Workflow run';

  @override
  String get chatStatusCardFailed => 'Could not update activity';

  @override
  String get chatUsageTooltip => 'Task usage';

  @override
  String get chatAddAttachment => 'Attach file';

  @override
  String get chatAttachmentTooLarge => 'File is larger than 20 MiB';

  @override
  String get chatAttachmentUploadFailed => 'Attachment upload failed';

  @override
  String get chatShareTitle => 'Share conversation';

  @override
  String get chatShareTitleLabel => 'Title';

  @override
  String get chatShareAccessLabel => 'Access';

  @override
  String get chatShareAccessLink => 'Anyone with link';

  @override
  String get chatShareAccessPrivate => 'Private';

  @override
  String get chatSharePublish => 'Create share link';

  @override
  String get chatShareTooltip => 'Share conversation';

  @override
  String get liveSearchTasks => 'Search tasks';

  @override
  String get liveSearchHint => 'Title or workspace…';

  @override
  String get liveShowArchived => 'Show archived';

  @override
  String get liveNoMatchingTasks => 'No matching tasks';

  @override
  String get protocolMismatchTitle => 'App update recommended';

  @override
  String protocolMismatchBody(Object version) {
    return 'Desktop ZCode is version $version. Update ZCode Remote for full compatibility, or continue in the web interface.';
  }

  @override
  String get protocolMismatchOpenWeb => 'Open web interface';

  @override
  String get protocolMismatchContinue => 'Continue anyway';

  @override
  String get sessionShareWarningTitle => 'Share full access?';

  @override
  String get sessionShareWarningBody =>
      'This link grants full remote control of your device. Anyone with it can control the desktop. Continue?';

  @override
  String get sessionShareFullLink => 'Share full link';

  @override
  String get sessionCopySafeIdentity => 'Copy name / sid';

  @override
  String get sessionShareConfirm => 'Share';

  @override
  String get viewerPinchZoomTooltip => 'Pinch to zoom';

  @override
  String get greetingMorning => 'Good morning';

  @override
  String get greetingNoon => 'Good day';

  @override
  String get greetingAfternoon => 'Good afternoon';

  @override
  String get greetingEvening => 'Good evening';

  @override
  String get greetingLateNight => 'It\'s late, take it easy';

  @override
  String chatWorkingFor(Object duration) {
    return 'Working for $duration';
  }

  @override
  String get relayNoNetwork => 'No network connection to the relay';

  @override
  String get workspaceSwitching => 'Switching workspace…';

  @override
  String get chatQueueTitle => 'Message queue';

  @override
  String get chatQueueDelivery => 'Delivery';

  @override
  String get chatQueueSendNow => 'Send now';

  @override
  String get chatQueueEnqueue => 'Queue';

  @override
  String get chatQueueClearAndSend => 'Clear queue & send';

  @override
  String get chatQueueKeepAndSend => 'Keep queue & send';

  @override
  String get chatQueueRunNow => 'Run now';

  @override
  String get chatQueueDelete => 'Remove';

  @override
  String get chatQueueEdit => 'Edit';

  @override
  String get chatQueueEmpty => 'Queue is empty';

  @override
  String chatTodoSteps(Object done, Object total) {
    return 'Steps ($done/$total)';
  }

  @override
  String get exportDiagnosticLog => 'Export diagnostic log';

  @override
  String get diagnosticLogEmpty => 'No diagnostic events yet';

  @override
  String get sessionExpiredTitle => 'Session expired';

  @override
  String get sessionExpiredBody =>
      'This remote-control link has expired. On the desktop, reopen Web Remote Control and copy the fresh link, then paste it here — your session history will be kept.';

  @override
  String get sessionConflictTitle => 'Taken over by another device';

  @override
  String get sessionConflictBody =>
      'Another device connected to the same desktop. If this is you, paste a fresh link from the desktop to take control back.';

  @override
  String get refreshTokenAction => 'Refresh token';

  @override
  String get liveStatusFilter => 'Status filter';

  @override
  String get liveStatusAll => 'All statuses';

  @override
  String get bookmarkMessage => 'Bookmark';

  @override
  String get bookmarkedMessage => 'Bookmarked';

  @override
  String get sessionSearchHint => 'Search sessions…';

  @override
  String get sessionShowArchived => 'Show archived';

  @override
  String get sessionArchive => 'Archive';

  @override
  String get sessionUnarchive => 'Unarchive';

  @override
  String get sessionExport => 'Export sessions';

  @override
  String get sessionImport => 'Import sessions';

  @override
  String get sessionSameDeviceHint =>
      'Another link for this device already exists. Add anyway?';

  @override
  String sessionTokenExpiresIn(Object duration) {
    return 'Token expires in $duration';
  }

  @override
  String get sessionTokenExpired => 'Token expired';

  @override
  String get sessionOnboardingTitle => 'How to connect';

  @override
  String get sessionOnboardingBody =>
      'Enable Web Remote Control on your desktop, copy the link or scan its QR code, then paste it here. When the link expires, copy a fresh one with the same sid — history is kept.';

  @override
  String get viewerShareScreenshot => 'Share screenshot';

  @override
  String get viewerScreenshotFailed => 'Could not capture screenshot';

  @override
  String get chatFontSize => 'Chat font size';

  @override
  String get dynamicColors => 'Dynamic colors (Material You)';

  @override
  String get foreignLinkWarningTitle => 'Full remote access';

  @override
  String get foreignLinkWarningBody =>
      'This link grants full remote control of someone else’s device. Only add links you own or have explicit permission to use. Continue?';

  @override
  String get foreignLinkConfirm => 'I own this device';

  @override
  String get biometricLock => 'Biometric lock';

  @override
  String get biometricUnlockTitle => 'Unlock ZCode Remote';

  @override
  String get biometricUnlockSubtitle =>
      'Authenticate to access your remote sessions';

  @override
  String get biometricUnlockButton => 'Unlock';

  @override
  String get voiceInput => 'Voice input';

  @override
  String get voiceListening => 'Listening…';

  @override
  String get chatSearchHistory => 'Search in chat';

  @override
  String get chatShareMessage => 'Share message';

  @override
  String get crashReportingOptIn => 'Crash reporting (opt-in)';

  @override
  String get anonymousAnalyticsOptIn => 'Anonymous usage stats (opt-in)';

  @override
  String get feedbackTitle => 'Report an issue';

  @override
  String get feedbackDescription => 'Describe what happened';

  @override
  String get feedbackIncludeLogs => 'Include diagnostics';

  @override
  String get feedbackSubmit => 'Send via email';

  @override
  String get feedbackNoMail => 'No mail app available';

  @override
  String get inAppUpdateAvailable => 'An update is ready to install';

  @override
  String get inAppUpdateInstall => 'Install update';

  @override
  String shortcutOpenSession(Object name) {
    return 'Open $name';
  }

  @override
  String get terminalStart => 'Start terminal';

  @override
  String get terminalInputHint => 'Command…';

  @override
  String get terminalExited => 'Terminal exited';

  @override
  String get terminalSend => 'Send';

  @override
  String get browserOpenExternal => 'Open in external browser';

  @override
  String get gitGraphTitle => 'Git Graph';

  @override
  String get gitGraphRefresh => 'Refresh';

  @override
  String get gitGraphLoadMore => 'Load more';

  @override
  String get gitGraphEmpty => 'No commits';

  @override
  String get gitGraphCommit => 'Commit';

  @override
  String get gitGraphFiles => 'Changed files';

  @override
  String get reactionLike => 'Like';

  @override
  String get reactionDislike => 'Dislike';

  @override
  String get reactionClear => 'Clear reaction';

  @override
  String get settingsNotifications => 'Notifications';

  @override
  String get settingsPerformance => 'Performance';

  @override
  String get layoutCompact => 'Compact';

  @override
  String get layoutStacked => 'Stacked';

  @override
  String get taskDescriptionHint => 'Task description';

  @override
  String get zcodeSignInTitle => 'Sign in to ZCode';

  @override
  String get zcodeSignInBody =>
      'Web Remote v4.2.3 requires signing in to your ZCode account. The browser will open for authorization; this app then gets a short-lived relay token.';
}
