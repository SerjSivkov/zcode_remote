import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_localizations/flutter_localizations.dart';
import 'package:intl/intl.dart' as intl;

import 'app_localizations_en.dart';
import 'app_localizations_ru.dart';
import 'app_localizations_zh.dart';

// ignore_for_file: type=lint

/// Callers can lookup localized strings with an instance of AppLocalizations
/// returned by `AppLocalizations.of(context)`.
///
/// Applications need to include `AppLocalizations.delegate()` in their app's
/// `localizationDelegates` list, and the locales they support in the app's
/// `supportedLocales` list. For example:
///
/// ```dart
/// import 'l10n/app_localizations.dart';
///
/// return MaterialApp(
///   localizationsDelegates: AppLocalizations.localizationsDelegates,
///   supportedLocales: AppLocalizations.supportedLocales,
///   home: MyApplicationHome(),
/// );
/// ```
///
/// ## Update pubspec.yaml
///
/// Please make sure to update your pubspec.yaml to include the following
/// packages:
///
/// ```yaml
/// dependencies:
///   # Internationalization support.
///   flutter_localizations:
///     sdk: flutter
///   intl: any # Use the pinned version from flutter_localizations
///
///   # Rest of dependencies
/// ```
///
/// ## iOS Applications
///
/// iOS applications define key application metadata, including supported
/// locales, in an Info.plist file that is built into the application bundle.
/// To configure the locales supported by your app, you’ll need to edit this
/// file.
///
/// First, open your project’s ios/Runner.xcworkspace Xcode workspace file.
/// Then, in the Project Navigator, open the Info.plist file under the Runner
/// project’s Runner folder.
///
/// Next, select the Information Property List item, select Add Item from the
/// Editor menu, then select Localizations from the pop-up menu.
///
/// Select and expand the newly-created Localizations item then, for each
/// locale your application supports, add a new item and select the locale
/// you wish to add from the pop-up menu in the Value field. This list should
/// be consistent with the languages listed in the AppLocalizations.supportedLocales
/// property.
abstract class AppLocalizations {
  AppLocalizations(String locale)
    : localeName = intl.Intl.canonicalizedLocale(locale.toString());

  final String localeName;

  static AppLocalizations of(BuildContext context) {
    return Localizations.of<AppLocalizations>(context, AppLocalizations)!;
  }

  static const LocalizationsDelegate<AppLocalizations> delegate =
      _AppLocalizationsDelegate();

  /// A list of this localizations delegate along with the default localizations
  /// delegates.
  ///
  /// Returns a list of localizations delegates containing this delegate along with
  /// GlobalMaterialLocalizations.delegate, GlobalCupertinoLocalizations.delegate,
  /// and GlobalWidgetsLocalizations.delegate.
  ///
  /// Additional delegates can be added by appending to this list in
  /// MaterialApp. This list does not have to be used at all if a custom list
  /// of delegates is preferred or required.
  static const List<LocalizationsDelegate<dynamic>> localizationsDelegates =
      <LocalizationsDelegate<dynamic>>[
        delegate,
        GlobalMaterialLocalizations.delegate,
        GlobalCupertinoLocalizations.delegate,
        GlobalWidgetsLocalizations.delegate,
      ];

  /// A list of this localizations delegate's supported locales.
  static const List<Locale> supportedLocales = <Locale>[
    Locale('en'),
    Locale('ru'),
    Locale('zh'),
  ];

  /// No description provided for @appTitle.
  ///
  /// In en, this message translates to:
  /// **'ZCode Remote'**
  String get appTitle;

  /// No description provided for @savedRemoteSessions.
  ///
  /// In en, this message translates to:
  /// **'Saved remote sessions'**
  String get savedRemoteSessions;

  /// No description provided for @aboutTooltip.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutTooltip;

  /// No description provided for @chooseThemeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Choose theme'**
  String get chooseThemeTooltip;

  /// No description provided for @chooseLanguageTooltip.
  ///
  /// In en, this message translates to:
  /// **'Choose language'**
  String get chooseLanguageTooltip;

  /// No description provided for @addSession.
  ///
  /// In en, this message translates to:
  /// **'Add session'**
  String get addSession;

  /// No description provided for @sessionsInfoBanner.
  ///
  /// In en, this message translates to:
  /// **'Paste a zcode remote link from your desktop to monitor workspaces and tasks. If the QR code or token expires, copy a fresh link and add it again.'**
  String get sessionsInfoBanner;

  /// No description provided for @sessionsOnThisDevice.
  ///
  /// In en, this message translates to:
  /// **'Sessions on this device'**
  String get sessionsOnThisDevice;

  /// No description provided for @sessionsCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 session} other{{count} sessions}}'**
  String sessionsCount(int count);

  /// No description provided for @noSavedSessions.
  ///
  /// In en, this message translates to:
  /// **'No saved sessions'**
  String get noSavedSessions;

  /// No description provided for @emptyStateHint.
  ///
  /// In en, this message translates to:
  /// **'Copy a broadcast link from zcode on your desktop and paste it here.'**
  String get emptyStateHint;

  /// No description provided for @sessionAdded.
  ///
  /// In en, this message translates to:
  /// **'Session added'**
  String get sessionAdded;

  /// No description provided for @sessionTokenRefreshed.
  ///
  /// In en, this message translates to:
  /// **'Session token refreshed'**
  String get sessionTokenRefreshed;

  /// No description provided for @couldNotParseLink.
  ///
  /// In en, this message translates to:
  /// **'Could not parse the link'**
  String get couldNotParseLink;

  /// No description provided for @sessionName.
  ///
  /// In en, this message translates to:
  /// **'Session name'**
  String get sessionName;

  /// No description provided for @reset.
  ///
  /// In en, this message translates to:
  /// **'Reset'**
  String get reset;

  /// No description provided for @cancel.
  ///
  /// In en, this message translates to:
  /// **'Cancel'**
  String get cancel;

  /// No description provided for @save.
  ///
  /// In en, this message translates to:
  /// **'Save'**
  String get save;

  /// No description provided for @linkCopied.
  ///
  /// In en, this message translates to:
  /// **'Link copied'**
  String get linkCopied;

  /// No description provided for @shareSubject.
  ///
  /// In en, this message translates to:
  /// **'zcode: {name}'**
  String shareSubject(String name);

  /// No description provided for @deleteSessionTitle.
  ///
  /// In en, this message translates to:
  /// **'Delete session?'**
  String get deleteSessionTitle;

  /// No description provided for @deleteSessionBody.
  ///
  /// In en, this message translates to:
  /// **'Session «{name}» will be removed from the list. This does not affect the session on the device.'**
  String deleteSessionBody(String name);

  /// No description provided for @delete.
  ///
  /// In en, this message translates to:
  /// **'Delete'**
  String get delete;

  /// No description provided for @aboutTitle.
  ///
  /// In en, this message translates to:
  /// **'About'**
  String get aboutTitle;

  /// No description provided for @versionLabel.
  ///
  /// In en, this message translates to:
  /// **'Version {version}'**
  String versionLabel(String version);

  /// No description provided for @aboutDescription.
  ///
  /// In en, this message translates to:
  /// **'Convenient viewer for zcode sessions streamed from a device. Open a session in the built-in browser with zoom, fullscreen, and refresh — or use the native Live monitor.'**
  String get aboutDescription;

  /// No description provided for @checkForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Check for updates'**
  String get checkForUpdates;

  /// No description provided for @licenseTitle.
  ///
  /// In en, this message translates to:
  /// **'License'**
  String get licenseTitle;

  /// No description provided for @licenseMitBody.
  ///
  /// In en, this message translates to:
  /// **'MIT License\nCopyright (c) 2026 SerjSivkov\n\nPermission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:\n\nThe above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.\n\nTHE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.'**
  String get licenseMitBody;

  /// No description provided for @termsOfUseTitle.
  ///
  /// In en, this message translates to:
  /// **'Terms of use'**
  String get termsOfUseTitle;

