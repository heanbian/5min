# 5min-ios-app

**如厕计时器** — iOS 原生客户端。运营方：MA HONG。官网：https://5min.chat。

| 项 | 值 |
|------|------|
| Bundle ID | `chat.5min.app` |
| 显示名 | 如厕计时器（`CFBundleDisplayName`） |
| 版本 | `FiveMin/Info.plist` → `CFBundleShortVersionString` / `CFBundleVersion`（与工程 `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION` 保持一致；当前 `1.0.24` / `24`） |
| 技术 | SwiftUI · UserNotifications · AVAudioEngine · Core Haptics |
| 最低系统 | **iOS / iPadOS / macOS / tvOS / visionOS / watchOS 26+**（建议用 **Xcode 27.1+ / iOS 27.1 SDK** 构建以完整适配 iPhone Duo） |
| 设备 | iPhone（含 **iPhone Duo**）/ iPad / Mac（Mac Catalyst + Designed for iPad）/ Apple TV / Apple Vision Pro / Apple Watch |
| 工程 | `FiveMin.xcodeproj` |
| 许可 | [LICENSE](./LICENSE)（Apache-2.0） |

## 功能

- 底部三栏：记录 / 主页 / 我的（与鸿蒙客户端对齐）
- 时长预设 3 / 5 / 10 分钟与分组场景；「我的」支持自定义 1–90 分钟
- 绝对时间戳倒计时；到期系统本地通知 + 提示音与触觉（提示音可关闭，仍保留振动）
- 首次启动隐私政策同意；语言：联合国六种工作语文（简体/繁体中文、English、Français、Русский、Español、العربية）及 Deutsch、བོད་ཡིག、日本語、한국어、Português、Bahasa Indonesia
- 记录页：近 14 日统计与明细（SQLite：`Application Support/5min-chat/5min_chat_history.db`）
- 今日累计；计时中常亮（`isIdleTimerDisabled`）；结束后轻触表盘可再次提醒
- **iPhone Duo**：按窗口尺寸自适应；外屏竖排，内屏/横屏/分屏双栏；Tab 使用 `sidebarAdaptable`
- **iPadOS**：`TARGETED_DEVICE_FAMILY = 1,2`；自适应侧栏 Tab；全方向
- **macOS**：Mac Catalyst + Designed for iPad；沙盒 + 网络客户端权限；Live Activity 在 Mac 上自动停用；菜单栏倒计时
- **系统表面**：Live Activity / 主屏幕（含 StandBy 大号）/ 锁屏 / 控制中心；Siri 与快捷指令可后台开始、暂停、继续
- **Apple Watch**：手腕开始/暂停，结束震动；表盘复杂功能只显示剩余时间，默认不显示场景名
- **visionOS**：原生窗口应用，沿用主页 / 记录 / 我的；Live Activity 与 Apple Watch 同步仅在 iPhone 上启用
- **tvOS**：遥控器焦点计时页，开始 / 暂停 / 继续 / 重置，以及 3 / 5 / 10 分钟与场景
- **专注过滤**：睡眠 / 勿扰时结束提醒仅震动

### iPhone Duo / 多窗口说明

