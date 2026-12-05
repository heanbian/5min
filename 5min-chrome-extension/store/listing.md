# Chrome Web Store 上架文案与素材

运营方：学记宝。产品定名：**如厕计时器**。官网：https://5min.chat  
隐私政策：https://5min.chat/privacy.html  
用户协议：https://5min.chat/terms.html  
支持邮箱：5min-chat@heanbian.com

官方图片规范：https://developer.chrome.com/docs/webstore/images

## 基本信息

| 字段 | 建议填写 |
|------|----------|
| 名称 | 如厕计时器 |
| 英文名 | Toilet Timer (5min) |
| 类别 | Productivity |
| 语言 | 中文（简体）；界面另含多语言 |
| 官网 | https://5min.chat/ |

## 简短描述（≤132 字符）

如厕倒计时与习惯提醒。默认「如厕 · 5 分钟」，支持场景、近 14 日记录与结束提醒。仅供习惯提醒。

## 详细描述

如厕计时器是端侧倒计时与习惯提醒工具（官网 https://5min.chat）。

默认场景为「如厕 · 5 分钟」，也可选择刷牙、方便面等分组场景，或添加 1–90 分钟自定义场景。支持开始 / 暂停 / 重置；计时以绝对时间戳结算。结束后可通过提示音与系统通知提醒起身；侧边栏关闭时仍由系统闹钟触发提醒。

本机保存今日与近 14 日完成记录，可导出 CSV。可选开启云端同步（数据存放于中国境内，使用设备凭证，无需注册账号）。

仅供习惯提醒，不构成医疗、诊断或疗效建议。

## 图形资产清单

| 资产 | 尺寸 | 路径 | 必填 |
|------|------|------|------|
| 扩展图标（随包） | 128×128 | `icons/icon-128.png` | 是 |
| 截图 | **1280×800**（或 640×400）×1–5 | `store/artwork/screenshots/` | 是（≥1） |
| 小宣传图 | 440×280 | `store/artwork/creative/promo-small-440x280.png` | 建议 |
| Marquee | 1400×560 | `store/artwork/creative/promo-marquee-1400x560.png` | 可选 |

截图细则：[`artwork/screenshots/README.txt`](./artwork/screenshots/README.txt)  
创意图细则：[`artwork/creative/README.txt`](./artwork/creative/README.txt)

### 截图拍摄（扩展内置 `?shot=`）

```text
chrome-extension://<ID>/index.html?shot=idle
chrome-extension://<ID>/index.html?shot=running
chrome-extension://<ID>/index.html?shot=warn
chrome-extension://<ID>/index.html?shot=records
chrome-extension://<ID>/index.html?shot=settings
```

侧栏截屏后合成 1280×800：

```bash
python3 scripts/compose-store-shot.py \
  --panel /tmp/panel.png \
  --out store/artwork/screenshots/01_idle_start.png
```

## 权限正当理由（提交表单）

- **Notifications**：计时结束与「剩余约 1 分钟」提醒。
- **Alarms**：侧栏未打开时，仍在计划时刻唤醒提醒。
- **Offscreen documents**：侧栏关闭时播放本地生成的提示音（无远程音源）。
- **Storage**：保存进行中的计时会话摘要，供后台闹钟调度。
- **Optional host permission（5min.chat storage API）**：仅当用户开启云端同步 / 恢复数据码时再请求。

不请求浏览历史、不读取其它网站页面、不注入内容脚本。

## 隐私实践

- 默认：计时与记录保存在本机。
- 可选云端：用户主动开启；设备凭证；数据位于中国境内。
- 无广告 SDK、无追踪像素、不出售个人数据。
- 详细条款：https://5min.chat/privacy.html

## 单用途声明

本扩展唯一用途：提供习惯倒计时与到期提醒（如厕及其他日常场景）。不含购物、挖矿、无关新标签页替换等功能。