  /// No description provided for @termsOfUseBody.
  ///
  /// In en, this message translates to:
  /// **'This project is for conveniently viewing your own zcode sessions. The link grants full remote-control access — do not share it with third parties or add someone else\'s links. The author is not responsible for how the app is used.'**
  String get termsOfUseBody;

  /// No description provided for @openSourceLicenses.
  ///
  /// In en, this message translates to:
  /// **'Open-source licenses'**
  String get openSourceLicenses;

  /// No description provided for @githubProject.
  ///
  /// In en, this message translates to:
  /// **'GitHub project'**
  String get githubProject;

  /// No description provided for @donate.
  ///
  /// In en, this message translates to:
  /// **'Donate'**
  String get donate;

  /// No description provided for @close.
  ///
  /// In en, this message translates to:
  /// **'Close'**
  String get close;

  /// No description provided for @checkingForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Checking for updates…'**
  String get checkingForUpdates;

  /// No description provided for @couldNotCheckForUpdates.
  ///
  /// In en, this message translates to:
  /// **'Could not check for updates'**
  String get couldNotCheckForUpdates;

  /// No description provided for @latestVersion.
  ///
  /// In en, this message translates to:
  /// **'You have the latest version'**
  String get latestVersion;

  /// No description provided for @themeSystemDefault.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get themeSystemDefault;

  /// No description provided for @themeDark.
  ///
  /// In en, this message translates to:
  /// **'Dark theme'**
  String get themeDark;

  /// No description provided for @themeLight.
  ///
  /// In en, this message translates to:
  /// **'Light theme'**
  String get themeLight;

  /// No description provided for @languageSystemDefault.
  ///
  /// In en, this message translates to:
  /// **'System default'**
  String get languageSystemDefault;

  /// No description provided for @languageEnglish.
  ///
  /// In en, this message translates to:
  /// **'English'**
  String get languageEnglish;

  /// No description provided for @languageRussian.
  ///
  /// In en, this message translates to:
  /// **'Русский'**
  String get languageRussian;

  /// No description provided for @languageChinese.
  ///
  /// In en, this message translates to:
  /// **'中文'**
  String get languageChinese;

  /// No description provided for @backTooltip.
  ///
  /// In en, this message translates to:
  /// **'Back'**
  String get backTooltip;

  /// No description provided for @remoteControlTitle.
  ///
  /// In en, this message translates to:
  /// **'ZCode remote control'**
  String get remoteControlTitle;

  /// No description provided for @relayWaiting.
  ///
  /// In en, this message translates to:
  /// **'Waiting…'**
  String get relayWaiting;

  /// No description provided for @relayConnecting.
  ///
  /// In en, this message translates to:
  /// **'Connecting…'**
  String get relayConnecting;

  /// No description provided for @relayAuthenticating.
  ///
  /// In en, this message translates to:
  /// **'Authenticating…'**
  String get relayAuthenticating;

  /// No description provided for @relayDesktopOffline.
  ///
  /// In en, this message translates to:
  /// **'Desktop offline'**
  String get relayDesktopOffline;

  /// No description provided for @relayConnected.
  ///
  /// In en, this message translates to:
  /// **'Connected to this desktop window'**
  String get relayConnected;

  /// No description provided for @relayConnectionLost.
  ///
  /// In en, this message translates to:
  /// **'Connection lost'**
  String get relayConnectionLost;

  /// No description provided for @noConnectionToRelay.
  ///
  /// In en, this message translates to:
  /// **'No connection to the relay.'**
  String get noConnectionToRelay;

  /// No description provided for @reconnect.
  ///
  /// In en, this message translates to:
  /// **'Reconnect'**
  String get reconnect;

  /// No description provided for @desktopOfflineDataHint.
  ///
  /// In en, this message translates to:
  /// **'Device is on the relay, but the desktop is offline. Data will appear when zcode on the device is online.'**
  String get desktopOfflineDataHint;

  /// No description provided for @noWorkspacesOrTasks.
  ///
  /// In en, this message translates to:
  /// **'No workspaces or tasks on this device.'**
  String get noWorkspacesOrTasks;

  /// No description provided for @liveInfoBanner.
  ///
  /// In en, this message translates to:
  /// **'This connection can view the projects, tasks, and sessions currently open on this device. If the QR code expires, return to desktop and connect again.'**
  String get liveInfoBanner;

  /// No description provided for @workspacesAndTasksTitle.
  ///
  /// In en, this message translates to:
  /// **'Workspaces and tasks on this device'**
  String get workspacesAndTasksTitle;

  /// No description provided for @workspaceTaskSummary.
  ///
  /// In en, this message translates to:
  /// **'{workspaceCount} workspaces · {taskCount} tasks'**
  String workspaceTaskSummary(int workspaceCount, int taskCount);

  /// No description provided for @collapseAllWorkspacesTooltip.
  ///
  /// In en, this message translates to:
  /// **'Collapse all workspaces'**
  String get collapseAllWorkspacesTooltip;

  /// No description provided for @refreshWorkspacesTasksTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh workspaces and tasks'**
  String get refreshWorkspacesTasksTooltip;

  /// No description provided for @organizeTasks.
  ///
  /// In en, this message translates to:
  /// **'Organize tasks'**
  String get organizeTasks;

  /// No description provided for @byWorkspace.
  ///
  /// In en, this message translates to:
  /// **'By workspace'**
  String get byWorkspace;

  /// No description provided for @timeline.
  ///
  /// In en, this message translates to:
  /// **'Timeline'**
  String get timeline;

  /// No description provided for @sortBy.
  ///
  /// In en, this message translates to:
  /// **'Sort by'**
  String get sortBy;

  /// No description provided for @sortCreatedTime.
  ///
  /// In en, this message translates to:
  /// **'Created time'**
  String get sortCreatedTime;

  /// No description provided for @sortUpdatedTime.
  ///
  /// In en, this message translates to:
  /// **'Updated time'**
  String get sortUpdatedTime;

  /// No description provided for @workspaceKindLocal.
  ///
  /// In en, this message translates to:
  /// **'Local'**
  String get workspaceKindLocal;

  /// No description provided for @tasksCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 task} other{{count} tasks}}'**
  String tasksCount(int count);

  /// No description provided for @noTasksInWorkspace.
  ///
  /// In en, this message translates to:
  /// **'No tasks in this workspace.'**
  String get noTasksInWorkspace;

  /// No description provided for @newChatComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Creating a new chat is coming soon.'**
  String get newChatComingSoon;

  /// No description provided for @taskChatTitle.
  ///
  /// In en, this message translates to:
  /// **'Task chat'**
  String get taskChatTitle;

  /// No description provided for @newChatGreeting.
  ///
  /// In en, this message translates to:
  /// **'It\'s late, take it easy'**
  String get newChatGreeting;

  /// No description provided for @chatPlaceholderNewTask.
  ///
  /// In en, this message translates to:
  /// **'Ask ZCode anything, @ for files, folders, or whiteboards, / for commands or agents, \$ for skills, # for related conversations'**
  String get chatPlaceholderNewTask;

  /// No description provided for @chatPlaceholderFollowUp.
  ///
  /// In en, this message translates to:
  /// **'Ask for follow-up changes'**
  String get chatPlaceholderFollowUp;

  /// No description provided for @addContextTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add context'**
  String get addContextTooltip;

  /// No description provided for @insertAtMention.
  ///
  /// In en, this message translates to:
  /// **'Insert @ mention'**
  String get insertAtMention;

  /// No description provided for @insertHashSession.
  ///
  /// In en, this message translates to:
  /// **'Insert # session'**
  String get insertHashSession;

  /// No description provided for @insertSlashCommand.
  ///
  /// In en, this message translates to:
  /// **'Insert / command'**
  String get insertSlashCommand;

  /// No description provided for @switchModeTooltip.
  ///
  /// In en, this message translates to:
  /// **'Switch mode'**
  String get switchModeTooltip;

  /// No description provided for @modeAskBeforeChanges.
  ///
  /// In en, this message translates to:
  /// **'Ask before changes'**
  String get modeAskBeforeChanges;

