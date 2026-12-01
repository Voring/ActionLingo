# ActionLingo

在**原版 YiKey.dylib 的截屏与翻译逻辑保持不动**的前提下，支持用 `actionlingo://translate` 从快捷指令、其他 App 或分屏菜单直接触发全屏翻译。

## 结构

- `layout/.../YiKey.dylib`：原版插件本体（截屏、翻译请求、浮窗），不做改动。
- `layout/.../YiKeyPrefs.bundle`：原版设置面板。
- `Tweak/ActionLingoScheme.dylib`：注入 SpringBoard 的 URL 钩子，运行时通过 `ATManager` 调原版 `beginFullScreenTranslation`。纯钩子，不附带认领 App。

## URL Scheme

| 链接 | 动作 |
| --- | --- |
| `actionlingo://translate` | 截图并发起全屏翻译 |

## 诊断

钩子安装与拦截会写日志：`/var/mobile/Documents/ActionLingoHook.log`。
- 无日志文件：scheme dylib 未被注入。
- 有“已加载”但无“拦截到”：挂钩后端或入口未覆盖。
- 有“拦截到”但提示 ATManager 未找到：原版注入/单例取值问题。

## 构建

```bash
./build.sh roothide
```

产物在 `packages/`。
