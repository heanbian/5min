# 5min-harmony-app · 如厕计时器

HarmonyOS NEXT 原生客户端。运营方 MA HONG。官网：[https://5min.chat](https://5min.chat/)。

默认场景为「如厕 · 5 分钟」。仅供习惯提醒。

## 项目信息

| 项 | 值 |
|----|----|
| bundleName | `chat.5min.app` |
| AGC App ID | `6917621936327753309` |
| 显示名 | 如厕计时器 |
| 版本 | `1.0.28`，`versionCode` `1000028`（`AppScope/app.json5`） |
| 版本规则 | `versionCode = major * 1000000 + minor * 1000 + patch` |
| SDK | compatible / target `26.0.0`，Hvigor `modelVersion` `26.0.0` |
| 设备 | phone、tablet |
| 技术 | ArkTS、ArkUI Stage、Preferences、RDB、通知、振动 |
| 界面语言 | `zh-CN`、`zh-TW`、`en` |
| 许可 | [Apache-2.0](./LICENSE) |

## 功能

| 功能 | 说明 |
|------|------|
| 三栏 | 记录 / 首页 / 我的 |
| 计时 | 预设 3 / 5 / 10 分钟，分组场景，自定义 1–90 分钟；按绝对时间戳结算 |
| 结束提醒 | 本地通知、约 5 秒提示音和振动；后台可走 `reminderAgent` |
| 系统表面 | 实况窗倒计时；2×2 与 2×4 桌面卡片，宽卡片可暂停 |
| 记录 | 近 14 日 RDB：`databaseDir/rdb/5min-chat/5min_chat_history.db` |
| 习惯 | 连续里程碑、本周对比、每日回访、小知识、周报分享卡 |
| 数据 | 默认本机保存；可本地备份；可选云端同步，数据存放于中国境内 |
| 其他 | 首次隐私同意、计时中保持屏幕常亮、检查 `https://5min.chat/app/harmony-latest.json` |
| 深链 | `?scene=`、`start=1` |

锁屏和桌面卡片默认不显示场景名。仅在倒计时进行中保持屏幕常亮。

## 打开工程

使用 DevEco Studio 26.0.0 或更高版本打开本目录。

若提示工程需要升级，使用 `Tools` → `Migrate Assistant`，或确认 `hvigor/hvigor-config.json5` 的 `modelVersion` 为 `26.0.0` 后执行 `File` → `Sync and Refresh Project`。

共享场景和文案：

```bash
cd ../5min-web && npm run export-shared
node scripts/verify-parity.mjs
```

导出写入 `entry/src/main/resources/rawfile/shared/`。本端只保留 `zh-CN`、`zh-TW`、`en`。`verify-parity.mjs` 会检查语言列表和关键文案。

图标：

```bash
../5min-android-app/.tools-venv/bin/python scripts/generate_icons.py
```

## 签名

调试可在 `File` → `Project Structure` → `Signing Configs` 勾选自动生成签名。

正式发布：

1. 在 [AppGallery Connect](https://developer.huawei.com/consumer/cn/service/josp/agc/index.html) 使用 App ID `6917621936327753309`、包名 `chat.5min.app`，下载发布证书和 Profile。
2. 将材料放到 `signing/material/`：
   - `5min_chat.cer`
   - `5min_chatRelease.p7b`
   - `5min_chat.p12`，alias 为 `5min_chat`
3. 在 DevEco 的 Signing Configs 中关闭自动签名，填入上述文件和密码后 Apply。IDE 会把密码加密写入本地 `build-profile.json5`。
4. 可选：复制 `signing.properties.example` 为 `signing.properties`，再执行 `python3 scripts/apply-signing.py`。

若在 AGC 删除旧应用并新建，必须改用绑定新 App ID 的 Profile。

不要提交 `signing.properties`、`signing/material/` 和本地 `build-profile.json5`。仓库只保留 `build-profile.json5.example`。

## 打包与上架

上架前递增 `AppScope/app.json5` 的 `versionName` 和 `versionCode`。

```bash
chmod +x scripts/release.sh
./scripts/release.sh hap
./scripts/release.sh app
```

产物：

- `store/release/5min-harmony-app-1.0.28.hap`
- `store/release/5min-harmony-app-1.0.28.app`

脚本会优先复制已签名产物。上传 AppGallery 时使用发布证书签出的 `.app`，不要使用调试签名或未签名包。图标可用 `store/artwork/ic_launcher_1024.png`。

也可在 DevEco 中执行 `Build` → `Build Hap(s)/APP(s)`。

商店截图：

```bash
./scripts/capture_store_screenshots.sh
```

## App Linking

直达链接：`https://5min.chat/5min-harmony-app`

1. 公网文件：`https://5min.chat/.well-known/applinking.json`。源文件是 `../5min-web/public/.well-known/applinking.json`，其中 `appIdentifier` 为上述 App ID。
2. 在开发者中心为域名 `https://5min.chat` 发布 App Linking，并配置直达应用市场，`path` 为 `5min-harmony-app`。
3. 客户端 `module.json5` 使用独立 skill：`host` 为 `5min.chat`，`path` 为 `5min-harmony-app`，`domainVerify` 为 `true`。请用手动签名安装后验证。
4. 安装约 20 秒后，可用 `hdc shell hidumper -s AppDomainVerifyManager` 查看校验结果。

## 目录

```text
5min-harmony-app/
├── AppScope/app.json5
├── entry/src/main/ets/
├── entry/src/main/resources/rawfile/shared/
├── hvigor/
├── scripts/
├── store/artwork/
├── build-profile.json5.example
├── signing.properties.example
├── LICENSE
└── README.md
```

## 相关项目

[仓库总览](../README.md) · [网页端](../5min-web) · [Android](../5min-android-app) · [iOS](../5min-ios-app)