  /// No description provided for @modeAskBeforeChangesDesc.
  ///
  /// In en, this message translates to:
  /// **'Ask before file changes.'**
  String get modeAskBeforeChangesDesc;

  /// No description provided for @modeEditAutomatically.
  ///
  /// In en, this message translates to:
  /// **'Edit automatically'**
  String get modeEditAutomatically;

  /// No description provided for @modeEditAutomaticallyDesc.
  ///
  /// In en, this message translates to:
  /// **'Edit files automatically.'**
  String get modeEditAutomaticallyDesc;

  /// No description provided for @modePlan.
  ///
  /// In en, this message translates to:
  /// **'Plan mode'**
  String get modePlan;

  /// No description provided for @modePlanDesc.
  ///
  /// In en, this message translates to:
  /// **'Plan before editing.'**
  String get modePlanDesc;

  /// No description provided for @modeFullAccess.
  ///
  /// In en, this message translates to:
  /// **'Full access'**
  String get modeFullAccess;

  /// No description provided for @modeFullAccessDesc.
  ///
  /// In en, this message translates to:
  /// **'Run with fewer confirmations.'**
  String get modeFullAccessDesc;

  /// No description provided for @chooseModelTooltip.
  ///
  /// In en, this message translates to:
  /// **'Choose model'**
  String get chooseModelTooltip;

  /// No description provided for @noModelsAvailable.
  ///
  /// In en, this message translates to:
  /// **'No models available from desktop.'**
  String get noModelsAvailable;

  /// No description provided for @thoughtLevelTooltip.
  ///
  /// In en, this message translates to:
  /// **'Thought level'**
  String get thoughtLevelTooltip;

  /// No description provided for @thoughtLevelLow.
  ///
  /// In en, this message translates to:
  /// **'Low'**
  String get thoughtLevelLow;

  /// No description provided for @thoughtLevelMedium.
  ///
  /// In en, this message translates to:
  /// **'Medium'**
  String get thoughtLevelMedium;

  /// No description provided for @thoughtLevelHigh.
  ///
  /// In en, this message translates to:
  /// **'High'**
  String get thoughtLevelHigh;

  /// No description provided for @thoughtLevelExtraHigh.
  ///
  /// In en, this message translates to:
  /// **'Extra high'**
  String get thoughtLevelExtraHigh;

  /// No description provided for @chooseWorkspaceTooltip.
  ///
  /// In en, this message translates to:
  /// **'Choose workspace'**
  String get chooseWorkspaceTooltip;

  /// No description provided for @searchWorkspacesHint.
  ///
  /// In en, this message translates to:
  /// **'Search workspaces'**
  String get searchWorkspacesHint;

  /// No description provided for @switchGitBranchTooltip.
  ///
  /// In en, this message translates to:
  /// **'Switch Git branch'**
  String get switchGitBranchTooltip;

  /// No description provided for @searchBranchesHint.
  ///
  /// In en, this message translates to:
  /// **'Search branches'**
  String get searchBranchesHint;

  /// No description provided for @branchesSectionTitle.
  ///
  /// In en, this message translates to:
  /// **'Branches'**
  String get branchesSectionTitle;

  /// No description provided for @noBranchesAvailable.
  ///
  /// In en, this message translates to:
  /// **'No branches available.'**
  String get noBranchesAvailable;

  /// No description provided for @createAndSwitchBranch.
  ///
  /// In en, this message translates to:
  /// **'Create and switch to new branch...'**
  String get createAndSwitchBranch;

  /// No description provided for @newBranchNameHint.
  ///
  /// In en, this message translates to:
  /// **'Branch name'**
  String get newBranchNameHint;

  /// No description provided for @createAction.
  ///
  /// In en, this message translates to:
  /// **'Create'**
  String get createAction;

  /// No description provided for @gitGraph.
  ///
  /// In en, this message translates to:
  /// **'Git Graph'**
  String get gitGraph;

  /// No description provided for @gitGraphComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Git Graph is not available in the mobile client yet.'**
  String get gitGraphComingSoon;

  /// No description provided for @sendMessage.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get sendMessage;

  /// No description provided for @untitledTask.
  ///
  /// In en, this message translates to:
  /// **'(untitled)'**
  String get untitledTask;

  /// No description provided for @taskStatusDone.
  ///
  /// In en, this message translates to:
  /// **'Done'**
  String get taskStatusDone;

  /// No description provided for @taskStatusError.
  ///
  /// In en, this message translates to:
  /// **'Error'**
  String get taskStatusError;

  /// No description provided for @taskStatusRunning.
  ///
  /// In en, this message translates to:
  /// **'Running'**
  String get taskStatusRunning;

  /// No description provided for @taskStatusIdle.
  ///
  /// In en, this message translates to:
  /// **'Idle'**
  String get taskStatusIdle;

  /// No description provided for @timelineToday.
  ///
  /// In en, this message translates to:
  /// **'Today'**
  String get timelineToday;

  /// No description provided for @timelineYesterday.
  ///
  /// In en, this message translates to:
  /// **'Yesterday'**
  String get timelineYesterday;

  /// No description provided for @timelineLastWeek.
  ///
  /// In en, this message translates to:
  /// **'Last week'**
  String get timelineLastWeek;

  /// No description provided for @timelineEarlierThisMonth.
  ///
  /// In en, this message translates to:
  /// **'Earlier this month'**
  String get timelineEarlierThisMonth;

  /// No description provided for @timelineOlder.
  ///
  /// In en, this message translates to:
  /// **'Older'**
  String get timelineOlder;

  /// No description provided for @updatedUnknown.
  ///
  /// In en, this message translates to:
  /// **'Updated —'**
  String get updatedUnknown;

  /// No description provided for @updatedJustNow.
  ///
  /// In en, this message translates to:
  /// **'Updated just now'**
  String get updatedJustNow;

  /// No description provided for @updatedAge.
  ///
  /// In en, this message translates to:
  /// **'Updated {age}'**
  String updatedAge(String age);

  /// No description provided for @ageUnknown.
  ///
  /// In en, this message translates to:
  /// **'—'**
  String get ageUnknown;

  /// No description provided for @ageJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get ageJustNow;

  /// No description provided for @ageMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count}m'**
  String ageMinutes(int count);

  /// No description provided for @ageHours.
  ///
  /// In en, this message translates to:
  /// **'{count}h'**
  String ageHours(int count);

  /// No description provided for @ageDays.
  ///
  /// In en, this message translates to:
  /// **'{count}d'**
  String ageDays(int count);

  /// No description provided for @ageMonths.
  ///
  /// In en, this message translates to:
  /// **'{count}mo'**
  String ageMonths(int count);

  /// No description provided for @ageYears.
  ///
  /// In en, this message translates to:
  /// **'{count}y'**
  String ageYears(int count);

  /// No description provided for @openedLabel.
  ///
  /// In en, this message translates to:
  /// **'Opened {age}'**
  String openedLabel(String age);

  /// No description provided for @tokenLabel.
  ///
  /// In en, this message translates to:
  /// **'Token {age}'**
  String tokenLabel(String age);

  /// No description provided for @tokenMayBeExpired.
  ///
  /// In en, this message translates to:
  /// **'Token may be expired'**
  String get tokenMayBeExpired;

  /// No description provided for @sessionActionsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Session actions'**
  String get sessionActionsTooltip;

  /// No description provided for @openWebInterface.
  ///
  /// In en, this message translates to:
  /// **'Open web interface'**
  String get openWebInterface;

  /// No description provided for @rename.
  ///
  /// In en, this message translates to:
  /// **'Rename'**
  String get rename;

  /// No description provided for @copyLink.
  ///
  /// In en, this message translates to:
  /// **'Copy link'**
  String get copyLink;

  /// No description provided for @share.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get share;

  /// No description provided for @sessionSidLabel.
  ///
  /// In en, this message translates to:
  /// **'sid {shortSid}'**
  String sessionSidLabel(String shortSid);

  /// No description provided for @addSessionTitle.
  ///
  /// In en, this message translates to:
  /// **'Add session'**
  String get addSessionTitle;

