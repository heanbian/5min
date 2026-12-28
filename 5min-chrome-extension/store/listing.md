# Chrome Web Store 上架文案与素材

运营方：MA HONG · 产品定名：**如厕计时器**  
官网：https://5min.chat  
隐私政策：https://5min.chat/privacy.html  
用户协议：https://5min.chat/terms.html  
支持：5min-chat@heanbian.com  

图片规范：https://developer.chrome.com/docs/webstore/images  
隐私表单对照：[`privacy-practices.md`](./privacy-practices.md)

## 基本信息

| 字段 | 填写 |
|------|------|
| 名称 | 如厕计时器（须与 `manifest` / `_locales` 一致） |
| 英文名 | Toilet Timer (5min) |
| 类别 | Productivity |
| 语言 | 简体中文、繁体中文、English |
| 官网 | https://5min.chat/ |
| 版本 | 见 `manifest.json` → `version` |

## 简短描述（≤132 字符）

**zh：** 端侧习惯倒计时。默认「如厕 · 5 分钟」，支持场景、近 14 日记录与结束提醒。仅供习惯提醒。

**en：** On-device habit countdown. Default toilet · 5 min, with scenes, 14-day history, and finish alerts. Habit reminder only.

## 详细描述

如厕计时器是端侧倒计时与习惯提醒工具（官网 https://5min.chat）。

默认「如厕 · 5 分钟」，亦可选择分组场景或添加 1–90 分钟自定义场景。支持开始 / 暂停 / 重置；以绝对时间戳结算。结束后可通过提示音与系统通知提醒起身；侧边栏关闭时仍由系统闹钟触发提醒。

本机保存今日与近 14 日完成记录，可导出 CSV。可选开启云端同步（中国境内，设备凭证，无需注册账号）。

仅供习惯提醒，不构成医疗、诊断或疗效建议。

**English (optional locale listing):**  
Toilet Timer is an on-device countdown habit reminder (https://5min.chat). Default “Toilet · 5 min”, with grouped/custom scenes, pause/reset, finish tone + notifications, and alarms when the side panel is closed. History stays on-device by default; optional China-hosted cloud sync uses device credentials. Habit reminder only — not medical advice.

## 图形资产

| 资产 | 尺寸 | 路径 | 必填 |
|------|------|------|------|
| 包内图标 | 16/32/48/128 | `icons/` | 是 |
| 截图 | **1280×800**（或 640×400）×1–5 | `store/artwork/screenshots/` | 是（≥1） |
| 小宣传图 | 440×280 | `store/artwork/creative/` | 建议 |
| Marquee | 1400×560 | `store/artwork/creative/` | 可选 |

截图 / 创意图细则见同目录 `artwork/*/README.txt`。

截图态：`chrome-extension://<ID>/index.html?shot=idle|running|warn|records|settings`

## 提交前自检

- [ ] Manifest V3；无远程可执行代码；无混淆
- [ ] 权限均为最小集；optional host 仅云同步
- [ ] 隐私政策 URL 可打开，且写明 Chrome 扩展
- [ ] Privacy practices 与 `privacy-practices.md` 一致
- [ ] 截图为真实 UI、1280×800、无医疗宣称
- [ ] `npm run verify && npm run package` 通过

## 许可与用户协议

- 扩展源码 / 安装包：Apache License 2.0（随包 `LICENSE` + `NOTICE`）
- 字体：SIL OFL 1.1（`fonts/OFL*.txt`，见 `NOTICE`）
- 最终用户《用户协议》/《隐私政策》：https://5min.chat/terms.html · https://5min.chat/privacy.html

## 单用途声明

本扩展唯一用途：习惯倒计时与到期提醒。不含新标签页劫持、广告注入、挖矿或无关浏览增强。
