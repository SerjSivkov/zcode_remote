<!-- LANGUAGE_SWITCHER -->
[Русский](README.md) · [English](README.en.md) · **中文**
<!-- /LANGUAGE_SWITCHER -->

# zcode remote

一个原生移动客户端（Flutter），用于监控和管理从设备广播到浏览器的
[zcode](https://zcode.z.ai) 会话。

> 网页版远程控制通过类似
> `https://zcode.z.ai/remote/v3?sid=…&hash=…&mid=…` 的链接打开，
> 但在手机上使用并不方便。本应用让浏览更舒适，并在 zcode 真实协议之上
> 增加了**原生 Live 模式**。

> ⚠️ **非官方项目。** 与 z.ai 无关联。协议是从公开的网页客户端逆向重建的，
> 可能随时变化。

## 功能

- **会话管理** — 保存并解析 zcode 链接（`sid`、设备、版本、令牌签发时间），
  当粘贴相同 `sid` 的新链接时刷新令牌，并在本地保存历史记录。
- **Live 模式（原生）** — 通过重建的协议直接连接 zcode 中继服务器，
  显示带状态（运行中 / 已完成 / 错误）的实时任务列表、当前活动任务和工作区。
  无需 WebView。
- **WebView 模式** — 内置浏览器，具备移动端便利功能：缩放、全屏、旋转、
  下拉刷新、在外部浏览器中打开。
- **RPC 桥接** — 在中继之上实现了隧道化的 VS Code IPC 协议，用于流式传输
  代理消息、思考过程、差异和权限请求（传输层和通道字典已就绪；UI 开发中 ——
  参见 [TODO.md](TODO.md)）。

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
   （`workspace-bridge-open`），其上承载 VS Code IPC 协议。

所有关键步骤均已在真实会话上验证。`sid`/`hash`/`mid` 参数是访问凭证 ——
请将链接视为机密。

## 技术栈

- Flutter 3.44+ / Dart 3.12+
- `flutter_bloc` —— 状态管理（Cubit）
- `webview_flutter` —— 内置浏览器
- `web_socket_channel` + `crypto` —— 原生中继客户端与 HMAC 认证
- `shared_preferences` —— 本地会话存储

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
├── main.dart                 # 主题、依赖注入、入口
├── models/                   # ZcodeSession（链接解析）
├── data/                     # SessionRepository（shared_preferences）
├── cubit/                    # SessionsCubit —— 会话列表
├── relay/                    # 原生协议
│   ├── relay_client.dart     #   WS + HMAC 认证
│   ├── rpc_bridge.dart       #   VS Code IPC 隧道
│   ├── ipc_codec.dart        #   二进制编解码（varint + 标签）
│   ├── rpc_dictionary.dart   #   通道/事件字典
│   ├── live_monitor_cubit.dart
│   └── models/               #   RemoteTask、WorkspaceListSnapshot
├── screens/                  # 会话列表、Live、WebView
├── widgets/                  # 会话卡片、添加面板
└── utils/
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