  /// No description provided for @addSessionDescription.
  ///
  /// In en, this message translates to:
  /// **'Paste a link like zcode.z.ai/remote/…. If a session with the same sid already exists, its token will be refreshed.'**
  String get addSessionDescription;

  /// No description provided for @pasteFromClipboardTooltip.
  ///
  /// In en, this message translates to:
  /// **'Paste from clipboard'**
  String get pasteFromClipboardTooltip;

  /// No description provided for @clearTooltip.
  ///
  /// In en, this message translates to:
  /// **'Clear'**
  String get clearTooltip;

  /// No description provided for @scanQrCode.
  ///
  /// In en, this message translates to:
  /// **'Scan QR code'**
  String get scanQrCode;

  /// No description provided for @saveSession.
  ///
  /// In en, this message translates to:
  /// **'Save session'**
  String get saveSession;

  /// No description provided for @invalidZcodeLink.
  ///
  /// In en, this message translates to:
  /// **'This does not look like a zcode link (missing sid).'**
  String get invalidZcodeLink;

  /// No description provided for @scanQrTitle.
  ///
  /// In en, this message translates to:
  /// **'Scan QR'**
  String get scanQrTitle;

  /// No description provided for @flashlightTooltip.
  ///
  /// In en, this message translates to:
  /// **'Flashlight'**
  String get flashlightTooltip;

  /// No description provided for @switchCameraTooltip.
  ///
  /// In en, this message translates to:
  /// **'Switch camera'**
  String get switchCameraTooltip;

  /// No description provided for @scanQrHint.
  ///
  /// In en, this message translates to:
  /// **'Point the camera at the zcode broadcast QR code on the device screen.'**
  String get scanQrHint;

  /// No description provided for @cameraPermissionDenied.
  ///
  /// In en, this message translates to:
  /// **'No camera access. Allow access in Settings to scan QR codes.'**
  String get cameraPermissionDenied;

  /// No description provided for @cameraUnsupported.
  ///
  /// In en, this message translates to:
  /// **'Camera is not supported on this device.'**
  String get cameraUnsupported;

  /// No description provided for @cameraStartFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not start the camera: {errorCode}.'**
  String cameraStartFailed(String errorCode);

  /// No description provided for @refreshTooltip.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get refreshTooltip;

  /// No description provided for @backInSession.
  ///
  /// In en, this message translates to:
  /// **'Back in session'**
  String get backInSession;

  /// No description provided for @forward.
  ///
  /// In en, this message translates to:
  /// **'Forward'**
  String get forward;

  /// No description provided for @openInBrowser.
  ///
  /// In en, this message translates to:
  /// **'Open in browser'**
  String get openInBrowser;

  /// No description provided for @zoomOutTooltip.
  ///
  /// In en, this message translates to:
  /// **'Zoom out'**
  String get zoomOutTooltip;

  /// No description provided for @zoomInTooltip.
  ///
  /// In en, this message translates to:
  /// **'Zoom in'**
  String get zoomInTooltip;

  /// No description provided for @rotateScreenTooltip.
  ///
  /// In en, this message translates to:
  /// **'Rotate screen'**
  String get rotateScreenTooltip;

  /// No description provided for @fullscreenTooltip.
  ///
  /// In en, this message translates to:
  /// **'Fullscreen'**
  String get fullscreenTooltip;

  /// No description provided for @failedToLoadSession.
  ///
  /// In en, this message translates to:
  /// **'Failed to load the session'**
  String get failedToLoadSession;

  /// No description provided for @tokenLikelyExpired.
  ///
  /// In en, this message translates to:
  /// **'The token has likely expired. Copy a fresh link from the desktop and add the session again.'**
  String get tokenLikelyExpired;

  /// No description provided for @retry.
  ///
  /// In en, this message translates to:
  /// **'Retry'**
  String get retry;

  /// No description provided for @openInBrowserShort.
  ///
  /// In en, this message translates to:
  /// **'In browser'**
  String get openInBrowserShort;

  /// No description provided for @updateAvailableTitle.
  ///
  /// In en, this message translates to:
  /// **'Version {version} is available'**
  String updateAvailableTitle(String version);

  /// No description provided for @whatsNew.
  ///
  /// In en, this message translates to:
  /// **'What\'s new:'**
  String get whatsNew;

  /// No description provided for @later.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get later;

  /// No description provided for @openRelease.
  ///
  /// In en, this message translates to:
  /// **'Open release'**
  String get openRelease;

  /// No description provided for @connectingToSession.
  ///
  /// In en, this message translates to:
  /// **'Connecting to session…'**
  String get connectingToSession;

  /// No description provided for @chatLoadError.
  ///
  /// In en, this message translates to:
  /// **'Failed to load chat.'**
  String get chatLoadError;

  /// No description provided for @noMessagesYet.
  ///
  /// In en, this message translates to:
  /// **'No messages yet.'**
  String get noMessagesYet;

  /// No description provided for @jumpToLastMessageTooltip.
  ///
  /// In en, this message translates to:
  /// **'Jump to latest message'**
  String get jumpToLastMessageTooltip;

  /// No description provided for @roleYou.
  ///
  /// In en, this message translates to:
  /// **'You'**
  String get roleYou;

  /// No description provided for @roleAgent.
  ///
  /// In en, this message translates to:
  /// **'Agent'**
  String get roleAgent;

  /// No description provided for @roleSystem.
  ///
  /// In en, this message translates to:
  /// **'System'**
  String get roleSystem;

  /// No description provided for @reasoningTitle.
  ///
  /// In en, this message translates to:
  /// **'Reasoning'**
  String get reasoningTitle;

  /// No description provided for @outputTruncated.
  ///
  /// In en, this message translates to:
  /// **'… (truncated)'**
  String get outputTruncated;

  /// No description provided for @agentWorking.
  ///
  /// In en, this message translates to:
  /// **'Agent is working…'**
  String get agentWorking;

  /// No description provided for @changedFilesCount.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 file changed} other{{count} files changed}}'**
  String changedFilesCount(int count);

  /// No description provided for @timeAgoNever.
  ///
  /// In en, this message translates to:
  /// **'never'**
  String get timeAgoNever;

  /// No description provided for @timeAgoJustNow.
  ///
  /// In en, this message translates to:
  /// **'just now'**
  String get timeAgoJustNow;

  /// No description provided for @timeAgoMinutes.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 min ago} other{{count} min ago}}'**
  String timeAgoMinutes(int count);

  /// No description provided for @timeAgoHours.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 h ago} other{{count} h ago}}'**
  String timeAgoHours(int count);

  /// No description provided for @timeAgoDays.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 d ago} other{{count} d ago}}'**
  String timeAgoDays(int count);

  /// No description provided for @timeAgoWeeks.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 wk ago} other{{count} wk ago}}'**
  String timeAgoWeeks(int count);

  /// No description provided for @timeAgoMonths.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 mo ago} other{{count} mo ago}}'**
  String timeAgoMonths(int count);

  /// No description provided for @timeAgoYears.
  ///
  /// In en, this message translates to:
  /// **'{count, plural, one{1 y ago} other{{count} y ago}}'**
  String timeAgoYears(int count);

  /// No description provided for @workedFor.
  ///
  /// In en, this message translates to:
  /// **'Worked for {duration}'**
  String workedFor(String duration);

  /// No description provided for @thoughtFor.
  ///
  /// In en, this message translates to:
  /// **'for {duration}'**
  String thoughtFor(String duration);

  /// No description provided for @thoughtLabel.
  ///
  /// In en, this message translates to:
  /// **'Thought'**
  String get thoughtLabel;

  /// No description provided for @expandSidePane.
  ///
  /// In en, this message translates to:
  /// **'Expand side pane'**
  String get expandSidePane;

  /// No description provided for @collapseSidePane.
  ///
  /// In en, this message translates to:
  /// **'Collapse side pane'**
  String get collapseSidePane;

  /// No description provided for @openTab.
  ///
  /// In en, this message translates to:
  /// **'Open tab'**
  String get openTab;

