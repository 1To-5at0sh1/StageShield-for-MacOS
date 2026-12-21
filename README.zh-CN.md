# StageShield

[English](README.md) | 简体中文

**StageShield** 是一款轻量级（< 1 MB）、100% 原生 Swift 编写的 **macOS 13+** 菜单栏演示与隐私防护工具（支持 Apple Silicon 与 Intel，无 Electron）。一键即可为投屏、线上会议和现场演讲做好准备——避免私人聊天记录、通知弹窗、最近打开文件和副屏演讲稿被观众看到。

---

## ✨ 核心功能

- **控制中心风格菜单栏面板**：毛玻璃弹出面板，点开即可一键开关**演讲模式**、**扬声器静音**与**全局硬件麦克风闭麦**，并快速进入设置（按住 `⌥` 点击菜单栏盾牌图标可直接切换模式）。
- **多显示器作用范围（保护副屏演讲稿）**：既可以净化**所有屏幕**，也可以**只净化指定的演示屏幕**，让副屏或 iPad 随航上的讲稿、参考 PDF 和壁纸保持原样。
- **隐私应用防护（红绿胶囊开关）**：用直观的**绿色（放行）/ 红色（已封锁）**开关统一管理**所有**已封锁应用（微信、QQ、Telegram、WhatsApp、Discord、信息、FaceTime、邮件、照片、通讯录、备忘录、提醒事项、手记等），支持两种执行策略：
  - **彻底清洁**：演讲时静默退出已封锁应用，并拦截意外启动。
  - **保持后台运行**：不退出应用，一旦被误点立即重新隐藏（按住 `⌥` 点击可临时放行一次）。
- **纯净演讲程序坞（Dock）**：使用 `defaults export` 原子级备份日常 Dock，演讲时切换为仅含演示应用的纯净 Dock，退出或意外断电后自动恢复。
- **访达“最近使用”隐私防护**：将 `Recents` 访达窗口重定向到纯净演示目录，临时屏蔽打开/保存面板中的 `NSNavRecentPlaces` 最近位置记录，并可选自动收起访达侧边栏。
- **零权限原生音频控制与设备锁定**：基于原生 `CoreAudio`（无需申请吓人的“屏幕与系统音频录制”权限），支持菜单栏快速静音/闭麦、预设安全演示音量，并可锁定演讲专用输出/输入硬件，防止无扬声器的 HDMI 投影仪抢走声音。
- **专注模式 / 勿扰一键导入**：本地自动生成、签名（`shortcuts sign`）并导入 macOS 专注模式快捷指令，无需手动编写捷径。
- **自定义全局快捷键**：支持在独立标签页自由录制演讲模式、麦克风闭麦和扬声器静音的全局快捷键，并内置冲突检测。
- **自动跟随系统语言**：默认自动适配 macOS 系统语言（**简体中文**、**繁體中文**、**English**），也支持手动切换。

---

## 📦 下载与安装

1. 前往 [Releases](https://www.google.com/search?q=https%3A%2F%2Fgithub.com%2F1To-5at0sh1%2FStageShield-for-MacOS%2Freleases) 页面，下载最新的 **`StageShield-*-macOS-Universal.dmg`**（或 `.zip` / `.tar.gz`）。
2. 打开 `.dmg`，将 **StageShield.app** 拖入 **应用程序（Applications）**。
3. 由于安装包目前采用 ad-hoc 本地签名（未经 Apple 付费公证），首次打开时 macOS 可能会弹出安全提示。请**右键点击应用 → 打开**，或在终端执行一次：

```bash
xattr -cr /Applications/StageShield.app
```

---

## 🔄 关于自动检查更新（需要填路径吗？）

- **如果你是从 Releases 下载的安装包（`.dmg` / `.zip` / `.tar.gz`）**：云端打包时已经自动把仓库地址 `1To-5at0sh1/StageShield-for-MacOS` 写进了程序里，**什么都不用填**即可自动每 24 小时检测一次新版本（无任何遥测数据），也可以随时手动点击检查。
- **如果你是自己下载源码本地编译的**：如果设置里的更新仓库为空，在 **设置 → 常规** 中填入 `1To-5at0sh1/StageShield-for-MacOS`（或你自己 Fork 仓库的 `用户名/仓库名` / 完整 GitHub 链接）即可开启更新检测。

---

## 🚀 从源码本地编译（无需安装完整版 Xcode）

只需 macOS 自带的 **Command Line Tools**（`swiftc`），几秒钟即可完成编译安装：

```bash
bash build.sh --install
```

或者在访达中右键 **`一键编译安装.command`** 选择 **打开**。

如需在本地打包兼容 `arm64 + x86_64` 的 Universal `.dmg`、`.zip`、`.tar.gz` 及 `SHA256SUMS.txt`：

```bash
GITHUB_REPO=1To-5at0sh1/StageShield-for-MacOS bash build.sh --universal
bash scripts/package_release.sh
```

推送版本标签（例如 `v1.2.0`）后，GitHub Actions（`.github/workflows/release.yml`）会自动在云端完成编译并发布上述全部安装包。

---

## 📄 开源协议

本项目基于 [MIT License](https://www.google.com/search?q=LICENSE) 开源。