# 5min-ios-app · 如厕计时器

Apple 平台原生客户端。运营方 MA HONG。官网：[https://5min.chat](https://5min.chat/)。

默认场景为「如厕 · 5 分钟」。仅供习惯提醒。

## 项目信息

| 项 | 值 |
|----|----|
| Bundle ID | `chat.5min.app` |
| 显示名 | 如厕计时器 |
| 版本 | `1.0.25`，Build `25` |
| 最低系统 | iOS、iPadOS、macOS、tvOS、visionOS、watchOS 26 |
| 技术 | SwiftUI、UserNotifications、AVAudioEngine、Core Haptics、WidgetKit、ActivityKit |
| 工程 | `FiveMin.xcodeproj` |
| 界面语言 | `zh-CN`、`zh-TW`、`en`、`fr`、`ru`、`es`、`ar`、`de`、`bo`、`ja`、`ko`、`pt`、`id` |
| 许可 | [Apache-2.0](./LICENSE) |

版本号同时写在 `FiveMin/Info.plist` 和工程的 `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION`。iPhone、Vision Pro、Apple TV 与 Apple Watch 保持同一 Version 和 Build。上架时递增 Build；对外版本变化时再改 Version。

扩展 Bundle ID：`chat.5min.app.widget`、`chat.5min.app.watchkitapp`、`chat.5min.app.watchkitapp.widget`、`chat.5min.app.vision`、`chat.5min.app.tv`。

## 功能

| 功能 | 说明 |
|------|------|
| 三栏 | 记录 / 主页 / 我的 |
| 计时 | 预设 3 / 5 / 10 分钟，分组场景，自定义 1–90 分钟；按绝对时间戳结算 |
| 结束提醒 | 本地通知、提示音和触觉。提示音可关闭，振动仍保留 |
| 记录 | 近 14 日 SQLite：`Application Support/5min-chat/5min_chat_history.db` |
| 习惯 | 连续里程碑、小知识、本地备份、周报分享卡 |
| 数据 | 默认本机保存；可选云端同步，数据存放于中国境内 |
| 系统表面 | Live Activity、主屏幕与 StandBy 小组件、锁屏、控制中心 |
| 快捷指令 | Siri 与快捷指令可开始、暂停、继续 |
| 专注过滤 | 睡眠或勿扰时，结束提醒仅振动 |
| 其他 | 首次隐私同意、计时中保持屏幕常亮 |

平台差异：

- iPhone：含 iPhone Duo。布局按窗口尺寸和 size class 自适应，外屏使用紧凑布局，内屏、横屏和分屏使用较宽布局。完整适配建议使用较新的 Xcode 与对应 SDK 构建。
- iPad：`TARGETED_DEVICE_FAMILY = 1,2`，支持全方向和自适应侧栏。
- Mac：Mac Catalyst，并支持 Designed for iPad。提供菜单栏倒计时。Live Activity 在 Mac 上停用。
- Apple Watch：可在手腕上开始、暂停；结束时振动。复杂功能只显示剩余时间。
- Apple Vision Pro：独立窗口应用，沿用主页、记录、我的。
- Apple TV：遥控器焦点计时页，支持开始、暂停、继续、重置，以及常用时长和场景。

## 开发

| 工具 | 用途 |
|------|------|
| macOS 与 Xcode | 编译、模拟器、真机、Archive |
| Apple Developer 账号 | 真机与上架 |
| Node.js | 导出共享文案 |
| Python 3 与 Pillow | 重出图标和商店创意图 |

1. 用 Xcode 打开 `FiveMin.xcodeproj`。
2. 在 Signing & Capabilities 中选择 Team。
3. Scheme 选择 `FiveMin`、`FiveMinVision` 或 `FiveMinTV`。
4. 运行。通知、声音和触觉建议在真机上验收。

共享文案：

```bash
cd ../5min-web && npm run export-shared
```

结果写入 `FiveMin/Resources/shared/`。本端保留 13 种语言。不要把该目录当作长期编辑源。

静态检查：

```bash
python3 scripts/verify-ios-functional.py
```

图标：

```bash
../5min-android-app/.tools-venv/bin/python scripts/generate_icons.py
```

## 签名

调试时使用 Automatic manage signing，并选择 Team。

命令行打包前：

```bash
cp ExportOptions.plist.example ExportOptions.plist
```

把 `YOUR_TEAM_ID` 换成 Team ID。证书、描述文件和 API Key 放在 `signing/material/`。说明见 [`signing/README.md`](./signing/README.md)。

不要提交 `ExportOptions.plist`、`signing.properties`、`signing/material/` 和 `store/release/`。

## 打包与上架

```bash
chmod +x scripts/release.sh
./scripts/release.sh
```

产物：`store/release/5min-ios-app-1.0.25.ipa`。

也可以在 Xcode 中选择 Any iOS Device，执行 Product → Archive，再分发到 App Store Connect。图标可用 `store/artwork/ic_launcher_1024.png`。隐私政策：`https://5min.chat/privacy.html`。类别使用工具。

商店截图：

```bash
./scripts/capture_store_screenshots.sh
```

默认模拟器为 `iPhone 17` 和 `iPad Pro 13-inch (M5)`，可用环境变量 `IPHONE_NAME`、`IPAD_NAME` 覆盖。截图写入 `store/artwork/screenshots/`。

产品页标题和搜索结果创意图：

```bash
python3 scripts/generate_creative_assets.py
```

产物在 `store/artwork/creative/`：

| 用途 | 文件 | 尺寸 |
|------|------|------|
| 标题 | `header-21x9-3840x1646.png` | 3840×1646 PNG |
| 搜索结果 | `search-3x2-3840x2560.png` | 3840×2560 PNG |
| 通用 | `header-universal-5244x2950.png` | 5244×2950 PNG |

截图和创意图目录已被忽略。

## 目录

```text
5min-ios-app/
├── FiveMin.xcodeproj
├── FiveMin/                 # iPhone、iPad、Mac Catalyst
├── FiveMinWidget/
├── FiveMinWatch/ · FiveMinWatchWidget/
├── FiveMinVision/
├── FiveMinTV/
├── scripts/
├── store/artwork/
├── signing/
├── ExportOptions.plist.example
├── LICENSE
└── README.md
```

## 相关项目

[仓库总览](../README.md) · [网页端](../5min-web) · [Android](../5min-android-app) · [鸿蒙](../5min-harmony-app)