  /// No description provided for @chooseTabToOpen.
  ///
  /// In en, this message translates to:
  /// **'Choose a tab to open in the side pane.'**
  String get chooseTabToOpen;

  /// No description provided for @sidePaneReview.
  ///
  /// In en, this message translates to:
  /// **'Review'**
  String get sidePaneReview;

  /// No description provided for @sidePaneTerminal.
  ///
  /// In en, this message translates to:
  /// **'Terminal'**
  String get sidePaneTerminal;

  /// No description provided for @sidePaneBrowser.
  ///
  /// In en, this message translates to:
  /// **'Browser'**
  String get sidePaneBrowser;

  /// No description provided for @gitSourceUnstaged.
  ///
  /// In en, this message translates to:
  /// **'Unstaged'**
  String get gitSourceUnstaged;

  /// No description provided for @gitSourceStaged.
  ///
  /// In en, this message translates to:
  /// **'Staged'**
  String get gitSourceStaged;

  /// No description provided for @gitReviewEmpty.
  ///
  /// In en, this message translates to:
  /// **'No changes in this source'**
  String get gitReviewEmpty;

  /// No description provided for @gitDiffUnavailable.
  ///
  /// In en, this message translates to:
  /// **'Diff unavailable for this file'**
  String get gitDiffUnavailable;

  /// No description provided for @browserDesktopOnly.
  ///
  /// In en, this message translates to:
  /// **'Browser pane is available on desktop only'**
  String get browserDesktopOnly;

  /// No description provided for @terminalNativeComingSoon.
  ///
  /// In en, this message translates to:
  /// **'Interactive terminal is not yet available in the native app. Use web remote for full terminal support.'**
  String get terminalNativeComingSoon;

  /// No description provided for @searchTabsTooltip.
  ///
  /// In en, this message translates to:
  /// **'Search tabs'**
  String get searchTabsTooltip;

  /// No description provided for @addTabTooltip.
  ///
  /// In en, this message translates to:
  /// **'Add tab'**
  String get addTabTooltip;

  /// No description provided for @chatBridgeNotReady.
  ///
  /// In en, this message translates to:
  /// **'Waiting for chat connection…'**
  String get chatBridgeNotReady;

  /// No description provided for @pinTask.
  ///
  /// In en, this message translates to:
  /// **'Pin task'**
  String get pinTask;

  /// No description provided for @unpinTask.
  ///
  /// In en, this message translates to:
  /// **'Unpin task'**
  String get unpinTask;

  /// No description provided for @renameTask.
  ///
  /// In en, this message translates to:
  /// **'Rename task'**
  String get renameTask;

  /// No description provided for @renameTaskHint.
  ///
  /// In en, this message translates to:
  /// **'Task title'**
  String get renameTaskHint;

  /// No description provided for @archiveTask.
  ///
  /// In en, this message translates to:
  /// **'Archive task'**
  String get archiveTask;

  /// No description provided for @archiveTaskConfirmTitle.
  ///
  /// In en, this message translates to:
  /// **'Archive task?'**
  String get archiveTaskConfirmTitle;

  /// No description provided for @archiveTaskConfirmBody.
  ///
  /// In en, this message translates to:
  /// **'This task will be moved to the archive on your desktop.'**
  String get archiveTaskConfirmBody;

  /// No description provided for @markAsUnread.
  ///
  /// In en, this message translates to:
  /// **'Mark as unread'**
  String get markAsUnread;

  /// No description provided for @copyPath.
  ///
  /// In en, this message translates to:
  /// **'Copy path'**
  String get copyPath;

  /// No description provided for @copyTaskPath.
  ///
  /// In en, this message translates to:
  /// **'Copy task path'**
  String get copyTaskPath;

  /// No description provided for @copyLogPath.
  ///
  /// In en, this message translates to:
  /// **'Copy log path'**
  String get copyLogPath;

  /// No description provided for @copySessionId.
  ///
  /// In en, this message translates to:
  /// **'Copy session ID'**
  String get copySessionId;

  /// No description provided for @viewModelTrajectory.
  ///
  /// In en, this message translates to:
  /// **'View model trajectory'**
  String get viewModelTrajectory;

  /// No description provided for @reportIssue.
  ///
  /// In en, this message translates to:
  /// **'Report issue'**
  String get reportIssue;

  /// No description provided for @copiedLabel.
  ///
  /// In en, this message translates to:
  /// **'Copied {label}'**
  String copiedLabel(String label);

  /// No description provided for @taskPinned.
  ///
  /// In en, this message translates to:
  /// **'Task pinned'**
  String get taskPinned;

  /// No description provided for @taskUnpinned.
  ///
  /// In en, this message translates to:
  /// **'Task unpinned'**
  String get taskUnpinned;

  /// No description provided for @taskPinFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not pin task'**
  String get taskPinFailed;

  /// No description provided for @taskRenamed.
  ///
  /// In en, this message translates to:
  /// **'Task renamed'**
  String get taskRenamed;

  /// No description provided for @taskRenameFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not rename task'**
  String get taskRenameFailed;

  /// No description provided for @taskArchived.
  ///
  /// In en, this message translates to:
  /// **'Task archived'**
  String get taskArchived;

  /// No description provided for @taskArchiveFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not archive task'**
  String get taskArchiveFailed;

  /// No description provided for @taskMarkedUnread.
  ///
  /// In en, this message translates to:
  /// **'Marked as unread'**
  String get taskMarkedUnread;

  /// No description provided for @taskMarkUnreadFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not mark as unread'**
  String get taskMarkUnreadFailed;

  /// No description provided for @feedbackOpened.
  ///
  /// In en, this message translates to:
  /// **'Feedback ticket created on desktop'**
  String get feedbackOpened;

  /// No description provided for @feedbackCopiedToClipboard.
  ///
  /// In en, this message translates to:
  /// **'Feedback template copied to clipboard'**
  String get feedbackCopiedToClipboard;

  /// No description provided for @feedbackTaskTitle.
  ///
  /// In en, this message translates to:
  /// **'Task feedback: {title}'**
  String feedbackTaskTitle(String title);

  /// No description provided for @feedbackTaskHeading.
  ///
  /// In en, this message translates to:
  /// **'## Task feedback'**
  String get feedbackTaskHeading;

  /// No description provided for @feedbackTaskInfo.
  ///
  /// In en, this message translates to:
  /// **'Task info:'**
  String get feedbackTaskInfo;

  /// No description provided for @feedbackTaskTitleLine.
  ///
  /// In en, this message translates to:
  /// **'Title: {title}'**
  String feedbackTaskTitleLine(String title);

  /// No description provided for @feedbackTaskIdLine.
  ///
  /// In en, this message translates to:
  /// **'Task ID: {id}'**
  String feedbackTaskIdLine(String id);

  /// No description provided for @feedbackTaskWorkspaceLine.
  ///
  /// In en, this message translates to:
  /// **'Workspace: {path}'**
  String feedbackTaskWorkspaceLine(String path);

  /// No description provided for @feedbackTaskSessionPathLine.
  ///
  /// In en, this message translates to:
  /// **'Session file: {path}'**
  String feedbackTaskSessionPathLine(String path);

  /// No description provided for @feedbackTaskLogPathLine.
  ///
  /// In en, this message translates to:
  /// **'Log file: {path}'**
  String feedbackTaskLogPathLine(String path);

  /// No description provided for @feedbackProblemSection.
  ///
  /// In en, this message translates to:
  /// **'What went wrong?'**
  String get feedbackProblemSection;

  /// No description provided for @feedbackSupplementHint.
  ///
  /// In en, this message translates to:
  /// **'(describe here)'**
  String get feedbackSupplementHint;

  /// No description provided for @feedbackExpectedResultSection.
  ///
  /// In en, this message translates to:
  /// **'What did you expect?'**
  String get feedbackExpectedResultSection;

  /// No description provided for @modelTrajectoryDesktopOnly.
  ///
  /// In en, this message translates to:
  /// **'Model trajectory is available on desktop only'**
  String get modelTrajectoryDesktopOnly;

