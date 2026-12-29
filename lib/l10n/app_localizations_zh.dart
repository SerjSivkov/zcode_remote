// ignore: unused_import
import 'package:intl/intl.dart' as intl;
import 'app_localizations.dart';

// ignore_for_file: type=lint

/// The translations for Chinese (`zh`).
class AppLocalizationsZh extends AppLocalizations {
  AppLocalizationsZh([String locale = 'zh']) : super(locale);

  @override
  String get appTitle => 'ZCode Remote';

  @override
  String get savedRemoteSessions => '已保存的远程会话';

  @override
  String get aboutTooltip => '关于';

  @override
  String get chooseThemeTooltip => '选择主题';

  @override
  String get chooseLanguageTooltip => '选择语言';

  @override
  String get addSession => '添加会话';

  @override
  String get sessionsInfoBanner =>
      '从桌面粘贴 zcode 远程链接以监控工作区和任务。若二维码或令牌过期，请复制新链接并重新添加。';

  @override
  String get sessionsOnThisDevice => '此设备上的会话';

  @override
  String sessionsCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个会话',
    );
    return '$_temp0';
  }

  @override
  String get noSavedSessions => '暂无已保存的会话';

  @override
  String get emptyStateHint => '从桌面版 zcode 复制广播链接并粘贴到此处。';

  @override
  String get sessionAdded => '会话已添加';

  @override
  String get sessionTokenRefreshed => '会话令牌已刷新';

  @override
  String get couldNotParseLink => '无法解析链接';

  @override
  String get sessionName => '会话名称';

  @override
  String get reset => '重置';

  @override
  String get cancel => '取消';

  @override
  String get save => '保存';

  @override
  String get linkCopied => '链接已复制';

  @override
  String shareSubject(String name) {
    return 'zcode: $name';
  }

  @override
  String get deleteSessionTitle => '删除会话？';

  @override
  String deleteSessionBody(String name) {
    return '会话「$name」将从列表中移除。不会影响设备上的会话。';
  }

  @override
  String get delete => '删除';

  @override
  String get aboutTitle => '关于';

  @override
  String versionLabel(String version) {
    return '版本 $version';
  }

  @override
  String get aboutDescription =>
      '方便查看从设备广播的 zcode 会话。可在内置浏览器中打开（缩放、全屏、刷新），或使用原生 Live 监视器。';

  @override
  String get checkForUpdates => '检查更新';

  @override
  String get licenseTitle => '许可证';

  @override
  String get licenseMitBody =>
      'MIT License\nCopyright (c) 2026 SerjSivkov\n\nPermission is hereby granted, free of charge, to any person obtaining a copy of this software and associated documentation files (the \"Software\"), to deal in the Software without restriction, including without limitation the rights to use, copy, modify, merge, publish, distribute, sublicense, and/or sell copies of the Software, and to permit persons to whom the Software is furnished to do so, subject to the following conditions:\n\nThe above copyright notice and this permission notice shall be included in all copies or substantial portions of the Software.\n\nTHE SOFTWARE IS PROVIDED \"AS IS\", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY, FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM, OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE SOFTWARE.';

  @override
  String get termsOfUseTitle => '使用条款';

  @override
  String get termsOfUseBody =>
      '本项目用于方便地查看你自己的 zcode 会话。该链接授予完整远程控制权限 — 请勿与他人分享，也不要添加他人的链接。作者对本应用的使用方式不承担责任。';

  @override
  String get openSourceLicenses => '开源许可证';

  @override
  String get githubProject => 'GitHub 项目';

  @override
  String get donate => '捐赠';

  @override
  String get close => '关闭';

  @override
  String get checkingForUpdates => '正在检查更新…';

  @override
  String get couldNotCheckForUpdates => '无法检查更新';

  @override
  String get latestVersion => '已是最新版本';

  @override
  String get themeSystemDefault => '跟随系统';

  @override
  String get themeDark => '深色主题';

  @override
  String get themeLight => '浅色主题';

  @override
  String get languageSystemDefault => '跟随系统';

  @override
  String get languageEnglish => 'English';

  @override
  String get languageRussian => 'Русский';

  @override
  String get languageChinese => '中文';

  @override
  String get backTooltip => '返回';

  @override
  String get remoteControlTitle => 'ZCode remote control';

  @override
  String get relayWaiting => '等待中…';

  @override
  String get relayConnecting => '正在连接…';

  @override
  String get relayAuthenticating => '正在认证…';

  @override
  String get relayDesktopOffline => '桌面端离线';

  @override
  String get relayConnected => '已连接到此桌面窗口';

  @override
  String get relayConnectionLost => '连接已断开';

  @override
  String get noConnectionToRelay => '无法连接到中继服务器。';

  @override
  String get reconnect => '重新连接';

  @override
  String get desktopOfflineDataHint => '设备已在中继上，但桌面端离线。当设备上的 zcode 上线后将显示数据。';

  @override
  String get noWorkspacesOrTasks => '此设备上没有工作区或任务。';

  @override
  String get liveInfoBanner => '此连接可查看当前在此设备上打开的项目、任务和会话。若二维码过期，请返回桌面重新连接。';

  @override
  String get workspacesAndTasksTitle => '此设备上的工作区与任务';

  @override
  String workspaceTaskSummary(int workspaceCount, int taskCount) {
    return '$workspaceCount 个工作区 · $taskCount 个任务';
  }

  @override
  String get collapseAllWorkspacesTooltip => '折叠全部工作区';

  @override
  String get refreshWorkspacesTasksTooltip => '刷新工作区与任务';

  @override
  String get organizeTasks => '组织任务';

  @override
  String get byWorkspace => '按工作区';

  @override
  String get timeline => '时间线';

  @override
  String get sortBy => '排序方式';

  @override
  String get sortCreatedTime => '创建时间';

  @override
  String get sortUpdatedTime => '更新时间';

  @override
  String get workspaceKindLocal => '本地';

  @override
  String tasksCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个任务',
    );
    return '$_temp0';
  }

  @override
  String get noTasksInWorkspace => '此工作区没有任务。';

  @override
  String get newChatComingSoon => '新建聊天即将推出。';

  @override
  String get taskChatTitle => '任务聊天';

  @override
  String get newChatGreeting => '夜深了，慢慢来';

  @override
  String get chatPlaceholderNewTask =>
      '向 ZCode 提问任意内容，@ 引用文件/文件夹，/ 命令或子代理，\$ 技能，# 相关对话';

  @override
  String get chatPlaceholderFollowUp => '提出后续修改或补充';

  @override
  String get addContextTooltip => '添加上下文';

  @override
  String get insertAtMention => '插入 @ 提及';

  @override
  String get insertHashSession => '插入 # 会话';

  @override
  String get insertSlashCommand => '插入 / 命令';

  @override
  String get switchModeTooltip => '切换模式';

  @override
  String get modeAskBeforeChanges => '更改前询问';

  @override
  String get modeAskBeforeChangesDesc => '修改文件前先确认。';

  @override
  String get modeEditAutomatically => '自动编辑';

  @override
  String get modeEditAutomaticallyDesc => '自动修改文件。';

  @override
  String get modePlan => '计划模式';

  @override
  String get modePlanDesc => '先规划再编辑。';

  @override
  String get modeFullAccess => '完全访问';

  @override
  String get modeFullAccessDesc => '减少确认步骤。';

  @override
  String get chooseModelTooltip => '选择模型';

  @override
  String get noModelsAvailable => '桌面端暂无可用模型。';

  @override
  String get thoughtLevelTooltip => '思考强度';

  @override
  String get thoughtLevelLow => 'Low';

  @override
  String get thoughtLevelMedium => 'Medium';

  @override
  String get thoughtLevelHigh => 'High';

  @override
  String get thoughtLevelExtraHigh => 'Extra high';

  @override
  String get chooseWorkspaceTooltip => '选择工作区';

  @override
  String get searchWorkspacesHint => '搜索工作区';

  @override
  String get switchGitBranchTooltip => '切换 Git 分支';

  @override
  String get searchBranchesHint => '搜索分支';

  @override
  String get branchesSectionTitle => 'Branches';

  @override
  String get noBranchesAvailable => '暂无可用分支。';

  @override
  String get createAndSwitchBranch => '创建并切换到新分支…';

  @override
  String get newBranchNameHint => '分支名称';

  @override
  String get createAction => '创建';

  @override
  String get gitGraph => 'Git Graph';

  @override
  String get gitGraphComingSoon => '移动端暂不支持 Git Graph。';

  @override
  String get sendMessage => '发送';

  @override
  String get untitledTask => '（无标题）';

  @override
  String get taskStatusDone => '完成';

  @override
  String get taskStatusError => '错误';

  @override
  String get taskStatusRunning => '运行中';

  @override
  String get taskStatusIdle => '空闲';

  @override
  String get timelineToday => '今天';

  @override
  String get timelineYesterday => '昨天';

  @override
  String get timelineLastWeek => '上周';

  @override
  String get timelineEarlierThisMonth => '本月早些时候';

  @override
  String get timelineOlder => '更早';

  @override
  String get updatedUnknown => '已更新 —';

  @override
  String get updatedJustNow => '刚刚更新';

  @override
  String updatedAge(String age) {
    return '已更新 $age';
  }

  @override
  String get ageUnknown => '—';

  @override
  String get ageJustNow => '刚刚';

  @override
  String ageMinutes(int count) {
    return '$count分';
  }

  @override
  String ageHours(int count) {
    return '$count时';
  }

  @override
  String ageDays(int count) {
    return '$count天';
  }

  @override
  String ageMonths(int count) {
    return '$count月';
  }

  @override
  String ageYears(int count) {
    return '$count年';
  }

  @override
  String openedLabel(String age) {
    return '打开于 $age';
  }

  @override
  String tokenLabel(String age) {
    return '令牌 $age';
  }

  @override
  String get tokenMayBeExpired => '令牌可能已过期';

  @override
  String get sessionActionsTooltip => '会话操作';

  @override
  String get openWebInterface => '打开网页界面';

  @override
  String get rename => '重命名';

  @override
  String get copyLink => '复制链接';

  @override
  String get share => '分享';

  @override
  String sessionSidLabel(String shortSid) {
    return 'sid $shortSid';
  }

  @override
  String get addSessionTitle => '添加会话';

  @override
  String get addSessionDescription =>
      '粘贴形如 zcode.z.ai/remote/… 的链接。若已存在相同 sid 的会话，将刷新其令牌。';

  @override
  String get pasteFromClipboardTooltip => '从剪贴板粘贴';

  @override
  String get clearTooltip => '清除';

  @override
  String get scanQrCode => '扫描二维码';

  @override
  String get saveSession => '保存会话';

  @override
  String get invalidZcodeLink => '这不像是 zcode 链接（缺少 sid）。';

  @override
  String get scanQrTitle => '扫描二维码';

  @override
  String get flashlightTooltip => '闪光灯';

  @override
  String get switchCameraTooltip => '切换摄像头';

  @override
  String get scanQrHint => '将相机对准设备屏幕上的 zcode 广播二维码。';

  @override
  String get cameraPermissionDenied => '无相机权限。请在设置中允许访问以扫描二维码。';

  @override
  String get cameraUnsupported => '此设备不支持相机。';

  @override
  String cameraStartFailed(String errorCode) {
    return '无法启动相机：$errorCode。';
  }

  @override
  String get refreshTooltip => '刷新';

  @override
  String get backInSession => '会话内后退';

  @override
  String get forward => '前进';

  @override
  String get openInBrowser => '在浏览器中打开';

  @override
  String get zoomOutTooltip => '缩小';

  @override
  String get zoomInTooltip => '放大';

  @override
  String get rotateScreenTooltip => '旋转屏幕';

  @override
  String get fullscreenTooltip => '全屏';

  @override
  String get failedToLoadSession => '无法加载会话';

  @override
  String get tokenLikelyExpired => '令牌可能已过期。请从桌面复制新链接并重新添加会话。';

  @override
  String get retry => '重试';

  @override
  String get openInBrowserShort => '浏览器';

  @override
  String updateAvailableTitle(String version) {
    return '有可用版本 $version';
  }

  @override
  String get whatsNew => '更新内容：';

  @override
  String get later => '稍后';

  @override
  String get openRelease => '打开发布页';

  @override
  String get connectingToSession => '正在连接会话…';

  @override
  String get chatLoadError => '加载聊天失败。';

  @override
  String get noMessagesYet => '暂无消息。';

  @override
  String get jumpToLastMessageTooltip => '跳到最新消息';

  @override
  String get roleYou => '你';

  @override
  String get roleAgent => '代理';

  @override
  String get roleSystem => '系统';

  @override
  String get reasoningTitle => '思考';

  @override
  String get outputTruncated => '…（已截断）';

  @override
  String get agentWorking => '代理工作中…';

  @override
  String changedFilesCount(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个文件已更改',
    );
    return '$_temp0';
  }

  @override
  String get timeAgoNever => '从未';

  @override
  String get timeAgoJustNow => '刚刚';

  @override
  String timeAgoMinutes(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 分钟前',
    );
    return '$_temp0';
  }

  @override
  String timeAgoHours(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 小时前',
    );
    return '$_temp0';
  }

  @override
  String timeAgoDays(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 天前',
    );
    return '$_temp0';
  }

  @override
  String timeAgoWeeks(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 周前',
    );
    return '$_temp0';
  }

  @override
  String timeAgoMonths(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 个月前',
    );
    return '$_temp0';
  }

  @override
  String timeAgoYears(int count) {
    String _temp0 = intl.Intl.pluralLogic(
      count,
      locale: localeName,
      other: '$count 年前',
    );
    return '$_temp0';
  }

  @override
  String workedFor(String duration) {
    return '工作了 $duration';
  }

  @override
  String thoughtFor(String duration) {
    return '$duration';
  }

  @override
  String get thoughtLabel => '思考';

  @override
  String get expandSidePane => '展开侧栏';

  @override
  String get collapseSidePane => '收起侧栏';

  @override
  String get openTab => '打开标签页';

  @override
  String get chooseTabToOpen => '选择在侧栏中打开的标签页。';

  @override
  String get sidePaneReview => '审查';

  @override
  String get sidePaneTerminal => '终端';

  @override
  String get sidePaneBrowser => '浏览器';

  @override
  String get gitSourceUnstaged => '未暂存';

  @override
  String get gitSourceStaged => '已暂存';

  @override
  String get gitReviewEmpty => '此来源无更改';

  @override
  String get gitDiffUnavailable => '此文件暂无可用 diff';

  @override
  String get browserDesktopOnly => '浏览器面板仅在桌面端可用';

  @override
  String get terminalNativeComingSoon =>
      '原生应用暂不支持交互式终端，请使用 web remote 获得完整终端体验。';

  @override
  String get searchTabsTooltip => '搜索标签页';

  @override
  String get addTabTooltip => '添加标签页';

  @override
  String get chatBridgeNotReady => '正在等待聊天连接…';

  @override
  String get pinTask => '置顶任务';

  @override
  String get unpinTask => '取消置顶';

  @override
  String get renameTask => '重命名任务';

  @override
  String get renameTaskHint => '任务标题';

  @override
  String get archiveTask => '归档任务';

  @override
  String get archiveTaskConfirmTitle => '归档任务？';

  @override
  String get archiveTaskConfirmBody => '此任务将在桌面上移至归档。';

  @override
  String get markAsUnread => '标为未读';

  @override
  String get copyPath => '复制路径';

  @override
  String get copyTaskPath => '复制任务路径';

  @override
  String get copyLogPath => '复制日志路径';

  @override
  String get copySessionId => '复制会话 ID';

  @override
  String get viewModelTrajectory => '查看模型轨迹';

  @override
  String get reportIssue => '报告问题';

  @override
  String copiedLabel(String label) {
    return '已复制：$label';
  }

  @override
  String get taskPinned => '任务已置顶';

  @override
  String get taskUnpinned => '已取消置顶';

  @override
  String get taskPinFailed => '无法置顶任务';

  @override
  String get taskRenamed => '任务已重命名';

  @override
  String get taskRenameFailed => '无法重命名任务';

  @override
  String get taskArchived => '任务已归档';

  @override
  String get taskArchiveFailed => '无法归档任务';

  @override
  String get taskMarkedUnread => '已标为未读';

  @override
  String get taskMarkUnreadFailed => '无法标为未读';

  @override
  String get feedbackOpened => '已在桌面创建反馈工单';

  @override
  String get feedbackCopiedToClipboard => '反馈模板已复制到剪贴板';

  @override
  String feedbackTaskTitle(String title) {
    return '任务反馈：$title';
  }

  @override
  String get feedbackTaskHeading => '## 任务反馈';

  @override
  String get feedbackTaskInfo => '任务信息：';

  @override
  String feedbackTaskTitleLine(String title) {
    return '标题：$title';
  }

  @override
  String feedbackTaskIdLine(String id) {
    return '任务 ID：$id';
  }

  @override
  String feedbackTaskWorkspaceLine(String path) {
    return '工作区：$path';
  }

  @override
  String feedbackTaskSessionPathLine(String path) {
    return '会话文件：$path';
  }

  @override
  String feedbackTaskLogPathLine(String path) {
    return '日志文件：$path';
  }

  @override
  String get feedbackProblemSection => '出了什么问题？';

  @override
  String get feedbackSupplementHint => '（请在此描述）';

  @override
  String get feedbackExpectedResultSection => '您期望的结果是什么？';

  @override
  String get modelTrajectoryDesktopOnly => '模型轨迹仅在桌面端可用';

  @override
  String get copyMessageTooltip => '复制';

  @override
  String get likeMessageTooltip => '赞';

  @override
  String get likedMessageTooltip => '已赞';

  @override
  String get dislikeMessageTooltip => '踩';

  @override
  String get dislikedMessageTooltip => '已踩';

  @override
  String get forkMessageTooltip => '分叉';

  @override
  String get forkMessageForking => '分叉中…';

  @override
  String get forkMessageFailed => '分叉失败';

  @override
  String get loadEarlierMessages => '加载更早的消息';

  @override
  String get scrollToBottom => '滚动到底部';

  @override
  String get expandChangedFiles => '展开已更改文件';

  @override
  String get expandToolDetails => '展开工具详情';

  @override
  String get toolExplore => '探索';

  @override
  String get toolEdited => '已编辑';

  @override
  String get durationFewSeconds => '几秒钟';

  @override
  String get chatPermissionRequired => '代理等待您的决定';

  @override
  String get chatInputRequired => '代理等待您的输入';

  @override
  String get chatPermissionResponseFailed => '无法发送响应，请重试。';

  @override
  String get chatPermissionFreeTextHint => '备注（可选）…';

  @override
  String get chatPermissionSubmit => '提交';

  @override
  String get chatPermissionSnooze => '稍后';

  @override
  String get chatStop => '停止';

  @override
  String get chatStopFailed => '无法停止代理';

  @override
  String get chatEditLastRequest => '编辑上一条请求';

  @override
  String get chatFollowupMode => '后续消息模式';

  @override
  String get chatFollowupQueue => '运行时排队';

  @override
  String get chatFollowupGuide => '等待代理';

  @override
  String get chatEditRequestFailed => '无法编辑上一条请求';

  @override
  String get chatGoalPause => '暂停目标';

  @override
  String get chatGoalResume => '恢复目标';

  @override
  String get chatWorkflowRun => '工作流运行';

  @override
  String get chatStatusCardFailed => '无法更新活动状态';

  @override
  String get chatUsageTooltip => '任务用量';

  @override
  String get chatAddAttachment => '添加附件';

  @override
  String get chatAttachmentTooLarge => '文件超过 20 MiB';

  @override
  String get chatAttachmentUploadFailed => '附件上传失败';

  @override
  String get chatShareTitle => '分享对话';

  @override
  String get chatShareTitleLabel => '标题';

  @override
  String get chatShareAccessLabel => '访问权限';

  @override
  String get chatShareAccessLink => '持链接者可访问';

  @override
  String get chatShareAccessPrivate => '私密';

  @override
  String get chatSharePublish => '创建分享链接';

  @override
  String get chatShareTooltip => '分享对话';

  @override
  String get liveSearchTasks => '搜索任务';

  @override
  String get liveSearchHint => '标题或工作区…';

  @override
  String get liveShowArchived => '显示已归档';

  @override
  String get liveNoMatchingTasks => '未找到匹配任务';

  @override
  String get protocolMismatchTitle => '建议更新应用';

  @override
  String protocolMismatchBody(Object version) {
    return '桌面端 ZCode 版本为 $version。请更新 ZCode Remote 以获得完整兼容性，或在网页界面中继续。';
  }

  @override
  String get protocolMismatchOpenWeb => '打开网页界面';

  @override
  String get protocolMismatchContinue => '继续';

  @override
  String get sessionShareWarningTitle => '分享完整访问权限？';

  @override
  String get sessionShareWarningBody => '此链接授予对设备的完整远程控制权。拿到链接的人可以控制电脑。是否继续？';

  @override
  String get sessionShareFullLink => '分享完整链接';

  @override
  String get sessionCopySafeIdentity => '复制名称 / sid';

  @override
  String get sessionShareConfirm => '分享';

  @override
  String get viewerPinchZoomTooltip => '手势缩放';

  @override
  String get greetingMorning => '早上好';

  @override
  String get greetingNoon => '中午好';

  @override
  String get greetingAfternoon => '下午好';

  @override
  String get greetingEvening => '晚上好';

  @override
  String get greetingLateNight => '夜深了，慢慢来';

  @override
  String chatWorkingFor(Object duration) {
    return '已运行 $duration';
  }

  @override
  String get relayNoNetwork => '无法连接到中继服务器（无网络）';

  @override
  String get workspaceSwitching => '正在切换工作区…';

  @override
  String get chatQueueTitle => '消息队列';

  @override
  String get chatQueueDelivery => '发送方式';

  @override
  String get chatQueueSendNow => '立即发送';

  @override
  String get chatQueueEnqueue => '加入队列';

  @override
  String get chatQueueClearAndSend => '清空队列并发送';

  @override
  String get chatQueueKeepAndSend => '保留队列并发送';

  @override
  String get chatQueueRunNow => '立即执行';

  @override
  String get chatQueueDelete => '移除';

  @override
  String get chatQueueEdit => '编辑';

  @override
  String get chatQueueEmpty => '队列为空';

  @override
  String chatTodoSteps(Object done, Object total) {
    return '步骤 ($done/$total)';
  }

  @override
  String get exportDiagnosticLog => '导出诊断日志';

  @override
  String get diagnosticLogEmpty => '暂无诊断事件';

  @override
  String get sessionExpiredTitle => '会话已过期';

  @override
  String get sessionExpiredBody =>
      '此远程控制链接已失效。请在电脑上重新开启远程控制并复制新链接，然后在此粘贴——会话历史会被保留。';

  @override
  String get sessionConflictTitle => '已被其他设备接管';

  @override
  String get sessionConflictBody => '另一台设备已连接到同一台电脑。如果是您本人，请从电脑复制新链接以重新取得控制权。';

  @override
  String get refreshTokenAction => '更新令牌';

  @override
  String get liveStatusFilter => '状态筛选';

  @override
  String get liveStatusAll => '全部状态';

  @override
  String get bookmarkMessage => '收藏';

  @override
  String get bookmarkedMessage => '已收藏';

  @override
  String get sessionSearchHint => '搜索会话…';

  @override
  String get sessionShowArchived => '显示已归档';

  @override
  String get sessionArchive => '归档';

  @override
  String get sessionUnarchive => '取消归档';

  @override
  String get sessionExport => '导出会话';

  @override
  String get sessionImport => '导入会话';

  @override
  String get sessionSameDeviceHint => '此设备已有链接，仍要添加吗？';

  @override
  String sessionTokenExpiresIn(Object duration) {
    return '令牌将在 $duration 后过期';
  }

  @override
  String get sessionTokenExpired => '令牌已过期';

  @override
  String get sessionOnboardingTitle => '如何连接';

  @override
  String get sessionOnboardingBody =>
      '在电脑上开启远程控制，复制链接或扫描二维码并粘贴到此处。链接过期后复制相同 sid 的新链接，历史记录会保留。';

  @override
  String get viewerShareScreenshot => '分享截图';

  @override
  String get viewerScreenshotFailed => '无法截取屏幕';

  @override
  String get chatFontSize => '聊天字体大小';

  @override
  String get dynamicColors => '动态颜色 (Material You)';

  @override
  String get foreignLinkWarningTitle => '完整远程控制权限';

  @override
  String get foreignLinkWarningBody =>
      '此链接授予对设备的完整远程控制权。请仅添加自己的链接或获得明确授权的链接。是否继续？';

  @override
  String get foreignLinkConfirm => '这是我的设备';

  @override
  String get biometricLock => '生物识别锁定';

  @override
  String get biometricUnlockTitle => '解锁 ZCode Remote';

  @override
  String get biometricUnlockSubtitle => '验证身份以访问远程会话';

  @override
  String get biometricUnlockButton => '解锁';

  @override
  String get voiceInput => '语音输入';

  @override
  String get voiceListening => '正在聆听…';

  @override
  String get chatSearchHistory => '搜索聊天记录';

  @override
  String get chatShareMessage => '分享消息';

  @override
  String get crashReportingOptIn => '崩溃报告（自愿）';

  @override
  String get anonymousAnalyticsOptIn => '匿名使用统计（自愿）';

  @override
  String get feedbackTitle => '反馈问题';

  @override
  String get feedbackDescription => '描述发生的情况';

  @override
  String get feedbackIncludeLogs => '包含诊断信息';

  @override
  String get feedbackSubmit => '通过邮件发送';

  @override
  String get feedbackNoMail => '未找到邮件应用';

  @override
  String get inAppUpdateAvailable => '更新已就绪';

  @override
  String get inAppUpdateInstall => '安装更新';

  @override
  String shortcutOpenSession(Object name) {
    return '打开 $name';
  }

  @override
  String get terminalStart => '启动终端';

  @override
  String get terminalInputHint => '命令…';

  @override
  String get terminalExited => '终端已退出';

  @override
  String get terminalSend => '发送';

  @override
  String get browserOpenExternal => '在外部浏览器中打开';

  @override
  String get gitGraphTitle => 'Git 图谱';

  @override
  String get gitGraphRefresh => '刷新';

  @override
  String get gitGraphLoadMore => '加载更多';

  @override
  String get gitGraphEmpty => '暂无提交';

  @override
  String get gitGraphCommit => '提交';

  @override
  String get gitGraphFiles => '变更文件';

  @override
  String get reactionLike => '赞';

  @override
  String get reactionDislike => '踩';

  @override
  String get reactionClear => '清除反应';

  @override
  String get settingsNotifications => '通知';

  @override
  String get settingsPerformance => '性能';

  @override
  String get layoutCompact => '紧凑';

  @override
  String get layoutStacked => '堆叠';

  @override
  String get taskDescriptionHint => '任务描述';

  @override
  String get zcodeSignInTitle => '登录 ZCode';

  @override
  String get zcodeSignInBody =>
      'Web Remote v4.2.3 需要登录 ZCode 账号。将在浏览器中完成授权，随后应用获取短期 relay 令牌。';
}
