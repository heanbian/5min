# 5min-mp · 如厕计时器

微信小程序子项目。使用原生 WXML、WXSS 和 JavaScript，运行时不依赖 npm，也不使用 uni-app、Taro、Vue 或 React。运营方 MA HONG。官网：[https://5min.chat](https://5min.chat/)。

默认场景为「如厕 · 5 分钟」。仅供习惯提醒。

## 项目信息

| 项 | 值 |
|----|----|
| 版本 | `1.0.22`（`app.js` 的 `globalData.appVersion`） |
| 基础库 | `3.18.0`（`project.config.json` 的 `libVersion`） |
| AppID | 仓库中的 `project.config.json` 为占位 `----`。本地正式 AppID 放在 `project.private.config.json`，该文件已被忽略 |
| 界面语言 | `zh-CN`、`zh-TW`、`en` |
| 许可 | [Apache-2.0](./LICENSE)，第三方声明见 [NOTICE](./NOTICE) |

## 功能

| 功能 | 说明 |
|------|------|
| 三栏 | 记录 / 首页 / 我的 |
| 计时 | 开始、暂停、重置；按绝对时间戳结算；计时中保持屏幕常亮 |
| 场景 | 分组选择和搜索；默认可选 3 / 5 / 10 分钟；「我的」可设 1–90 分钟 |
| 结束提醒 | 振动和页面提示 |
| 环境音 | 雨声、海浪、钟声或关闭 |
| 记录 | 默认保存在本机 `wx.storage`；可选云端同步，数据存放于中国境内 |
| 习惯 | 今日累计、连续记录、每日回访、周报分享卡 |
| 关于 | `pages/legal/` 为小程序内页面，不依赖业务域名 |
| 外链 | FAQ、下载等通过 `pages/webview/` 打开，正式环境需配置业务域名 `5min.chat` |

「我的」页包含官方赞赏组件 `<reward />`，需在微信侧开通。

小程序当前没有独立的小知识页面。网页端的小知识文章仍由站点提供。

## 本地预览

1. 安装 [微信开发者工具](https://developers.weixin.qq.com/miniprogram/dev/devtools/download.html)
2. 导入本目录 `5min-mp/`
3. 在本地私有配置中填写正式 AppID

不要在 `app.json` 中开启 `lazyCodeLoading`。本项目没有自定义组件。

上传代码密钥 `private.*.key` 只用于 CI 或 `miniprogram-ci`，不要提交。

## 校验

```bash
node scripts/verify.mjs
node scripts/functional-verify.mjs
```

## 订阅消息

模板 ID 写在 `utils/subscribeNudge.js`。每日回访使用公共模板「每日习惯记录提醒」，关键词顺序为：

| 顺序 | 关键词 | 字段 |
|------|--------|------|
| 1 | 习惯名称 | `thing1` |
| 2 | 提醒时间 | `time2` |
| 3 | 温馨提示 | `thing3` |

若在公众平台更换模板，同步修改该文件中的模板 ID 和字段名，然后在「我的」中重新授权。里程碑和计时结束提醒使用各自的可选模板；对应 ID 留空时跳过。

服务端派发需要在 `5min-web/server.conf` 配置微信凭证，并执行 `npm run dispatch-subscribe`。

## 共享文案

```bash
cd ../5min-web && npm run export-shared
node scripts/verify.mjs
```

导出写入 `shared/`。运行时只加载 `zh-CN`、`zh-TW`、`en`。导出后若出现其他语言文件，删除多余文件，并确认 `scenes.json` 的 `localeCodes` 只有这三种。

## 目录

```text
5min-mp/
├── app.js · app.json · app.wxss
├── pages/index · records · mine · legal · webview · growth
├── utils/
├── services/timer.js
├── shared/
├── scripts/
├── assets/
├── LICENSE · NOTICE
└── README.md
```

## 相关项目

[仓库总览](../README.md) · [网页端](../5min-web) · [Android](../5min-android-app) · [鸿蒙](../5min-harmony-app) · [iOS](../5min-ios-app)