  /// No description provided for @copyMessageTooltip.
  ///
  /// In en, this message translates to:
  /// **'Copy'**
  String get copyMessageTooltip;

  /// No description provided for @likeMessageTooltip.
  ///
  /// In en, this message translates to:
  /// **'Like'**
  String get likeMessageTooltip;

  /// No description provided for @likedMessageTooltip.
  ///
  /// In en, this message translates to:
  /// **'Liked'**
  String get likedMessageTooltip;

  /// No description provided for @dislikeMessageTooltip.
  ///
  /// In en, this message translates to:
  /// **'Dislike'**
  String get dislikeMessageTooltip;

  /// No description provided for @dislikedMessageTooltip.
  ///
  /// In en, this message translates to:
  /// **'Disliked'**
  String get dislikedMessageTooltip;

  /// No description provided for @forkMessageTooltip.
  ///
  /// In en, this message translates to:
  /// **'Fork'**
  String get forkMessageTooltip;

  /// No description provided for @forkMessageForking.
  ///
  /// In en, this message translates to:
  /// **'Forking…'**
  String get forkMessageForking;

  /// No description provided for @forkMessageFailed.
  ///
  /// In en, this message translates to:
  /// **'Failed to fork session'**
  String get forkMessageFailed;

  /// No description provided for @loadEarlierMessages.
  ///
  /// In en, this message translates to:
  /// **'Load earlier messages'**
  String get loadEarlierMessages;

  /// No description provided for @scrollToBottom.
  ///
  /// In en, this message translates to:
  /// **'Scroll to bottom'**
  String get scrollToBottom;

  /// No description provided for @expandChangedFiles.
  ///
  /// In en, this message translates to:
  /// **'Expand changed files'**
  String get expandChangedFiles;

  /// No description provided for @expandToolDetails.
  ///
  /// In en, this message translates to:
  /// **'Expand tool details'**
  String get expandToolDetails;

  /// No description provided for @toolExplore.
  ///
  /// In en, this message translates to:
  /// **'Explore'**
  String get toolExplore;

  /// No description provided for @toolEdited.
  ///
  /// In en, this message translates to:
  /// **'Edited'**
  String get toolEdited;

  /// No description provided for @durationFewSeconds.
  ///
  /// In en, this message translates to:
  /// **'a few seconds'**
  String get durationFewSeconds;

  /// No description provided for @chatPermissionRequired.
  ///
  /// In en, this message translates to:
  /// **'Agent awaits your decision'**
  String get chatPermissionRequired;

  /// No description provided for @chatInputRequired.
  ///
  /// In en, this message translates to:
  /// **'Agent awaits your input'**
  String get chatInputRequired;

  /// No description provided for @chatPermissionResponseFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not send your response. Try again.'**
  String get chatPermissionResponseFailed;

  /// No description provided for @chatPermissionFreeTextHint.
  ///
  /// In en, this message translates to:
  /// **'Optional note…'**
  String get chatPermissionFreeTextHint;

  /// No description provided for @chatPermissionSubmit.
  ///
  /// In en, this message translates to:
  /// **'Submit'**
  String get chatPermissionSubmit;

  /// No description provided for @chatPermissionSnooze.
  ///
  /// In en, this message translates to:
  /// **'Later'**
  String get chatPermissionSnooze;

  /// No description provided for @chatStop.
  ///
  /// In en, this message translates to:
  /// **'Stop'**
  String get chatStop;

  /// No description provided for @chatStopFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not stop the agent'**
  String get chatStopFailed;

  /// No description provided for @chatEditLastRequest.
  ///
  /// In en, this message translates to:
  /// **'Edit last request'**
  String get chatEditLastRequest;

  /// No description provided for @chatFollowupMode.
  ///
  /// In en, this message translates to:
  /// **'Follow-up delivery'**
  String get chatFollowupMode;

  /// No description provided for @chatFollowupQueue.
  ///
  /// In en, this message translates to:
  /// **'Queue while running'**
  String get chatFollowupQueue;

  /// No description provided for @chatFollowupGuide.
  ///
  /// In en, this message translates to:
  /// **'Wait for agent'**
  String get chatFollowupGuide;

  /// No description provided for @chatEditRequestFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not edit the last request'**
  String get chatEditRequestFailed;

  /// No description provided for @chatGoalPause.
  ///
  /// In en, this message translates to:
  /// **'Pause goal'**
  String get chatGoalPause;

  /// No description provided for @chatGoalResume.
  ///
  /// In en, this message translates to:
  /// **'Resume goal'**
  String get chatGoalResume;

  /// No description provided for @chatWorkflowRun.
  ///
  /// In en, this message translates to:
  /// **'Workflow run'**
  String get chatWorkflowRun;

  /// No description provided for @chatStatusCardFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not update activity'**
  String get chatStatusCardFailed;

  /// No description provided for @chatUsageTooltip.
  ///
  /// In en, this message translates to:
  /// **'Task usage'**
  String get chatUsageTooltip;

  /// No description provided for @chatAddAttachment.
  ///
  /// In en, this message translates to:
  /// **'Attach file'**
  String get chatAddAttachment;

  /// No description provided for @chatAttachmentTooLarge.
  ///
  /// In en, this message translates to:
  /// **'File is larger than 20 MiB'**
  String get chatAttachmentTooLarge;

  /// No description provided for @chatAttachmentUploadFailed.
  ///
  /// In en, this message translates to:
  /// **'Attachment upload failed'**
  String get chatAttachmentUploadFailed;

  /// No description provided for @chatShareTitle.
  ///
  /// In en, this message translates to:
  /// **'Share conversation'**
  String get chatShareTitle;

  /// No description provided for @chatShareTitleLabel.
  ///
  /// In en, this message translates to:
  /// **'Title'**
  String get chatShareTitleLabel;

  /// No description provided for @chatShareAccessLabel.
  ///
  /// In en, this message translates to:
  /// **'Access'**
  String get chatShareAccessLabel;

  /// No description provided for @chatShareAccessLink.
  ///
  /// In en, this message translates to:
  /// **'Anyone with link'**
  String get chatShareAccessLink;

  /// No description provided for @chatShareAccessPrivate.
  ///
  /// In en, this message translates to:
  /// **'Private'**
  String get chatShareAccessPrivate;

  /// No description provided for @chatSharePublish.
  ///
  /// In en, this message translates to:
  /// **'Create share link'**
  String get chatSharePublish;

  /// No description provided for @chatShareTooltip.
  ///
  /// In en, this message translates to:
  /// **'Share conversation'**
  String get chatShareTooltip;

  /// No description provided for @liveSearchTasks.
  ///
  /// In en, this message translates to:
  /// **'Search tasks'**
  String get liveSearchTasks;

  /// No description provided for @liveSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Title or workspace…'**
  String get liveSearchHint;

  /// No description provided for @liveShowArchived.
  ///
  /// In en, this message translates to:
  /// **'Show archived'**
  String get liveShowArchived;

  /// No description provided for @liveNoMatchingTasks.
  ///
  /// In en, this message translates to:
  /// **'No matching tasks'**
  String get liveNoMatchingTasks;

  /// No description provided for @protocolMismatchTitle.
  ///
  /// In en, this message translates to:
  /// **'App update recommended'**
  String get protocolMismatchTitle;

  /// No description provided for @protocolMismatchBody.
  ///
  /// In en, this message translates to:
  /// **'Desktop ZCode is version {version}. Update ZCode Remote for full compatibility, or continue in the web interface.'**
  String protocolMismatchBody(Object version);

  /// No description provided for @protocolMismatchOpenWeb.
  ///
  /// In en, this message translates to:
  /// **'Open web interface'**
  String get protocolMismatchOpenWeb;

  /// No description provided for @protocolMismatchContinue.
  ///
  /// In en, this message translates to:
  /// **'Continue anyway'**
  String get protocolMismatchContinue;

  /// No description provided for @sessionShareWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'Share full access?'**
  String get sessionShareWarningTitle;

