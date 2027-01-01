# iOS 签名材料

本目录只保存说明和本地备忘模板。证书、描述文件和密钥放在 `material/`，该目录已被忽略。

## 建议做法

调试和日常打包优先使用自动签名：

1. 用 Xcode 打开 `FiveMin.xcodeproj`
2. 打开 Signing & Capabilities
3. 选择 Team，并勾选 Automatically manage signing

## 本地材料

需要手动签名或命令行上传时，将下列文件放入 `material/`：

| 文件 | 用途 |
|------|------|
| Distribution 证书 `.p12` | 手动签名 |
| Provisioning Profile `.mobileprovision` | 手动签名 |
| `AuthKey_*.p8` | App Store Connect API 上传 |

命令行导出 IPA 前，在工程根目录执行：

```bash
cp ExportOptions.plist.example ExportOptions.plist
```

把其中的 `YOUR_TEAM_ID` 换成 Team ID，然后运行 `./scripts/release.sh`。

`signing.properties.example` 只用于本地备忘。复制出的 `signing.properties` 不要提交。

## 不要提交

- `ExportOptions.plist`
- `signing.properties`
- `signing/material/` 中的证书、描述文件、API Key 和密码
