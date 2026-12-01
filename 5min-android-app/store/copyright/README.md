# 易版权 · 软件文档

## 补正要点（截图无合成）

审查意见曾指出第 5–7 页顶栏软件名有合成痕迹。处理方式：

1. App 顶栏改为原生显示 `brandTitle`（「如厕计时器」），场景名仅出现在场景选择条。
2. 使用调试包 + 模拟器真实截屏（`FIVEMIN_SCREENSHOT=idle|running|done`），**禁止**对顶栏文字做后期贴字。
3. 将真机/模拟器截图替换说明书第 5–7 页插图后重新提交。

## 目录

| 路径 | 说明 |
|------|------|
| `如厕计时器V1.0_软件文档_补正.pdf` | 当前待提交文档 |
| `如厕计时器V1.0_软件文档_补正.合成版备份.pdf` | 被打回的合成截图版（留档） |
| `screenshots_live/` | 模拟器真实截屏（无合成） |
| `screenshots_backup/` | 早期备份（顶栏为场景名「如厕」） |
| `preview/p5.png`… | 文档页预览 |

## 重新截屏

```bash
# 需已连接设备/模拟器
./scripts/capture_store_screenshots.sh
# 或按 copyright 流程手动：
# adb install -r app/build/outputs/apk/debug/*.apk
# adb shell am start -n chat.fivemin.app/.MainActivity --es FIVEMIN_SCREENSHOT idle
```
