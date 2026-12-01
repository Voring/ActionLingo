# ActionLingo

短按系统截图，长按快速全屏翻译，点按浮窗在原文与译文之间切换。支持通过 URL Scheme 从快捷指令、其他 App 或分屏菜单直接唤起动作。

## 功能

- **短按**：触发系统原生截图。
- **长按**：截取当前完整屏幕，经图片翻译服务返回译文，以浮窗叠加显示。
- **点按译文浮窗**：在原始截图与翻译结果之间切换。
- **翻译服务**：百度翻译开放平台「图片翻译 API」，需在设置中填写 App ID 与 Secret Key。
- **语言方向**：源语言支持自动检测，目标语言可在中文、英语、日语、韩语等语种间选择。
- **隐私开关**：需手动同意后才会上传屏幕截图；截图不写入相册或本地缓存。

## URL Scheme

Scheme：`actionlingo://`

| 链接 | 动作 |
| --- | --- |
| `actionlingo://translate` | 截图并发起全屏翻译（`show` / `open` 同义） |
| `actionlingo://screenshot` | 触发系统截图 |
| `actionlingo://toggle` | 切换翻译浮窗显隐 |
| `actionlingo://hide` | 关闭翻译浮窗（`close` / `dismiss` 同义） |
| `actionlingo://settings` | 打开本插件设置（`prefs` / `preferences` 同义） |

也可通过 `prefs:root=ActionLingo` 或 `prefs:root=com.eason.yikeyprefs` 直接打开设置面板。

## 构建环境

- Runner：macOS 15（Intel）
- Theos：roothide 分支
- SDK：iOS 16.5（最低部署版本 iOS 16.0）
- 架构：arm64 / arm64e

本地打包：

```bash
./build.sh roothide
```

构建产物位于 `packages/`。GitHub Actions 在推送 `main` 或手动触发时自动构建 roothide 包，并上传为构件与 Release。

## 目录结构

```
ActionLingo/
├── Makefile                  # 聚合工程，定义架构与目标 SDK
├── control                   # 安装包元信息
├── build.sh                  # 本地 / CI 打包脚本
├── Tweak/                    # 注入 SpringBoard 的核心 dylib
│   ├── ATManager.m           # 截屏、翻译请求、浮窗管理
│   ├── ATOverlayController.m  # 翻译浮窗内容
│   ├── ATInsetLabel.m         # 带内边距标签
│   ├── ATHooks.m              # 硬件按钮接管
│   ├── Common/ATPreferences.* # 设置读写
│   └── URLScheme/             # URL Scheme 协议、处理与分发挂钩
└── Preferences/              # 设置面板 bundle
```
