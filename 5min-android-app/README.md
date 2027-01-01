# 5min-android-app · 如厕计时器

Android 原生客户端。运营方 MA HONG。官网：[https://5min.chat](https://5min.chat/)。

默认场景为「如厕 · 5 分钟」。仅供习惯提醒。

## 项目信息

| 项 | 值 |
|----|----|
| applicationId | `chat.fivemin.app` |
| 显示名 | 如厕计时器 / 如廁計時器 / Toilet Timer |
| 版本 | `1.0.26`，`versionCode` 26（`app/build.gradle.kts`） |
| 系统 | minSdk 26，targetSdk 37，compileSdk 37.1 |
| 技术 | Kotlin、Jetpack Compose、前台服务、精确闹钟 |
| 构建 | JDK 25、Gradle 9.9.2、AGP 9.5.2 |
| 界面语言 | `zh-CN`、`zh-TW`、`en` |
| 许可 | [Apache-2.0](./LICENSE) |

Android 包名每一段不能以数字开头，因此不能使用 `chat.5min.app`。

## 功能

| 功能 | 说明 |
|------|------|
| 三栏 | 记录 / 首页 / 我的 |
| 计时 | 预设 3 / 5 / 10 分钟，分组场景，自定义 1–90 分钟 |
| 后台续航 | 前台服务加精确闹钟；进行中通知可暂停、继续、重置 |
| 结束提醒 | 通知、振动、提示音 |
| 快捷入口 | 快捷设置磁贴、桌面快捷方式 |
| 小组件 | 4×2 今日统计与快速开始，2×2 快捷组件，Android 15 及以上锁屏组件 |
| 记录 | 近 14 日本地 SQLite：`files/5min-chat/5min_chat_history.db` |
| 习惯 | 连续里程碑、每日回访、本周对比、小知识、周报分享卡 |
| 数据 | 默认本机保存；可导出或导入本地备份；可选云端同步，数据存放于中国境内 |
| 其他 | 首次隐私同意、计时中保持屏幕常亮、检查 `https://5min.chat/app/android-latest.json` |

锁屏和进行中通知默认不展示具体场景名。

## 打开与调试

用 Android Studio 打开本目录，同步 Gradle 后运行 `app`。

```bash
chmod +x scripts/assemble-debug.sh
./scripts/assemble-debug.sh
```

共享场景和文案由网页端导出：

```bash
cd ../5min-web && npm run export-shared
```

导出结果写入 `app/src/main/assets/shared/`。本端只保留 `zh-CN`、`zh-TW`、`en`。

图标与其他端共用品牌稿：

```bash
python3 scripts/generate_launcher_icons.py
```

## 签名与发布

1. 上架前递增 `app/build.gradle.kts` 中的 `versionCode` 和 `versionName`。
2. 首次发布时生成上传密钥，并备份 `.jks`：

```bash
mkdir -p keystore
keytool -genkeypair -v \
  -keystore keystore/5min-upload.jks \
  -alias 5min \
  -keyalg RSA -keysize 2048 -validity 10000 \
  -storepass '你的密码' -keypass '你的密码' \
  -dname "CN=5min, OU=5min, O=MA HONG, L=Beijing, ST=Beijing, C=CN"
```

3. 复制 `keystore.properties.example` 为 `keystore.properties`，填入路径和密码。
4. 出包：

```bash
chmod +x scripts/release.sh
./scripts/release.sh apk
./scripts/release.sh bundle
```

产物：

- `app/build/outputs/apk/release/5min-android-app-1.0.26.apk`
- `app/build/outputs/bundle/release/5min-android-app-1.0.26.aab`

也可手动执行 `./gradlew :app:assembleRelease` 或 `./gradlew :app:bundleRelease`。脚本会优先选用 Temurin 25 或 Android Studio 自带的 JBR。

Play Console 应用 ID 填 `chat.fivemin.app`。图标可用 `store/artwork/ic_launcher_512.png`。正式发布前声明前台服务和通知用途。

`keystore/` 与 `keystore.properties` 已被忽略。密钥丢失后无法更新同一应用。

## 商店截图

```bash
chmod +x scripts/capture_store_screenshots.sh
./scripts/capture_store_screenshots.sh
```

截图写入 `store/artwork/screenshots/`，该目录已被忽略。调试包可用：

```bash
adb shell am start -n chat.fivemin.app/.MainActivity --es FIVEMIN_SCREENSHOT idle
```

可用值：`idle`、`home`、`running`、`done`。

软件文档补正材料见 [`store/copyright/README.md`](./store/copyright/README.md)。

## 目录

```text
5min-android-app/
├── app/src/main/java/chat/fivemin/app/
├── app/src/main/assets/shared/
├── app/src/main/res/
├── scripts/
├── store/artwork/
├── keystore.properties.example
├── LICENSE
└── README.md
```

## 相关项目

[仓库总览](../README.md) · [网页端](../5min-web) · [鸿蒙](../5min-harmony-app) · [iOS](../5min-ios-app)
