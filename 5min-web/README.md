# 5min-web · 如厕计时器

端侧倒计时工具的 **Web 服务**子项目（Node.js + Express + PostgreSQL，静态资源位于 `public/`）。运营方：MA HONG。官网：[https://5min.chat](https://5min.chat/)。源码仓库：[github.com/heanbian/5min](https://github.com/heanbian/5min)。

**定名**：如厕计时器。**官网**：https://5min.chat。建议单次如厕约 5 分钟内完成；使用手机易低估耗时。默认「如厕 · 5 分钟」，亦可切换分组场景或添加自定义场景；结束后以振动、提示音与系统通知提醒起身。

仅供习惯提醒。

## 功能

| 功能 | 说明 |
|------|------|
| 场景预设 | 分组场景：日常 / 烹饪 / 护肤 / 休息 / 学习 / 办公 / 班次 / 农事 / 家务 / 出行等候等；可按使用习惯推荐常用；主页支持分组筛选与搜索 |
| 自定义场景 | 本机添加常用计时场景（约 1–90 分钟） |
| 深链与快捷方式 | `?scene=` / `?start=1` / `?sec=` / `?lang=`；PWA manifest shortcuts（如厕 / 刷牙 / 方便面） |
| 首次隐私提示 | 首次进入需阅读并同意隐私政策与用户协议 |
| 安装与提醒引导 | Chromium 安装到主屏幕提示；结束后提醒向导（含主屏幕建议）；iOS 主屏幕持久化提示 |
| 今日与近 14 日 | 浏览器本机记录当日与近 14 日完成明细（`localStorage`）；主页展示今日统计与连续打卡；支持筛选、导出 CSV、分享小结 |
| 留存习惯 | 连续里程碑（3/7/14/30）、断签挽回提示、本周对比上周、每日回访提醒偏好、主页「今日一条」小知识 |
| 超时画像 | 近 7 日超时次数与累计超时时长（可关） |
| 结束后仪式 | 可选轻量三步引导起身 / 收尾（烹饪、护肤等有对应步骤） |
| 提醒方式 | 标准 / 安静 / 静默；结束提示音、振动、系统通知可分别设置 |
| 环境音 | 雨声 / 海浪声 / 钟声（Web Audio 程序化，无外部音源文件） |
| 计时控制 | 开始、暂停、重置；以绝对时间戳结算，减轻后台定时器节流导致的漂移 |
| 状态反馈 | 进行中（绿）→ 剩余不足 1 分钟（琥珀）→ 超时（红） |
| 到期提醒 | Vibration API（设备支持时）、Web Audio 提示音、Notification API（用户授权后） |
| 屏幕唤醒 | 计时过程中尝试申请 Screen Wake Lock |
| 轻量渐进式 Web 应用（PWA） | `public/site.webmanifest` + `public/sw.js` 预缓存计时壳；改壳资源后请 bump `CACHE` |
| 访客记录 | 服务端写入 PostgreSQL 表 `fivemin_visitor_log`（无管理页） |
| 云存储 API | 端侧可选：设备凭证绑定偏好与近 14 日会话（`/api/v1/storage`；数据存放于中国境内；可备份数据码） |
| 健康检查 | `GET /api/status` → `{ success, data }` |

## 技术栈

| 层 | 说明 |
|----|------|
| 服务端 | Node.js ≥ 24 · Express 5 · Helmet · `pg`；目录布局对齐 MA HONG [`tools`](https://github.com/heanbian) 类项目：`server.js` / `bizjs/` / `routes/` / `public/` |
| 前端 | `public/` 内 HTML5 + 原生 ES modules，无框架、无前端打包 |
| 数据 | Web 计时默认仍存浏览器本机；App 可选云端同步（中国境内）。PostgreSQL：访客日志 + 云存储表 |

多语言（`public/js/i18n/locales.js` + `packs/`）：联合国六种工作语文（简体/繁体中文、English、Français、Русский、Español、العربية），另含 Deutsch、བོད་ཡིག、日本語、한국어、Português、Bahasa Indonesia。右上角切换；优先 `?lang=`，其次 `localStorage`，再次浏览器语言。默认语言包预加载，其余按需动态加载。

字体：自托管 [Noto Sans SC](https://fonts.google.com/noto/specimen/Noto+Sans+SC)（[SIL OFL 1.1](https://scripts.sil.org/OFL)；站点文案子集）与 Plus Jakarta Sans。

## 目录结构

```
5min-web/
├── server.js                 # HTTP 入口（中间件、静态托管、页面路由、优雅退出）
├── server.conf.example       # 配置模板 → 复制为 server.conf（已 gitignore）
├── package.json              # npm scripts：dev / start / test / export-shared / build:pkg
├── bizjs/
│   ├── db.js                 # PostgreSQL 连接池（读 server.conf）
│   ├── paths.js              # 应用根 / public 路径解析（pkg 友好）
│   ├── visitor-log.js        # 访客 DDL、中间件、地理解析与限流
│   ├── cloud-storage.js      # 设备云存储 DDL / 鉴权 / 偏好与会话
│   ├── subscribe-intent.js   # 小程序订阅意图入队 / openid 绑定
│   └── wechat-mp.js          # code2session + 订阅消息发送
├── scripts/
│   └── dispatch-subscribe.mjs # cron：派发 pending 订阅意图
├── routes/
│   ├── public.js             # GET /api/status（含 storage / wechatMp）
│   └── storage.js            # /api/v1/storage/*
├── public/                   # 对外静态根（部署时与二进制同级，勿打进 ncc/pkg）
│   ├── index.html            # 计时主页
│   ├── donate.html           # 捐赠（故事、赞赏码、说明）
│   ├── css/donate.css        # 捐赠页样式
│   ├── knowledge.html        # 如厕小知识索引
│   ├── knowledge/            # 如厕小知识文章（中文静态页）
│   ├── about.html            # 关于
│   ├── faq.html              # 常见问题
│   ├── privacy.html          # 隐私政策
│   ├── terms.html            # 用户协议
│   ├── 404.html
│   ├── css/                  # fonts.css · app.css · about.css
│   ├── js/
│   │   ├── boot.js           # SW 注册 / file:// 提示
│   │   ├── app.js            # 计时主逻辑
│   │   ├── alert.js          # 到期声音 / 振动
│   │   ├── ambient.js        # 环境音
│   │   ├── stats.js          # 今日累计
│   │   └── i18n/             # locales.js 运行时 + packs/*.js 语言包
│   ├── fonts/ · img/
│   ├── app/android-latest.json
│   ├── app/chrome-latest.json
│   ├── download.html
│   ├── site.json             # 站点元数据、页面列表、faqs
│   ├── site.webmanifest · sw.js
│   ├── llms.txt · robots.txt · sitemap.xml
│   ├── img/og-share.png      # 1200×630 社交分享图
│   ├── .well-known/          # llms.txt stub · security.txt · applinking
│   └── favicon.ico
├── scripts/
│   ├── export-shared.mjs     # 导出场景 / 文案到 Android · 鸿蒙 · iOS · 小程序
│   ├── subset-fonts.py       # 按站点文案子集化 Noto Sans SC
│   └── raster-logo.js        # Web-only favicon 快刷（优先用仓库 scripts/sync_brand_assets.py）
├── shared-export/            # 导出中间产物（勿当长期编辑源）
├── test/                     # node --test 用例

├── run.sh                    # → npm run dev
├── start.sh / stop.sh        # 后台启停（fivemin.pid）
├── LICENSE · NOTICE
└── README.md
```

## 本地运行

```bash
cp -n server.conf.example server.conf   # 填写 DB_*、PORT（默认 3300）；生产须设 STORAGE_PEPPER
npm install
npm run dev                             # 或 ./run.sh → http://127.0.0.1:3300/
```

生产 / 后台：

```bash
npm start                 # 前台
node server.js -d         # 或 ./start.sh（写 fivemin.pid）
./stop.sh
```

测试 / 检查：

```bash
npm test                  # node --test（安全头 / 路径穿越 / 延迟与并发）
npm run lint              # ESLint flat config
```

打包（`public/` **不**打进包，须与二进制同级部署）：

```bash
npm run build:pkg
# 产物旁放置 public/ + server.conf
```

`pkg` 首次（或升级后）会从 GitHub Releases 拉取对应 Node 基座到 `~/.pkg-cache`。若出现 `Network error during fetch` / `Not able to build for 'linux' here`：

1. 确认网络可访问 `github.com/yao-pkg/pkg-fetch/releases`（或配置 `HTTPS_PROXY`），再重跑；
2. 或手工下载所需 `node-v*-{linux-x64,win-x64,macos-arm64}` 放到 `~/.pkg-cache/v3.6/`，文件名加前缀 `fetched-`；
3. 本仓库将 `@yao-pkg/pkg` 钉在可复用本地已缓存基座的版本，避免无网时被迫升到新的 Node patch。

## 配置说明

见 `server.conf.example`：

| 变量 | 含义 |
|------|------|
| `PORT` | 监听端口，默认 `3300` |
| `TRUST_PROXY` | 置于可信反代后设为 `1`；须由反代剥离/覆写伪造头 |
| `DB_*` | PostgreSQL 连接；启动时确保访客表与云存储表 |
| `STORAGE_PEPPER` | 设备 secret 哈希盐（生产务必更换） |
| `WECHAT_MP_APPID` / `WECHAT_MP_SECRET` | 小程序凭证（`/mp-link` + 订阅消息派发） |
| `WECHAT_MP_STATE` | 订阅消息跳转态，默认 `formal` |
| `VISITOR_GEO_ENABLED` | 访客地理解析（默认开；可关） |
| `FIVEMIN_ROOT` / `FIVEMIN_PUBLIC` | 覆盖应用根 / `public` 路径（打包部署用） |

无独立 migration 目录；表结构在进程监听后按需确保（与 `tools` 一致）。含 `fivemin_subscribe_intents`、`fivemin_mp_links`。

### 云存储 API（`/api/v1/storage`）

端侧在「我的 › 数据存储」选择云端后，用本机生成的 `deviceId`（UUID）+ `deviceSecret`（≥32 位 hex）注册并同步。服务端只存 secret 的 SHA-256（加 pepper）。云存储部署于中国境内。偏好字段与小程序对齐（含 `warnMinute`、`focusQuiet*`、回访 nudge）。DB 不可达时接口返回 503，进程内熔断；端侧亦缓存熔断窗口。

| 方法 | 路径 | 说明 |
|------|------|------|
| `POST` | `/register` | 注册或校验设备凭证 |
| `GET` | `/snapshot` | 拉取偏好 + 近 14 日会话 |
| `PUT` | `/prefs` | 覆盖偏好 |
| `PUT` | `/sessions` | 批量 upsert 会话（`clientId`） |
| `PUT` | `/snapshot` | 偏好与会话一并写入后返回快照 |
| `DELETE` | `/sessions/:clientId` | 软删除单条 |
| `POST` | `/sessions/clear` | 清空该设备云端会话 |
| `POST` | `/subscribe-intent` | 小程序订阅意图入队（需已注册设备） |
| `POST` | `/mp-link` | `wx.login` code → 绑定 openid |

鉴权头：`X-Device-Id`、`X-Device-Secret`。写操作按 IP 限流。响应形如 `{ success, data }` / `{ success: false, message }`。

订阅消息派发（运维）：配置微信凭证后执行 `node scripts/dispatch-subscribe.mjs`（cron）。`GET /api/status` 可查看 `storage.ready` / `wechatMp.configured`。

## 共享文案导出

```bash
npm run export-shared
# 等价：node scripts/export-shared.mjs
```

文案源：`public/js/i18n/packs/*.js`（由 `locales.js` 按需加载）。同步至 Android / HarmonyOS（鸿蒙） / iOS / 微信小程序 `shared/`。Chrome 扩展不走本脚本：在 `5min-chrome-extension` 内执行 `npm run sync`，从 `public/` 刷新计时壳与语言包。

## 术语与文案约定

- **定名**：`如厕计时器`；官网：`https://5min.chat`。
- **检索别名**（写入 `site.json` 的 `alternateName` / `keywords`、`llms.txt` 与首页 title/description，保持自然出现、勿堆砌口号）：`五分钟如厕计时器`、`如厕倒计时`、`如厕计时`、`如厕`、`计时器`、`Toilet Timer`、`5min`。
- 对外说明使用书面用语：端侧、倒计时、振动（勿用口语「震动」）、提示音、系统通知等；避免堆砌「无广告 / 无需注册」等口号。
- 界面状态优先「倒计时中 / 计时结束，请起身活动 / 重新开始」。
- 合规：仅供习惯提醒；不作疗效/诊断宣称；JSON-LD `applicationCategory` 使用 `UtilitiesApplication`。
- 修改对外文案时同步 `public/site.json`、对应 HTML、`llms.txt`、`site.webmanifest`、`sitemap.xml` 与 JSON-LD；`origin` 保持 `https://5min.chat`。

### GEO / SEO

面向搜索引擎与生成式引擎（LLM / AI 摘要）一并维护。公开 HTML 文档语言为 `zh-CN`；应用内多语言界面不等于多语言独立 URL，勿加无对应页面的 `hreflang` / `og:locale:alternate`。

**发现入口**

- `public/llms.txt`：面向模型的站点摘要（定名、关键事实、全部知识子页、FAQ 摘要、推荐引用句、合规边界）；须含定名、官网与「仅供习惯提醒」。
- `public/robots.txt`：`Allow` + `Sitemap` + `LLMs-Txt: https://5min.chat/llms.txt`。
- `public/.well-known/llms.txt`：发现桩，指向根路径完整 `llms.txt`。
- `public/.well-known/security.txt`：联系邮箱与隐私政策（RFC 9116）。
- 各索引页 `<head>`：`rel="alternate" type="text/plain" title="llms.txt"`（页脚导航不展示 llms.txt）。

**结构化数据与社交**

- 首页：`Organization` + `WebSite` + `WebApplication` + `WebPage`；`applicationCategory` 为 `UtilitiesApplication`；`alternateName` 含「Toilet Timer」「五分钟如厕计时器」。
- FAQ：`FAQPage`；可见文案须与 `site.json` 中 `faqs` 及 JSON-LD 一致（含绝对 URL）。
- 知识总览：`CollectionPage` + `BreadcrumbList` + `hasPart`。
- 知识子页：`Article`（含 `datePublished` / `dateModified` / `articleSection` / `image` / `mainEntityOfPage`）+ `WebPage` + `BreadcrumbList`。
- 下载页：补充 iOS / Android / HarmonyOS `MobileApplication` 与 Chrome 扩展 `SoftwareApplication`；`WebApplication.operatingSystem` 含 Chrome。
- 分享图：`public/img/og-share.png`（1200×630）；各页 `og:image` / `twitter:image` 与 `og:image:width|height`；`twitter:card` 为 `summary_large_image`。

**同步清单**

- `public/about.html` / `public/faq.html` 等：独立可读页；品牌回链首页，页脚互链齐全。
- 修改对外文案时同步：对应 HTML meta / JSON-LD、`site.json`、`llms.txt`、`site.webmanifest`、`sitemap.xml`（`lastmod`）与各页 `dateModified` / `inLanguage`。

## 关联项目

- Android：[`../5min-android-app`](../5min-android-app)（`applicationId`：`chat.fivemin.app`）
- HarmonyOS：[`../5min-harmony-app`](../5min-harmony-app)（`bundleName`：`chat.5min.app`）
- iOS：[`../5min-ios-app`](../5min-ios-app)（`PRODUCT_BUNDLE_IDENTIFIER`：`chat.5min.app`）
- Chrome 扩展：[`../5min-chrome-extension`](../5min-chrome-extension)
- 微信小程序：[`../5min-mp`](../5min-mp)
