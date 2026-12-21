# StageShield

English | [简体中文](README.zh-CN.md)

**StageShield** is a lightweight (< 1 MB), 100% native Swift menu-bar presentation & privacy shield for **macOS 13+** (Apple Silicon & Intel, zero Electron). It prepares your Mac for screen sharing, online meetings, and live stage presentations in a single click—keeping private chats, notifications, recent files, and secondary-screen speaker notes out of sight.

---

## ✨ Key Features

- **Control Center-Style Menu Bar Panel**: Frosted-glass popover with instant toggles for **Presentation Mode**, **Speaker Mute**, and **Global Hardware Mic Mute**, plus quick access to Settings. (`⌥`+click the menu-bar shield icon to toggle immediately.)
- **Multi-Monitor Scope (Speaker Notes Safe)**: Clean **All Displays**, or clean **only your selected presentation display** while leaving speaker scripts, reference PDFs, and wallpapers untouched on your secondary monitor or iPad Sidecar.
- **Private App Shield (Red / Green Pill Switches)**: Clearly manage which apps are **Allowed (green)** or **Blocked (red)** across **all** blocked apps (WeChat, QQ, Telegram, WhatsApp, Discord, Messages, FaceTime, Mail, Photos, Contacts, Notes, Reminders, Journal, etc.) with two strategies:
  - **Strict Clean**: Silently quits blocked apps and prevents accidental launches during presentations.
  - **Keep Running**: Keeps apps alive in the background and instantly re-hides them if clicked (`⌥`+click bypasses once).
- **Clean Presentation Dock**: Atomically backs up your everyday Dock (`defaults export`) and switches to a distraction-free Dock with only your presentation apps, restoring automatically on exit or after unexpected power loss.
- **Finder "Recents" Privacy Shield**: Redirects `Recents` Finder windows to a clean presentation folder, temporarily clears Open/Save dialog `NSNavRecentPlaces`, and optionally collapses the Finder sidebar.
- **Zero-Permission Hardware Audio & Device Lock**: Uses native `CoreAudio` (no Screen/System Audio Recording permission required) to toggle Speaker/Mic mute, set a safe preset presentation volume, and lock dedicated presentation output/input hardware so HDMI projectors without speakers won't hijack your audio.
- **One-Click Focus / Do Not Disturb Loader**: Locally generates, signs (`shortcuts sign`), and imports macOS Focus shortcuts—no manual Shortcuts authoring needed.
- **Custom Global Shortcuts**: Record your own keyboard shortcuts for Presentation Mode, Mic Mute, and Speaker Mute with built-in conflict detection.
- **Auto System Localization**: Follows macOS system language automatically (**English**, **简体中文**, **繁體中文**) with manual override.

---

## 📦 Download & Install

1. Open the [Releases](https://www.google.com/search?q=https%3A%2F%2Fgithub.com%2F1To-5at0sh1%2FStageShield-for-MacOS%2Freleases) page and download the latest **`StageShield-*-macOS-Universal.dmg`** (or `.zip` / `.tar.gz`).
2. Open the `.dmg` and drag **StageShield.app** into **Applications**.
3. Because StageShield is ad-hoc signed (not Apple-notarized), macOS may show an unidentified-developer warning on first launch. Either **Right-click → Open**, or run once in Terminal:

```bash
xattr -cr /Applications/StageShield.app
```

---

## 🔄 Automatic Updates (No Setup Required)

- **If you downloaded from Releases (`.dmg` / `.zip` / `.tar.gz`)**: The repository path `1To-5at0sh1/StageShield-for-MacOS` is already built into the app automatically. You **do not** need to fill in anything in Settings—StageShield checks GitHub Releases every 24 hours (zero telemetry) and lets you check manually anytime.
- **If you compiled from source locally**: If the update repository field is empty, simply paste `1To-5at0sh1/StageShield-for-MacOS` (or your own fork's `owner/repo` path / full GitHub URL) under **Settings → General**.

---

## 🚀 Build from Source (No Full Xcode Required)

StageShield compiles in a few seconds with only macOS **Command Line Tools** (`swiftc`):

```bash
bash build.sh --install
```

Or right-click **`一键编译安装.command`** in Finder and choose **Open**.

To build a Universal (`arm64` + `x86_64`) package with `.dmg`, `.zip`, `.tar.gz`, and `SHA256SUMS.txt` locally:

```bash
GITHUB_REPO=1To-5at0sh1/StageShield-for-MacOS bash build.sh --universal
bash scripts/package_release.sh
```

Pushing a version tag (e.g., `v1.2.0`) triggers GitHub Actions (`.github/workflows/release.yml`) to build and publish all release artifacts automatically.

---

## 📄 License

Released under the [MIT License](https://www.google.com/search?q=LICENSE).