  /// No description provided for @sessionShareWarningBody.
  ///
  /// In en, this message translates to:
  /// **'This link grants full remote control of your device. Anyone with it can control the desktop. Continue?'**
  String get sessionShareWarningBody;

  /// No description provided for @sessionShareFullLink.
  ///
  /// In en, this message translates to:
  /// **'Share full link'**
  String get sessionShareFullLink;

  /// No description provided for @sessionCopySafeIdentity.
  ///
  /// In en, this message translates to:
  /// **'Copy name / sid'**
  String get sessionCopySafeIdentity;

  /// No description provided for @sessionShareConfirm.
  ///
  /// In en, this message translates to:
  /// **'Share'**
  String get sessionShareConfirm;

  /// No description provided for @viewerPinchZoomTooltip.
  ///
  /// In en, this message translates to:
  /// **'Pinch to zoom'**
  String get viewerPinchZoomTooltip;

  /// No description provided for @greetingMorning.
  ///
  /// In en, this message translates to:
  /// **'Good morning'**
  String get greetingMorning;

  /// No description provided for @greetingNoon.
  ///
  /// In en, this message translates to:
  /// **'Good day'**
  String get greetingNoon;

  /// No description provided for @greetingAfternoon.
  ///
  /// In en, this message translates to:
  /// **'Good afternoon'**
  String get greetingAfternoon;

  /// No description provided for @greetingEvening.
  ///
  /// In en, this message translates to:
  /// **'Good evening'**
  String get greetingEvening;

  /// No description provided for @greetingLateNight.
  ///
  /// In en, this message translates to:
  /// **'It\'s late, take it easy'**
  String get greetingLateNight;

  /// No description provided for @chatWorkingFor.
  ///
  /// In en, this message translates to:
  /// **'Working for {duration}'**
  String chatWorkingFor(Object duration);

  /// No description provided for @relayNoNetwork.
  ///
  /// In en, this message translates to:
  /// **'No network connection to the relay'**
  String get relayNoNetwork;

  /// No description provided for @workspaceSwitching.
  ///
  /// In en, this message translates to:
  /// **'Switching workspace…'**
  String get workspaceSwitching;

  /// No description provided for @chatQueueTitle.
  ///
  /// In en, this message translates to:
  /// **'Message queue'**
  String get chatQueueTitle;

  /// No description provided for @chatQueueDelivery.
  ///
  /// In en, this message translates to:
  /// **'Delivery'**
  String get chatQueueDelivery;

  /// No description provided for @chatQueueSendNow.
  ///
  /// In en, this message translates to:
  /// **'Send now'**
  String get chatQueueSendNow;

  /// No description provided for @chatQueueEnqueue.
  ///
  /// In en, this message translates to:
  /// **'Queue'**
  String get chatQueueEnqueue;

  /// No description provided for @chatQueueClearAndSend.
  ///
  /// In en, this message translates to:
  /// **'Clear queue & send'**
  String get chatQueueClearAndSend;

  /// No description provided for @chatQueueKeepAndSend.
  ///
  /// In en, this message translates to:
  /// **'Keep queue & send'**
  String get chatQueueKeepAndSend;

  /// No description provided for @chatQueueRunNow.
  ///
  /// In en, this message translates to:
  /// **'Run now'**
  String get chatQueueRunNow;

  /// No description provided for @chatQueueDelete.
  ///
  /// In en, this message translates to:
  /// **'Remove'**
  String get chatQueueDelete;

  /// No description provided for @chatQueueEdit.
  ///
  /// In en, this message translates to:
  /// **'Edit'**
  String get chatQueueEdit;

  /// No description provided for @chatQueueEmpty.
  ///
  /// In en, this message translates to:
  /// **'Queue is empty'**
  String get chatQueueEmpty;

  /// No description provided for @chatTodoSteps.
  ///
  /// In en, this message translates to:
  /// **'Steps ({done}/{total})'**
  String chatTodoSteps(Object done, Object total);

  /// No description provided for @exportDiagnosticLog.
  ///
  /// In en, this message translates to:
  /// **'Export diagnostic log'**
  String get exportDiagnosticLog;

  /// No description provided for @diagnosticLogEmpty.
  ///
  /// In en, this message translates to:
  /// **'No diagnostic events yet'**
  String get diagnosticLogEmpty;

  /// No description provided for @sessionExpiredTitle.
  ///
  /// In en, this message translates to:
  /// **'Session expired'**
  String get sessionExpiredTitle;

  /// No description provided for @sessionExpiredBody.
  ///
  /// In en, this message translates to:
  /// **'This remote-control link has expired. On the desktop, reopen Web Remote Control and copy the fresh link, then paste it here — your session history will be kept.'**
  String get sessionExpiredBody;

  /// No description provided for @sessionConflictTitle.
  ///
  /// In en, this message translates to:
  /// **'Taken over by another device'**
  String get sessionConflictTitle;

  /// No description provided for @sessionConflictBody.
  ///
  /// In en, this message translates to:
  /// **'Another device connected to the same desktop. If this is you, paste a fresh link from the desktop to take control back.'**
  String get sessionConflictBody;

  /// No description provided for @refreshTokenAction.
  ///
  /// In en, this message translates to:
  /// **'Refresh token'**
  String get refreshTokenAction;

  /// No description provided for @liveStatusFilter.
  ///
  /// In en, this message translates to:
  /// **'Status filter'**
  String get liveStatusFilter;

  /// No description provided for @liveStatusAll.
  ///
  /// In en, this message translates to:
  /// **'All statuses'**
  String get liveStatusAll;

  /// No description provided for @bookmarkMessage.
  ///
  /// In en, this message translates to:
  /// **'Bookmark'**
  String get bookmarkMessage;

  /// No description provided for @bookmarkedMessage.
  ///
  /// In en, this message translates to:
  /// **'Bookmarked'**
  String get bookmarkedMessage;

  /// No description provided for @sessionSearchHint.
  ///
  /// In en, this message translates to:
  /// **'Search sessions…'**
  String get sessionSearchHint;

  /// No description provided for @sessionShowArchived.
  ///
  /// In en, this message translates to:
  /// **'Show archived'**
  String get sessionShowArchived;

  /// No description provided for @sessionArchive.
  ///
  /// In en, this message translates to:
  /// **'Archive'**
  String get sessionArchive;

  /// No description provided for @sessionUnarchive.
  ///
  /// In en, this message translates to:
  /// **'Unarchive'**
  String get sessionUnarchive;

  /// No description provided for @sessionExport.
  ///
  /// In en, this message translates to:
  /// **'Export sessions'**
  String get sessionExport;

  /// No description provided for @sessionImport.
  ///
  /// In en, this message translates to:
  /// **'Import sessions'**
  String get sessionImport;

  /// No description provided for @sessionSameDeviceHint.
  ///
  /// In en, this message translates to:
  /// **'Another link for this device already exists. Add anyway?'**
  String get sessionSameDeviceHint;

  /// No description provided for @sessionTokenExpiresIn.
  ///
  /// In en, this message translates to:
  /// **'Token expires in {duration}'**
  String sessionTokenExpiresIn(Object duration);

  /// No description provided for @sessionTokenExpired.
  ///
  /// In en, this message translates to:
  /// **'Token expired'**
  String get sessionTokenExpired;

  /// No description provided for @sessionOnboardingTitle.
  ///
  /// In en, this message translates to:
  /// **'How to connect'**
  String get sessionOnboardingTitle;

  /// No description provided for @sessionOnboardingBody.
  ///
  /// In en, this message translates to:
  /// **'Enable Web Remote Control on your desktop, copy the link or scan its QR code, then paste it here. When the link expires, copy a fresh one with the same sid — history is kept.'**
  String get sessionOnboardingBody;

  /// No description provided for @viewerShareScreenshot.
  ///
  /// In en, this message translates to:
  /// **'Share screenshot'**
  String get viewerShareScreenshot;

  /// No description provided for @viewerScreenshotFailed.
  ///
  /// In en, this message translates to:
  /// **'Could not capture screenshot'**
  String get viewerScreenshotFailed;

