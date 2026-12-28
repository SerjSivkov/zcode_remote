<!-- LANGUAGE_SWITCHER -->
[Русский](README.md) · [English](README.en.md) · **中文**
<!-- /LANGUAGE_SWITCHER -->

# ZCode Remote

一个原生移动客户端（Flutter），用于监控和管理从设备广播到浏览器的
[zcode](https://zcode.z.ai) 会话。

> 网页版远程控制通过类似
> `https://zcode.z.ai/remote/v4?sid=…&mid=…&name=…&app_version=4.2.1` 的链接打开
> （旧链接可能是 `/remote/v3`），但在手机上使用并不方便。本应用让浏览更舒适，
> 并在 zcode 真实 v4.2.1 协议之上增加了**原生 Live 模式**。

> ⚠️ **非官方项目。** 与 z.ai 无关联。协议是从公开的网页客户端逆向重建的，
> 可能随时变化。

## 功能

- **会话管理** — 保存并解析 zcode 链接（`sid`、设备、版本、令牌签发时间），
  当粘贴相同 `sid` 的新链接时刷新令牌，并在本地保存历史记录。支持扫码与剪贴板。
- **Live 模式（原生）** — 直接连接 zcode 中继，界面风格对齐网页远程控制：
  任务状态（运行中 / 已完成 / 错误）、按 **工作区** 或 **时间线** 组织、
  按创建/更新时间排序、一键折叠、任务搜索、归档筛选、任务状态通知、刷新。
  「+」打开新 Task chat（含 mode / model / thoughtLevel）。点按任务打开原生聊天。
  无需 WebView。
- **原生聊天** — 通过 RPC 桥流式展示代理消息（文本 / 思考 / 工具）、Markdown、
  高亮差异与变更文件汇总；手机端 follow-up、编辑上一条请求（`editUserQuery`）、
  停止生成、历史分页；通过置顶横幅响应权限/输入请求（`pendingInteractions`）；
  活动卡片（目标、workflow、后台任务）；令牌/缓存/费用指标；V4 分块附件上传；
  对话分享链接；顶栏（工作区、git 分支、任务菜单）；侧边栏 git 变更；回复下方
  操作栏（复制 / 赞 / 踩 / 分叉）。历史记录按网页端投影（隐藏 model-only 系统提醒）。
- **WebView 模式** — 内置浏览器，具备移动端便利功能：缩放、全屏、旋转、
  下拉刷新、在外部浏览器中打开。
- **zai 主题** — 浅色 / 深色 / 跟随系统（与网站一致），在会话页切换；
  通过 `ZaiColors` 使用 `theme-zai-*` 色板。
- **本地化** — 英语、俄语、中文（及跟随系统）；在会话页切换语言
  （`lib/l10n/`，`flutter gen-l10n`）。
- **关于** — 版本、MIT 许可、条款、GitHub、捐赠，以及通过 GitHub Releases
  检查更新。

## 工作原理

应用通过 WebSocket 与 zcode 中继服务器通信：

1. `wss://zcode.z.ai/ws?mid=<deviceMid>` —— 连接。
2. `auth_init` → 服务器返回带 `nonce` 的 `auth_challenge`。
3. 客户端返回带
   `proof = base64url(HMAC_SHA256(key=hash, "<nonce>|terminal|<sid>"))`
   的 `auth_response`。
4. `auth_ack` 之后，通过 `data` 通道请求任务列表
   （`workspace-list-request`）。
5. 若要流式传输某个任务，会打开 RPC 桥接
   （`workspace-bridge-open`，携带 `terminalClientSessionId`、`requestId`、
   `bridgeGeneration`、`recoveryId`），其上通过可靠的 v4 `rpc-frame` 传输
   VS Code IPC 协议。
6. `rpc-frame` 将 IPC 消息拆分为不超过 1 MiB 的物理帧（单条消息最多 16 MiB，
   最多 64 个分片），校验 CRC-32，分配全局 `seq` 与逻辑 `messageSeq`，并用
   `rpc-frame-ack` 确认每条完整消息。已发送帧保存在重放缓冲区中，断线重连后
   重发；缓冲超过 1 MiB 时启用背压，序列号/校验和错误或 45 秒宽限期超时会使
   桥接降级并给出明确原因。
7. 连接生命周期与网页 v4.2.1 一致：每 10 秒发送 `pair_status_query` 心跳
   （3 秒 ACK 超时）、指数退避重连（0.5 → 10 秒，20% 抖动）、
   `waiting_terminal`、`desktopOfflineGraceMs`（15 秒）与
   `waitingTimeoutMs`（30 秒）。
8. 交互命令（`resolveInteraction`、`stop`、`editUserQuery`、
   `pauseGoal` / `resumeGoal`、`cancelBackgroundWork`、`setFollowupMode`、
   `sendConversationCommandV4`）通过 `zcode-agent` 的 V4 命令封装发送
   （`commandId` / `clientId` / `issuedAt`）。附件使用
   `attachmentBeginV4` / `ChunkV4` / `CommitV4` / `AbortV4`（384 KiB 分块、
   SHA-256）。`bootstrap-response` 中 `desktopAppVersion` 不匹配时提示更新
   并可回退到 WebView。

所有关键步骤均已在真实会话上验证。`sid`/`hash`/`mid` 参数是访问凭证 ——
请将链接视为机密。

## 技术栈

- Flutter 3.44+ / Dart 3.12+
- `flutter_bloc` —— 状态管理（Cubit）
- `webview_flutter` —— 内置浏览器
- `web_socket_channel` + `crypto` —— 原生中继客户端与 HMAC 认证
- `shared_preferences` —— 本地会话存储、主题与语言偏好
- `flutter_localizations` + `intl` —— 国际化（en / ru / zh）
- `mobile_scanner` —— 扫描广播二维码
- `package_info_plus` / `url_launcher` / `share_plus` —— 版本、链接、分享

## 快速开始

```bash
flutter pub get
flutter run
```

环境要求：已安装 Flutter SDK（稳定版 3.44+）、Android / iOS 设备或模拟器。

### 添加会话

1. 在桌面版 zcode 应用中启用广播并复制链接。
2. 在应用中点击"添加"并粘贴链接（也会自动从剪贴板读取）。
3. 点击卡片进入 Live 模式；卡片菜单中可打开网页界面。

链接令牌有效期很短。当会话无法打开时，复制相同 `sid` 的新链接 ——
应用会刷新令牌并保留历史记录。

## 项目结构

```
lib/
├── main.dart                 # ThemeController、LocaleController、依赖注入
├── theme/                    # ZaiColors（ThemeExtension）、ThemeController
├── l10n/                     # ARB（en/ru/zh）、AppLocalizations、LocaleController
├── models/                   # ZcodeSession（链接解析）
├── data/                     # SessionRepository（shared_preferences）
├── cubit/                    # SessionsCubit —— 会话列表
├── relay/                    # 原生协议
│   ├── relay_client.dart       #   WS + HMAC 认证 + v4 生命周期
│   ├── relay_backoff.dart      #   退避重连 + 心跳 ACK
│   ├── relay_requests.dart     #   requestId 关联（bootstrap / bridge）
│   ├── conversation_commands.dart # V4 命令封装 + resolveInteraction
│   ├── conversation_share.dart #   对话分享链接发布
│   ├── attachment_upload.dart  #   V4 分块附件上传
│   ├── task_notifications.dart #   任务状态通知
│   ├── rpc_bridge.dart         #   VS Code IPC 隧道
│   ├── rpc_frame_transport.dart#   v4 帧、CRC-32、分片、重组器
│   ├── rpc_frame_session.dart  #   出站重放、ACK、背压、宽限期
│   ├── ipc_codec.dart          #   二进制编解码（varint + 标签）
│   ├── rpc_dictionary.dart     #   通道/事件字典
│   ├── live_monitor_cubit.dart
│   ├── chat_cubit.dart         #   聊天流 / MessageStore
│   ├── message_projection.dart #   与网页一致的历史过滤
│   ├── git_service.dart        #   分支、变更、差异
│   ├── task_service.dart       #   重命名/归档/反馈 RPC
│   ├── session_service.dart    #   会话分叉
│   └── models/                 #   RemoteTask、WorkspaceGroup、ChatMessage、TaskUsage…
├── screens/                  # 会话、Live、聊天、新聊天、WebView、扫码
├── widgets/                  # 编辑器、侧边栏、操作栏、任务菜单…
└── utils/                    # markdown、task_organize、update_checker…
```

## 测试

```bash
flutter analyze
flutter test
```

## 参与贡献

欢迎贡献！参见 [CONTRIBUTING.md](CONTRIBUTING.md)。想法和计划见
[TODO.md](TODO.md)。

## 许可证

[MIT](LICENSE) © [SerjSivkov](https://github.com/SerjSivkov)

## 免责声明

本项目用于方便地查看**你自己的** zcode 会话。该链接授予对设备的完全远程控制权 ——
请勿与他人分享，也不要添加不属于你的链接。作者对本应用的使用方式不承担责任。
