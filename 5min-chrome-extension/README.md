# 5min-chrome-extension · 如厕计时器

端侧倒计时工具的 **Chrome 扩展**子项目（Manifest V3 · Side Panel · 原生 ES modules）。与 [`5min-web`](../5min-web) 功能对齐，面向 [Chrome Web Store](https://chromewebstore.google.com/) 上架。运营方：MA HONG。官网：[https://5min.chat](https://5min.chat/)。

**定名**：如厕计时器。默认「如厕 · 5 分钟」。仅供习惯提醒，不构成医疗或健康建议。

## 功能（对齐 5min-web）

| 功能 | 说明 |
|------|------|
| 场景预设 | 分组场景 + 搜索 / 常用推荐；可添加自定义场景（1–90 分钟） |
| 计时控制 | 开始 / 暂停 / 重置；绝对时间戳结算；侧栏关闭后由 `chrome.alarms` 续航 |
| 到期提醒 | 提示音、系统通知；面板关闭时走离屏文档（offscreen）播报 |
| 近 14 日记录 | 本机 `localStorage`；支持筛选、导出 CSV、分享小结 |
| 留存习惯 | 连续打卡、超时画像、结束后仪式、每日小知识（链到官网） |
| 环境音 | 雨声 / 海浪 / 钟声（Web Audio，无外链音源） |
| 多语言 | 简体中文、繁体中文、English |
| 云存储 | 可选；`https://5min.chat/api/v1/storage`（中国境内）；设备凭证鉴权 |
| 隐私门禁 | 首次同意；政策 / 协议打开官网页面 |

## 技术栈

- Manifest V3：`side_panel` + `background` service worker（module）
- UI：自 `5min-web/public` 同步的计时壳（HTML / CSS / ES modules），无框架、无打包器
- 后台：`chrome.alarms` / `chrome.notifications` / `chrome.offscreen` / `chrome.storage`
- 权限最小化：无 `<all_urls>`、无远程可执行代码

## 目录

```
5min-chrome-extension/
├── LICENSE · NOTICE           # Apache-2.0 + 字体 / 商标声明（对齐 5min-web）
├── manifest.json
├── index.html                 # Side Panel 主界面
├── background/service-worker.js
├── offscreen/                 # 面板关闭时的提示音
├── js/ · css/ · fonts/ · img/ # 与 5min-web 对齐的计时壳（含 OFL 字体许可证）
├── icons/                     # 16 / 32 / 48 / 128
├── _locales/                  # 商店 / 工具栏文案（zh_CN · zh_TW · en）
├── scripts/
│   ├── sync-from-web.mjs      # 从 5min-web 刷新并打补丁
│   ├── verify.mjs
│   ├── package.mjs            # 生成 store/release/*.zip
│   └── gen-icons.py
├── store/listing.md           # 上架文案与隐私披露草稿
└── README.md
```

## 本地加载

1. Chrome 打开 `chrome://extensions`
2. 开启「开发者模式」
3. 「加载已解压的扩展程序」→ 选择本目录
4. 点击工具栏图标打开侧边栏；首次使用需同意隐私提示

## 从 Web 同步

```bash
# 先在 5min-web 导出共享文案（如有场景 / i18n 变更）
cd ../5min-web && npm run export-shared

cd ../5min-chrome-extension
npm run sync      # 拉取 public 计时壳并重新打 Chrome 补丁
npm run verify
npm run icons     # 可选：从 img/logo.png 重生成 icons/
```

Chrome 专有文件（`manifest.json`、`background/`、`offscreen/`、`js/extConfig.js`、`js/boot.js`、`js/i18n/locales.js`、`css/extension.css`、`_locales/`）不会被 Web 覆盖。同步后仅保留 `zh-CN` / `zh-TW` / `en` 语言包。

## 打包上架

```bash
npm run verify
npm run package   # → store/release/5min-chrome-extension-<version>.zip
```

上架清单见 [`store/listing.md`](./store/listing.md)；Privacy practices 表单对照见 [`store/privacy-practices.md`](./store/privacy-practices.md)。隐私政策 URL：`https://5min.chat/privacy.html`（已覆盖 Chrome 扩展）。

### Chrome Web Store 要点

- Manifest V3；无远程可执行代码；最小权限 + 可选主机权限（仅云同步）
- 关闭云同步时撤销 `optional_host_permissions`
- 卸载回访：`chrome.runtime.setUninstallURL` → 官网 FAQ
- 提交前：`npm run verify && npm run package`

官网下载页（`5min-web/public/download.html`）读取 `app/chrome-latest.json`。发版后请将 zip 上传至 CDN（与 `zipUrl` 一致）；Chrome Web Store 上架后把 `storeUrl` 填为商店链接，页面会优先显示「应用商店」。

### 商店截图

尺寸与镜头说明见 [`store/artwork/screenshots/README.txt`](./store/artwork/screenshots/README.txt)。扩展内置截图态：

```text
chrome-extension://<ID>/index.html?shot=idle|running|warn|done|scenes|records|settings
```

侧栏截屏合成 1280×800：

```bash
npm run compose-shot -- --panel /tmp/panel.png --out store/artwork/screenshots/01_idle_start.png
```

### 权限说明（商店审核用）

| 权限 | 用途 |
|------|------|
| `sidePanel` | 主界面 |
| `alarms` | 侧栏关闭后仍能在结束时刻提醒 |
| `notifications` | 计时结束 / 剩 1 分钟系统通知 |
| `offscreen` | 面板关闭时播放结束提示音 |
| `storage` | 镜像进行中的计时会话与提醒偏好（供 service worker 读取） |
| 可选主机权限 `https://5min.chat/api/v1/storage/*` | 用户开启云端同步时再请求 |

## 许可

- 软件许可证：[Apache License 2.0](./LICENSE)
- 归属与第三方声明：[NOTICE](./NOTICE)（含商标说明、字体 SIL OFL）
- 字体：`fonts/OFL.txt`（Noto Sans SC）、`fonts/OFL-PlusJakartaSans.txt`（Plus Jakarta Sans）
- 产品用户协议 / 隐私政策（非本软件许可证）：https://5min.chat/terms.html · https://5min.chat/privacy.html

运营方：MA HONG。再分发请保留 `LICENSE` 与 `NOTICE`；Apache-2.0 不授予「如厕计时器」等品牌标识的商标使用权。
