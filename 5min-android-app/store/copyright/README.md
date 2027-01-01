# 软件文档补正材料

本目录保存「如厕计时器 V1.0」软件文档的补正稿和截图依据。

审查意见曾指出说明书第 5–7 页顶栏软件名有合成痕迹。补正要求是：顶栏使用应用原生显示的「如厕计时器」，截图来自调试包的真实界面，不对顶栏文字做后期贴字。

## 文件

| 路径 | 说明 |
|------|------|
| `如厕计时器V1.0_软件文档_补正.pdf` | 当前补正文档 |
| `如厕计时器V1.0_软件文档_补正.合成版备份.pdf` | 此前被退回的合成截图版，仅留档 |
| `screenshots_live/` | 当前使用的真实截屏 |
| `screenshots_backup/` | 早期截屏，顶栏仍显示场景名「如厕」 |
| `preview/` | 文档页预览，含第 5–7 页 |

## 重新截屏

截图只在调试包中生效。可用商店截图脚本，或手动指定界面状态：

```bash
./scripts/capture_store_screenshots.sh
```

```bash
adb install -r app/build/outputs/apk/debug/*.apk
adb shell am start -n chat.fivemin.app/.MainActivity --es FIVEMIN_SCREENSHOT idle
```

`FIVEMIN_SCREENSHOT` 可用 `idle`、`home`、`running`、`done`。替换说明书插图前，先确认顶栏显示「如厕计时器」，场景名只出现在场景选择区域。
