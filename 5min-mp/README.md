# 如厕计时器（微信小程序）

端侧倒计时工具的**原生微信小程序**子项目（WXML / WXSS / JavaScript，无 uni-app、Taro、Vue、React 等框架，无 npm 运行时依赖）。运营方：MA HONG。官网：https://5min.chat。与 Web / 鸿蒙 / iOS / Android 端功能对齐。

默认场景为「如厕 · 5 分钟」，亦可选 3 / 10 分钟与多场景；结束后振动提醒起身。

仅供习惯提醒，不构成医疗或健康建议。界面覆盖联合国六种工作语文（简体/繁体中文、English、Français、Русский、Español、العربية），另支持 Deutsch、བོད་ཡིག、日本語、한국어、Português、Bahasa Indonesia。

## 功能

| 功能 | 说明 |
|------|------|
| 三 Tab | 记录 / 首页 / 我的 |
| 时长设置 | 「我的」可设默认时长（1–90 分钟） |
| 场景预设 | 多列选择器（分组）；默认「如厕 · 5 分钟」 |
| 近 14 日记录 | 默认本机 `wx.storage`（`5min.chat.history.v1`）；可选云端同步存放于中国境内 |
| 今日累计 | 主页展示当日完成次数与累计时长 |
| 环境音 | 雨声 / 海浪 / 钟声 / 关闭；在「我的」中设置 |
| 隐私同意 | 首次启动门禁；隐私政策 / 用户协议为小程序内原生页（不依赖业务域名） |
| 计时控制 | 开始、暂停、重置；绝对时间戳结算 |
| 到期提醒 | 振动 + Toast；计时中尝试保持屏幕常亮 |
| 每日回访 | 「我的」可开每日提醒；订阅消息需配置模板（见下） |
| 备案 | 「我的 › 备案」弹窗展示备案号 |

版本号：`1.0.18`（见 `app.js` → `globalData.appVersion`）。

### 订阅消息（开启打卡提醒）

公共模板：**每日习惯记录提醒**（备忘录）

| 顺序 | 关键词 | 下发字段（默认） |
|------|--------|------------------|
| 1 | 习惯名称 | `thing1` |
| 2 | 提醒时间 | `time2` |
| 3 | 温馨提示 | `thing3` |

1. 公众平台提交选用后，在「我的模板」复制模板 ID  
2. 填入 `utils/subscribeNudge.js` 的 `TMPL_ID`（并核对字段名是否与上表一致）  
3. 重新编译 → 「我的 › 开启打卡提醒」授权  

下发 payload 可用 `buildSubscribeData({ habitName, remindAt, tip })`。

## 技术栈

- 原生小程序：`app.*` + `pages/*` + `utils/*`
- 场景与文案：`shared/`（与鸿蒙 / Web shared-export 同源；运行时读 `.js` 模块）
- 调试基础库：见 `project.config.json` 的 `libVersion`

## 本地预览

1. 安装并打开 [微信开发者工具](https://developers.weixin.qq.com/miniprogram/dev/devtools/download.html)
2. 选择「导入项目」，目录指向本仓库的 `5min-mp/`
3. AppID 使用 `project.config.json` 中已配置的正式 AppID

**勿**在 `app.json` 开启 `lazyCodeLoading`：在开发者工具 2.02 + 基础库 3.18 下会报 `Component is not found in path "wx://not-found"`，页面无法注册。本项目无自定义组件，代码质量里「启用组件按需注入」未通过可忽略（一般不阻断上传审核）。

隐私政策、用户协议与关于在 `pages/legal/` 内嵌展示；如厕小知识在 `pages/knowledge/` 原生页。均无需业务域名即可阅读与审核。可选 FAQ / 下载等外链走 `pages/webview/`（`<web-view>`），正式环境需配置业务域名 `5min.chat`。「我的」页含官方 `<reward />` 赞赏组件（需在开发者助手开通）。

上传代码密钥（`private.*.key`）仅用于 CI / `miniprogram-ci`，已在 `.gitignore` 与 `packOptions.ignore` 中排除，勿提交仓库。

## 校验

```bash
node scripts/verify.mjs
node scripts/functional-verify.mjs
```

## 目录结构

```
5min-mp/
├── app.js / app.json / app.wxss
├── pages/
│   ├── index/      # 计时主页
│   ├── records/    # 近 14 日记录
│   ├── mine/       # 设置 / 支持（含 <reward />）/ 备案
│   ├── legal/      # 隐私 / 协议 / 关于（原生页）
│   ├── knowledge/  # 如厕小知识（原生）
│   └── webview/    # 可选 https 外链（FAQ / 下载；域名白名单）
├── utils/          # i18n、prefs、history、提醒、环境音…
├── shared/         # scenes.js + locales/*.js（JSON 为导出产物，上传忽略）
├── scripts/        # 本地校验
└── assets/         # logo / tab 图标 / 分享图
```

## 同步共享文案

```bash
# 以 5min-web 导出脚本为源；会同步 Android / 鸿蒙 / iOS，并生成小程序 JSON + .js
cd ../5min-web && npm run export-shared
```

同步后请复查小程序侧专有键（如 `invalidLink`、`feedbackEmail`）。`beianIcp` 由导出脚本按渠道写入：网页版 `号-4`，Android / 鸿蒙 / iOS `号-6A`，微信小程序 `号-5X`。

## 许可

Apache-2.0（见 `LICENSE`）。