  /// No description provided for @chatFontSize.
  ///
  /// In en, this message translates to:
  /// **'Chat font size'**
  String get chatFontSize;

  /// No description provided for @dynamicColors.
  ///
  /// In en, this message translates to:
  /// **'Dynamic colors (Material You)'**
  String get dynamicColors;

  /// No description provided for @foreignLinkWarningTitle.
  ///
  /// In en, this message translates to:
  /// **'Full remote access'**
  String get foreignLinkWarningTitle;

  /// No description provided for @foreignLinkWarningBody.
  ///
  /// In en, this message translates to:
  /// **'This link grants full remote control of someone else’s device. Only add links you own or have explicit permission to use. Continue?'**
  String get foreignLinkWarningBody;

  /// No description provided for @foreignLinkConfirm.
  ///
  /// In en, this message translates to:
  /// **'I own this device'**
  String get foreignLinkConfirm;

  /// No description provided for @biometricLock.
  ///
  /// In en, this message translates to:
  /// **'Biometric lock'**
  String get biometricLock;

  /// No description provided for @biometricUnlockTitle.
  ///
  /// In en, this message translates to:
  /// **'Unlock ZCode Remote'**
  String get biometricUnlockTitle;

  /// No description provided for @biometricUnlockSubtitle.
  ///
  /// In en, this message translates to:
  /// **'Authenticate to access your remote sessions'**
  String get biometricUnlockSubtitle;

  /// No description provided for @biometricUnlockButton.
  ///
  /// In en, this message translates to:
  /// **'Unlock'**
  String get biometricUnlockButton;

  /// No description provided for @voiceInput.
  ///
  /// In en, this message translates to:
  /// **'Voice input'**
  String get voiceInput;

  /// No description provided for @voiceListening.
  ///
  /// In en, this message translates to:
  /// **'Listening…'**
  String get voiceListening;

  /// No description provided for @chatSearchHistory.
  ///
  /// In en, this message translates to:
  /// **'Search in chat'**
  String get chatSearchHistory;

  /// No description provided for @chatShareMessage.
  ///
  /// In en, this message translates to:
  /// **'Share message'**
  String get chatShareMessage;

  /// No description provided for @crashReportingOptIn.
  ///
  /// In en, this message translates to:
  /// **'Crash reporting (opt-in)'**
  String get crashReportingOptIn;

  /// No description provided for @anonymousAnalyticsOptIn.
  ///
  /// In en, this message translates to:
  /// **'Anonymous usage stats (opt-in)'**
  String get anonymousAnalyticsOptIn;

  /// No description provided for @feedbackTitle.
  ///
  /// In en, this message translates to:
  /// **'Report an issue'**
  String get feedbackTitle;

  /// No description provided for @feedbackDescription.
  ///
  /// In en, this message translates to:
  /// **'Describe what happened'**
  String get feedbackDescription;

  /// No description provided for @feedbackIncludeLogs.
  ///
  /// In en, this message translates to:
  /// **'Include diagnostics'**
  String get feedbackIncludeLogs;

  /// No description provided for @feedbackSubmit.
  ///
  /// In en, this message translates to:
  /// **'Send via email'**
  String get feedbackSubmit;

  /// No description provided for @feedbackNoMail.
  ///
  /// In en, this message translates to:
  /// **'No mail app available'**
  String get feedbackNoMail;

  /// No description provided for @inAppUpdateAvailable.
  ///
  /// In en, this message translates to:
  /// **'An update is ready to install'**
  String get inAppUpdateAvailable;

  /// No description provided for @inAppUpdateInstall.
  ///
  /// In en, this message translates to:
  /// **'Install update'**
  String get inAppUpdateInstall;

  /// No description provided for @shortcutOpenSession.
  ///
  /// In en, this message translates to:
  /// **'Open {name}'**
  String shortcutOpenSession(Object name);

  /// No description provided for @terminalStart.
  ///
  /// In en, this message translates to:
  /// **'Start terminal'**
  String get terminalStart;

  /// No description provided for @terminalInputHint.
  ///
  /// In en, this message translates to:
  /// **'Command…'**
  String get terminalInputHint;

  /// No description provided for @terminalExited.
  ///
  /// In en, this message translates to:
  /// **'Terminal exited'**
  String get terminalExited;

  /// No description provided for @terminalSend.
  ///
  /// In en, this message translates to:
  /// **'Send'**
  String get terminalSend;

  /// No description provided for @browserOpenExternal.
  ///
  /// In en, this message translates to:
  /// **'Open in external browser'**
  String get browserOpenExternal;

  /// No description provided for @gitGraphTitle.
  ///
  /// In en, this message translates to:
  /// **'Git Graph'**
  String get gitGraphTitle;

  /// No description provided for @gitGraphRefresh.
  ///
  /// In en, this message translates to:
  /// **'Refresh'**
  String get gitGraphRefresh;

  /// No description provided for @gitGraphLoadMore.
  ///
  /// In en, this message translates to:
  /// **'Load more'**
  String get gitGraphLoadMore;

  /// No description provided for @gitGraphEmpty.
  ///
  /// In en, this message translates to:
  /// **'No commits'**
  String get gitGraphEmpty;

  /// No description provided for @gitGraphCommit.
  ///
  /// In en, this message translates to:
  /// **'Commit'**
  String get gitGraphCommit;

  /// No description provided for @gitGraphFiles.
  ///
  /// In en, this message translates to:
  /// **'Changed files'**
  String get gitGraphFiles;

  /// No description provided for @reactionLike.
  ///
  /// In en, this message translates to:
  /// **'Like'**
  String get reactionLike;

  /// No description provided for @reactionDislike.
  ///
  /// In en, this message translates to:
  /// **'Dislike'**
  String get reactionDislike;

  /// No description provided for @reactionClear.
  ///
  /// In en, this message translates to:
  /// **'Clear reaction'**
  String get reactionClear;

  /// No description provided for @settingsNotifications.
  ///
  /// In en, this message translates to:
  /// **'Notifications'**
  String get settingsNotifications;

  /// No description provided for @settingsPerformance.
  ///
  /// In en, this message translates to:
  /// **'Performance'**
  String get settingsPerformance;

  /// No description provided for @layoutCompact.
  ///
  /// In en, this message translates to:
  /// **'Compact'**
  String get layoutCompact;

  /// No description provided for @layoutStacked.
  ///
  /// In en, this message translates to:
  /// **'Stacked'**
  String get layoutStacked;

  /// No description provided for @taskDescriptionHint.
  ///
  /// In en, this message translates to:
  /// **'Task description'**
  String get taskDescriptionHint;

  /// No description provided for @zcodeSignInTitle.
  ///
  /// In en, this message translates to:
  /// **'Sign in to ZCode'**
  String get zcodeSignInTitle;

  /// No description provided for @zcodeSignInBody.
  ///
  /// In en, this message translates to:
  /// **'Web Remote v4.2.3 requires signing in to your ZCode account. The browser will open for authorization; this app then gets a short-lived relay token.'**
  String get zcodeSignInBody;
}

class _AppLocalizationsDelegate
    extends LocalizationsDelegate<AppLocalizations> {
  const _AppLocalizationsDelegate();

  @override
  Future<AppLocalizations> load(Locale locale) {
    return SynchronousFuture<AppLocalizations>(lookupAppLocalizations(locale));
  }

  @override
  bool isSupported(Locale locale) =>
      <String>['en', 'ru', 'zh'].contains(locale.languageCode);

  @override
  bool shouldReload(_AppLocalizationsDelegate old) => false;
}

AppLocalizations lookupAppLocalizations(Locale locale) {
  // Lookup logic when only language code is specified.
  switch (locale.languageCode) {
    case 'en':
      return AppLocalizationsEn();
    case 'ru':
      return AppLocalizationsRu();
    case 'zh':
      return AppLocalizationsZh();
  }

  throw FlutterError(
    'AppLocalizations.delegate failed to load unsupported locale "$locale". This is likely '
    'an issue with the localizations generation tool. Please file an issue '
    'on GitHub with a reproducible sample app and the gen-l10n configuration '
    'that was used.',
  );
}
