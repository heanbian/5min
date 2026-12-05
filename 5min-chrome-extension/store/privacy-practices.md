# Chrome Web Store · Privacy practices（提交表单对照）

隐私政策 URL（必填，须可公网访问）：

```text
https://5min.chat/privacy.html
```

政策适用范围已含 **Chrome 扩展**。与本扩展行为不一致时，以本页披露 + 线上政策为准并及时同步。

## Single purpose（单一用途）

**中文：** 提供端侧习惯倒计时与到期提醒（默认如厕 · 5 分钟及其他日常场景）。

**English:** Provide an on-device habit countdown timer with finish alerts (default toilet · 5 minutes and other daily scenes).

## Remote code

选择：**No, I am not using remote code.**

说明：全部可执行逻辑打包在扩展内；不加载远程脚本 / WASM。云端接口仅在用户开启同步时传输 JSON 数据。

## Permission justifications（逐项粘贴）

| Permission | Justification (EN) | 说明（中文） |
|------------|--------------------|--------------|
| `alarms` | Schedule timer finish and optional 1-minute warning when the side panel is closed. | 侧栏关闭时，在计划时刻触发结束 / 剩 1 分钟提醒。 |
| `notifications` | Show system notifications when a countdown finishes or approaches the last minute. | 计时结束或接近最后一分钟时展示系统通知。 |
| `offscreen` | Play a short, locally generated finish / warning tone when the side panel is closed. | 侧栏关闭时播放本机生成的提示音（无远程音源）。 |
| `sidePanel` | Host the timer UI in Chrome’s side panel. | 在侧边栏展示计时主界面。 |
| `storage` | Persist in-progress timer session metadata for the service worker to schedule alarms. | 保存进行中的计时会话摘要，供 service worker 调度闹钟。 |

### Optional host permission

| Origin | Justification (EN) | 说明（中文） |
|--------|--------------------|--------------|
| `https://5min.chat/api/v1/storage/*` | Optional cloud backup of preferences and 14-day sessions after the user enables sync or restores a recovery code. Requested only then; revoked when sync is turned off. | 用户开启云端同步或恢复数据码时，备份偏好与近 14 日会话；关闭同步后撤销权限。 |

**不申请：** `tabs`、`<all_urls>`、`webRequest`、`scripting`、内容脚本、浏览历史。

## Data use disclosure（勾选建议）

默认本机存储；**未开启云端时不向服务器上传计时明细**。

若表单要求勾选「会收集的数据」：

- 开启可选云端同步后：可勾选 **User activity**（计时会话字段：时间、时长、场景标识等）及为实现同步所需的 **设备凭证标识**（本机生成的 device id；服务端仅存 secret 哈希）。
- 不要勾选：健康信息、财务、位置、网页浏览历史、个人通信内容、身份验证账号密码等。

认证勾选（按实际合规）：

- Not sold to third parties  
- Not used / transferred for purposes unrelated to the item’s single purpose  
- Not used / transferred for creditworthiness or lending  

（以开发者控制台当前文案为准逐条确认。）

## What we do / don’t

| 做 | 不做 |
|----|------|
| 本机保存计时与近 14 日记录 | 不售卖用户数据 |
| 可选云端同步（中国境内） | 不注入网页、不读取其它站点 |
| 系统通知 / 本机提示音 | 不加载远程可执行代码 |
| 卸载后引导至官网 FAQ | 无广告 SDK / 无追踪像素 |

支持邮箱：`5min-chat@heanbian.com`
