# 5min-chrome-extension · 如厕计时器

Chrome 扩展子项目。主界面在侧栏，计时壳与 [`5min-web`](../5min-web) 对齐。运营方 MA HONG。官网：[https://5min.chat](https://5min.chat/)。

默认场景为「如厕 · 5 分钟」。仅供习惯提醒。

## 项目信息

| 项 | 值 |
|----|----|
| 版本 | `1.0.10`（`manifest.json`、`package.json`） |
| 规范 | Manifest V3 |
| 最低 Chrome | 116 |
| 工具链 | Node.js ≥ 20，仅用于同步、校验和打包 |
| 界面语言 | `zh-CN`、`zh-TW`、`en` |
| 许可 | [Apache-2.0](./LICENSE)，第三方声明见 [NOTICE](./NOTICE) |

## 功能

| 功能 | 说明 |
|------|------|
| 侧栏计时 | 开始、暂停、重置；按绝对时间戳结算 |
| 场景 | 分组场景、搜索、自定义场景 |
| 结束提醒 | 提示音和系统通知。侧栏关闭后由 `chrome.alarms` 续航，提示音走 offscreen 文档 |
| 记录 | 本机保存近 14 日明细，可导出和分享 |
| 快捷操作 | `Alt+Shift+5` 开始如厕计时，`Alt+Shift+S` 开始当前场景；工具栏右键菜单可执行同样操作 |
| 新标签页 | `ntp.html`。默认关闭，开启后显示计时入口 |
| 云存储 | 可选。仅在用户开启同步时请求 `https://5min.chat/api/v1/storage/*` |
| 隐私 | 首次使用需同意。政策与协议打开官网页面 |

## 本地加载

1. 打开 `chrome://extensions`
2. 开启「开发者模式」
3. 选择「加载已解压的扩展程序」，目录指向本文件夹
4. 点击工具栏图标打开侧栏

## 同步与打包

网页端场景或文案有变更时：

```bash
cd ../5min-web && npm run export-shared
cd ../5min-chrome-extension
npm run sync
npm run verify
```

`npm run sync` 从 `5min-web/public` 刷新计时壳，并只保留 `zh-CN`、`zh-TW`、`en`。下列文件由扩展自己维护，不会被网页覆盖：`manifest.json`、`background/`、`offscreen/`、`ntp.html`、`js/extConfig.js`、`js/boot.js`、`js/i18n/locales.js`、`css/extension.css`、`_locales/`。

图标可按需重出：

```bash
npm run icons
```

上架包：

```bash
npm run verify
npm run package
```

产物：`store/release/5min-chrome-extension-1.0.10.zip`。该目录已被忽略。

上架文案见 [`store/listing.md`](./store/listing.md)，隐私表单对照见 [`store/privacy-practices.md`](./store/privacy-practices.md)。隐私政策：`https://5min.chat/privacy.html`。

发版后更新官网 `5min-web/public/app/chrome-latest.json`。`storeUrl` 留空时，下载页使用压缩包地址；填写商店链接后，页面优先显示商店入口。

## 权限

| 权限 | 用途 |
|------|------|
| `sidePanel` | 侧栏主界面 |
| `alarms` | 侧栏关闭后在结束时刻提醒 |
| `notifications` | 计时结束或剩余不足 1 分钟时通知 |
| `offscreen` | 侧栏关闭时播放结束提示音 |
| `storage` | 保存进行中的会话，供 service worker 读取 |
| `contextMenus` | 工具栏右键开始计时 |
| 可选主机权限 `https://5min.chat/api/v1/storage/*` | 用户开启云端同步后再请求；关闭同步后撤销 |

扩展不加载远程可执行代码，也不申请 `<all_urls>`。卸载回访地址为 `https://5min.chat/faq.html`。

## 商店截图

尺寸和镜头见 [`store/artwork/screenshots/README.txt`](./store/artwork/screenshots/README.txt)。截图态：

```text
chrome-extension://<扩展 ID>/index.html?shot=idle
```

可用值：`idle`、`running`、`warn`、`done`、`scenes`、`records`、`settings`。

合成 1280×800：

```bash
npm run compose-shot -- --panel /tmp/panel.png --out store/artwork/screenshots/01_idle_start.png
```

## 目录

```text
5min-chrome-extension/
├── manifest.json
├── index.html · ntp.html
├── background/service-worker.js
├── offscreen/
├── js/ · css/ · fonts/ · img/ · icons/
├── _locales/
├── scripts/
├── store/
├── LICENSE · NOTICE
└── README.md
```

## 许可

再分发时请保留 `LICENSE` 与 `NOTICE`。用户协议和隐私政策不是本软件许可证，见 [https://5min.chat/terms.html](https://5min.chat/terms.html) 与 [https://5min.chat/privacy.html](https://5min.chat/privacy.html)。