依据 [Preparing your app for iPhone Duo](https://developer.apple.com/documentation/technologyoverviews/preparing-your-app-for-iphone-duo)：

- 布局依据 `GeometryReader` / size class，**不**用 `UIScreen.main` 或固定机型尺寸
- 展开内屏或横屏时自动切到宽布局；折叠回外屏恢复紧凑布局
- 正式优化建议使用 **Xcode 27.1+** 构建；本工程最低系统为 **26+**

本地静态校验：

```bash
python3 scripts/verify-ios-functional.py
```

---

## 开发工具

| 工具 | 用途 |
|------|------|
| macOS + **Xcode 27.1+**（iOS / macOS 27 SDK） | 编译、模拟器（含 iPhone Duo）、真机、Archive、Mac Catalyst |
| Apple ID / Developer Program | 真机与上架 |
| **Node.js 18+** | 导出共享文案 |
| **Python3 + Pillow** | 重出图标（可复用 Android `.tools-venv`） |

### 打开并运行

1. 用 Xcode 打开 `FiveMin.xcodeproj`。
2. **Signing & Capabilities** → 选择 **Team**。
3. 顶部目标选 **FiveMin**（iPhone / iPad / Mac）、**FiveMinVision**（Apple Vision Pro）或 **FiveMinTV**（Apple TV），也可选已连接真机。
4. `⌘R` 运行。

通知 / 声触 / 触觉建议真机验收。

共享文案：

```bash
cd ../5min-web && npm run export-shared
```

同步到 `FiveMin/Resources/shared/`。

图标重出（与 Android / 鸿蒙同品牌）：

```bash
# 需 Pillow；可复用 Android 工程虚拟环境
../5min-android-app/.tools-venv/bin/python scripts/generate_icons.py
```

写入：

- `FiveMin/Assets.xcassets/AppIcon.appiconset/AppIcon.png`（1024，无透明）
- `FiveMin/Assets.xcassets/Logo.imageset/`（页眉圆形品牌标：timer ring + 5，1x/2x/3x）
- `store/artwork/ic_launcher_*.png`、`logo.png`

---

## 签名

### 调试（推荐）

Xcode → **Signing & Capabilities** → 勾选 **Automatically manage signing** → 选择 Team。

### 正式发布（App Store）

1. 在 [App Store Connect](https://appstoreconnect.apple.com/) 创建应用（Bundle ID `chat.5min.app`）。
2. Xcode 同一 Team，确认 Release 使用 Distribution 证书（Automatic 即可）。
3. 复制导出配置（CLI 打包用）：

```bash
cp ExportOptions.plist.example ExportOptions.plist
# 将 YOUR_TEAM_ID 换成 Membership 中的 Team ID
```

4. 可选：复制 `signing.properties.example` → `signing.properties` 作本地备忘；证书 / Profile / API Key 放 `signing/material/`（已 gitignore）。

> `ExportOptions.plist`、`signing.properties`、`signing/material/`、`store/release/` **勿提交 Git**。

---

## 版本号

每次上架递增 **Build**（`CFBundleVersion`）；对外版本变了再改 **Version**（`CFBundleShortVersionString`）。

两处保持一致：

1. `FiveMin/Info.plist` → `CFBundleShortVersionString` / `CFBundleVersion`
2. Xcode Target → General → Version / Build
 （或 `project.pbxproj` 的 `MARKETING_VERSION` / `CURRENT_PROJECT_VERSION`）

当前：`1.0.24`（Build `24`）。每次上架递增 Build；对外版本变了再改 Version。iPhone、Vision Pro、Apple TV 与 Watch 的 Version / Build 保持一致。

---

## 打包正式版（IPA）

### 方式 A：脚本（与 Android / 鸿蒙 `scripts/release.sh` 对应）

```bash
chmod +x scripts/release.sh
cp ExportOptions.plist.example ExportOptions.plist # 首次
# 编辑 teamID
./scripts/release.sh
# → store/release/5min-ios-app-1.0.24.ipa
```

### 方式 B：Xcode

1. 目标选 **Any iOS Device (arm64)**
2. **Product → Archive**
3. Organizer → **Distribute App** → App Store Connect

上传也可用 Transporter。图标可用 `store/artwork/ic_launcher_1024.png`；截图本地生成到 `store/artwork/screenshots/`（已 gitignore，勿提交）。

### 上架文案要点

- 名称：如厕计时器；类别：**工具（Utilities）**
- 描述：端侧倒计时工具；习惯提醒；数据默认保存在本机；可选云端同步存放于中国境内；不要求注册账户
- 隐私政策：`https://5min.chat/privacy.html`
- 通知用途：倒计时结束后本机提醒起身（见 `NSUserNotificationsUsageDescription`）

---

## 文案修改

| 类型 | 位置 |
|------|------|
| 界面多语言 / 场景 | `5min-web/public/js/i18n/locales.js` → `export-shared` |
| 显示名 / 通知权限 | `FiveMin/Info.plist` |
| 商店元数据 | App Store Connect |

书面语与合规约定见 `5min-web/README.md`「术语与文案约定」。**勿**把 `Resources/shared/**` 当长期源。

---

## Git 应提交 / 勿提交

**应提交**

- 源码、`FiveMin.xcodeproj`、`Info.plist`、`Assets.xcassets`（含 AppIcon / Logo）
- `scripts/`、`store/artwork/` 下图标（`ic_launcher_*.png`、`logo.png`）
- `ExportOptions.plist.example`、`signing.properties.example`、`signing/README.md`
- `LICENSE`、`README.md`、`.gitignore`

**勿提交**（已在 `.gitignore`）

- `ExportOptions.plist`、`signing.properties`、`signing/material/`
- `build/`、`DerivedData/`、`*.ipa`、`*.xcarchive`、`store/release/`
- `store/artwork/screenshots/`、`store/artwork/creative/`（本地生成的商店截图 / 创意图）
- 本地测试目录与 `*.xcresult`
- `xcuserdata/`、证书与描述文件、本地虚拟环境
---

## 目录速查

```text
5min-ios-app/
├── FiveMin.xcodeproj
├── FiveMinVision/ # visionOS 目标
├── FiveMinTV/     # tvOS 目标
├── FiveMin/
│ ├── Info.plist
│ ├── Assets.xcassets/ # AppIcon · Logo · AccentColor
│ ├── Resources/shared/ # ← export-shared
│ ├── Features/Root|Timer|Records|Mine/
│ ├── Data/          # Prefs · HistoryStore(SQLite) · I18n
│ └── Services/
├── scripts/
│ ├── generate_icons.py
│ ├── capture_store_screenshots.sh
│ └── release.sh
├── store/artwork/ # 图标可入库；screenshots/ · creative/ 已忽略
├── signing/ # 本地签名说明；material/ 不入库
├── ExportOptions.plist.example
├── signing.properties.example
├── LICENSE
└── README.md
```

## 说明

本工具仅供习惯提醒；数据默认存本机；可选云端同步存放于中国境内。
