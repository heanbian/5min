# 5min-web · 如厕计时器

网页端子项目，同时提供站点页面和 App 云存储 API。运营方 MA HONG。官网：[https://5min.chat](https://5min.chat/)。

默认场景为「如厕 · 5 分钟」。计时默认保存在浏览器本机。仅供习惯提醒。

## 项目信息

| 项 | 值 |
|----|----|
| 版本 | `1.0.14`（`package.json`） |
| 运行环境 | Node.js ≥ 24 |
| 服务端 | Express 5、Helmet、`pg` |
| 前端 | `public/` 中的 HTML、CSS、原生 ES modules，无前端打包 |
| 数据 | PostgreSQL：访客日志、云存储、小程序订阅 |
| 默认端口 | `3300` |
| 界面语言 | `zh-CN`、`zh-TW`、`en`、`fr`、`ru`、`es`、`ar`、`de`、`bo`、`ja`、`ko`、`pt`、`id` |
| 许可 | [Apache-2.0](./LICENSE)，第三方声明见 [NOTICE](./NOTICE) |

语言运行时在 `public/js/i18n/locales.js`，语言包在 `public/js/i18n/packs/`。默认预加载简体中文，其余按需加载。优先读取 `?lang=`，其次 `localStorage`，再次浏览器语言。

## 功能

| 功能 | 说明 |
|------|------|
| 场景与时长 | 分组场景、搜索、常用推荐；自定义场景约 1–90 分钟 |
| 计时 | 开始、暂停、重置；按绝对时间戳结算。同一浏览器只保留一个进行中的计时，多标签页同步 |
| 结束提醒 | 提示音、振动、系统通知；可分别设置标准 / 安静 / 静默。离开页面后仍尽量提醒，返回时补上结果；浏览器可能延迟 |
| 环境音 | 雨声、海浪、钟声，由 Web Audio 本机生成；记住上次选择，播放仍需一次操作 |
| 记录 | 本机保存当日与近 14 日明细，可筛选、导出 CSV、分享小结 |
| 习惯 | 连续里程碑、本周对比、每日回访、今日小知识、超时画像。授权通知后，页面未打开时也可尽量发送回访；当日已有记录则跳过 |
| 深链 | `?scene=`、`?start=1`、`?sec=`、`?lang=` |
| PWA | `site.webmanifest` 与 `sw.js`。快捷方式：如厕、刷牙、方便面、洗手 |
| 云存储 | 可选。`/api/v1/storage`，数据存放于中国境内。开启后需确认已保存数据码；无账户登录 |
| 站点页 | 关于、常见问题、隐私政策、用户协议跟随界面语言；公开默认简体中文。下载、捐赠、小知识仍为中文页 |

## 本地运行

```bash
cp -n server.conf.example server.conf
npm install
npm run dev
```

也可执行 `./run.sh`。打开 `http://127.0.0.1:3300/`。

后台启停：

```bash
npm start
./start.sh
./stop.sh
```

检查：

```bash
npm test
npm run lint
```

## 配置

复制 `server.conf.example` 为 `server.conf`。该文件已被忽略，不要提交。

| 变量 | 含义 |
|------|------|
| `PORT` | 监听端口，默认 `3300` |
| `TRUST_PROXY` | 位于可信反向代理之后时设为 `1` |
| `DB_HOST` / `DB_PORT` / `DB_USER` / `DB_PASSWORD` / `DB_NAME` | PostgreSQL 连接 |
| `STORAGE_PEPPER` | 设备 secret 的哈希盐。`NODE_ENV=production` 时必填，且至少 16 个字符 |
| `WECHAT_MP_APPID` / `WECHAT_MP_SECRET` | 小程序凭证，用于 `/mp-link` 和订阅消息 |
| `WECHAT_MP_STATE` | 订阅消息跳转态，默认 `formal` |
| `VISITOR_GEO_ENABLED` | 访客地理解析，默认开启 |
| `FIVEMIN_ROOT` / `FIVEMIN_PUBLIC` | 覆盖应用根目录和 `public/` 路径 |

表结构在进程启动后按需确保，没有单独的 migration 目录。

## 云存储 API

前缀：`/api/v1/storage`。鉴权头：`X-Device-Id`、`X-Device-Secret`。服务端只保存 secret 的加盐哈希。数据库不可用时返回 503。

| 方法 | 路径 | 说明 |
|------|------|------|
| `POST` | `/register` | 注册或校验设备凭证 |
| `GET` | `/snapshot` | 拉取偏好和近 14 日会话 |
| `PUT` | `/prefs` | 覆盖偏好 |
| `PUT` | `/sessions` | 按 `clientId` 写入会话 |
| `PUT` | `/snapshot` | 同时写入偏好和会话 |
| `DELETE` | `/sessions/:clientId` | 软删除一条会话 |
| `POST` | `/sessions/clear` | 清空该设备的云端会话 |
| `POST` | `/subscribe-intent` | 小程序订阅意图入队 |
| `POST` | `/mp-link` | 用 `wx.login` code 绑定 openid |

健康检查：`GET /api/status`。订阅消息派发：

```bash
npm run dispatch-subscribe
```

## 共享导出

```bash
npm run export-shared
```

该命令读取 `public/js/i18n/packs/*.js` 和 `shared-export/`，并同步到 Android、鸿蒙、iOS、微信小程序。网页端保留 13 种语言。Android、鸿蒙、小程序界面只启用 `zh-CN`、`zh-TW`、`en`；导出后请按根目录 README 收回到这三种语言。

Chrome 扩展不走此脚本，在扩展目录执行 `npm run sync`。

品牌图标：

```bash
npm run sync-icons
```

## 打包部署

`public/` 不打进二进制，须与产物放在同一级目录，并提供 `server.conf`。

```bash
npm run build:pkg
```

产物目标：`node24-linux-x64`、`node24-win-x64`、`node24-macos-arm64`。

`pkg` 首次打包会下载 Node 基座到 `~/.pkg-cache`。若下载失败，先确认可以访问 GitHub Releases，或把对应基座手工放入缓存后再重跑。

## 对外页面

公开页面语言为 `zh-CN`。修改对外文案时，同步对应 HTML、`public/site.json`、`public/llms.txt`、`public/site.webmanifest`、`public/sitemap.xml` 和 JSON-LD。站点源保持 `https://5min.chat`。

- 定名使用「如厕计时器」
- 说明使用书面语：端侧、倒计时、振动、提示音、系统通知
- 合规表述保持「仅供习惯提醒」，不作疗效或诊断宣称
- 下载页读取 `public/app/android-latest.json`、`public/app/chrome-latest.json`；鸿蒙客户端读取 `public/app/harmony-latest.json`

## 目录

```text
5min-web/
├── server.js
├── server.conf.example
├── package.json
├── bizjs/                 # 数据库、访客日志、云存储、微信
├── routes/                # /api/status、/api/v1/storage
├── public/                # 站点与计时前端
├── scripts/               # export-shared、订阅派发、字体子集
├── shared-export/         # 导出中间产物
├── test/
├── run.sh · start.sh · stop.sh
├── LICENSE · NOTICE
└── README.md
```

## 相关项目

- [Android](../5min-android-app)
- [HarmonyOS](../5min-harmony-app)
- [iOS](../5min-ios-app)
- [Chrome 扩展](../5min-chrome-extension)
- [微信小程序](../5min-mp)
- [仓库总览](../README.md)
