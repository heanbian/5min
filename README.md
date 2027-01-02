# 5min · 如厕计时器

多端仓库。产品显示名「如厕计时器」，运营方 MA HONG。官网：[https://5min.chat](https://5min.chat/)。源码：[github.com/heanbian/5min](https://github.com/heanbian/5min)。

默认场景为「如厕 · 5 分钟」。计时与近 14 日记录默认保存在本机；用户可选择云端同步，数据存放于中国境内。本工具仅供习惯提醒。

## 子项目

| 目录 | 版本 | 标识 | 说明 |
|------|------|------|------|
| [`5min-web`](./5min-web) | 1.0.14 | https://5min.chat | 网页端与云存储 API。Node.js、Express、PostgreSQL |
| [`5min-chrome-extension`](./5min-chrome-extension) | 1.0.10 | Manifest V3 | Chrome 侧栏扩展，计时壳与网页端对齐 |
| [`5min-android-app`](./5min-android-app) | 1.0.27（27） | `chat.fivemin.app` | Android 原生，Kotlin、Jetpack Compose |
| [`5min-harmony-app`](./5min-harmony-app) | 1.0.28（1000028） | `chat.5min.app` | HarmonyOS NEXT 原生，ArkTS |
| [`5min-ios-app`](./5min-ios-app) | 1.0.26（26） | `chat.5min.app` | Apple 平台原生，SwiftUI |
| [`5min-mp`](./5min-mp) | 1.0.22 | 微信小程序 | 原生 WXML / WXSS / JavaScript |

Android 包名每一段不能以数字开头，因此使用 `chat.fivemin.app`。iOS 与鸿蒙使用 `chat.5min.app`。各端显示名均为「如厕计时器」。

## 语言

| 端 | 界面语言 |
|----|----------|
| 网页、iOS | `zh-CN`、`zh-TW`、`en`、`fr`、`ru`、`es`、`ar`、`de`、`bo`、`ja`、`ko`、`pt`、`id` |
| Android、鸿蒙、Chrome 扩展、微信小程序 | `zh-CN`、`zh-TW`、`en` |

文案源是 `5min-web/public/js/i18n/packs/`。场景目录在 `5min-web/shared-export/scenes.json`。

```bash
cd 5min-web && npm run export-shared
cd ../5min-chrome-extension && npm run sync
```

`export-shared` 会按网页端的 13 种语言写出 JSON。导出后，Android、鸿蒙、小程序只保留 `zh-CN`、`zh-TW`、`en`，并让 `scenes.json` 的 `localeCodes` 与之一致。核对命令：

```bash
cd 5min-harmony-app && node scripts/verify-parity.mjs
cd ../5min-mp && node scripts/verify.mjs
```

品牌图标由仓库根目录统一生成：

```bash
python3 scripts/sync_brand_assets.py
```

## 本地预览网页

```bash
cd 5min-web
cp -n server.conf.example server.conf
npm install
npm run dev
```

浏览器打开 `http://127.0.0.1:3300/`。配置项见 `5min-web/server.conf.example`。

## 仓库约定

不要提交：

- 签名与密钥：`*.jks`、`*.p12`、`*.mobileprovision`、`ExportOptions.plist`、`signing.properties`、`keystore.properties`、`local.properties`
- 鸿蒙本地 `build-profile.json5`（仓库只保留 `build-profile.json5.example`）
- 微信 `project.private.config.json`、`private.*.key`
- `5min-web/server.conf`
- IDE 与编辑器目录、构建产物、本地虚拟环境
- 商店截图、创意图和发布包：`store/artwork/screenshots/`、`store/artwork/creative/`、`store/release/`
- 根目录 `Library/`（本机 UserDefaults，不属于项目源码）

可以提交：源码、工程文件、各端 `store/artwork/` 下的图标，以及 `LICENSE`、`NOTICE`、`README.md`。

## 安全与许可

漏洞报告见 [SECURITY.md](./SECURITY.md)。  
各子项目使用 [Apache License 2.0](./LICENSE)。Apache-2.0 不授予「如厕计时器」等品牌标识的商标使用权。
