# StageShield — Native macOS Presentation & Privacy Shield

**StageShield** is a lightweight (< 1 MB), 100% native Swift menu-bar utility for macOS 13+ (Apple Silicon & Intel, zero Electron) that prepares your Mac for screen sharing, online meetings, and live stage presentations in a single click—without exposing private chats, notifications, recent files, or secondary-screen speaker notes.

---

## ✨ Key Features

- **Multi-Monitor Speaker-Notes Preservation**: Clean all screens globally, or clean **only your target presentation display** while leaving scripts, reference PDFs, and wallpapers on your secondary monitor or iPad Sidecar untouched.
- **Private App Shield (Red/Green Pill Switches)**: Block private apps (WeChat, QQ, Telegram, WhatsApp, Photos, Contacts, Notes, Reminders, Mail, Messages, etc.) via either **Silent Quit + Launch Guard** (zero Dock badges or sudden voice-call popups) or **Keep-Alive Activation Guard** (instantly re-hides accidental clicks; hold `⌥` to bypass).
- **Clean Presentation Dock**: Atomically backs up your everyday Dock (`defaults export`) and switches to a distraction-free Dock containing only your presentation apps, restoring automatically on exit or after unexpected power loss.
- **Finder "Recents" Privacy Shield**: Redirects new and open `Recents` Finder windows to a clean presentation folder, temporarily clears Open/Save dialog `NSNavRecentPlaces`, and optionally collapses the Finder sidebar.
- **Zero-Permission Hardware Audio & Device Lock**: Quick-toggle **Speaker Mute** and **Global Hardware Mic Mute (`⌘⇧M`)** right from the top menu bar, lock dedicated presentation speaker/microphone hardware (preventing HDMI projectors without speakers from hijacking audio), or set a safe preset presentation volume—all via native `CoreAudio` without asking for intrusive Screen/Audio Recording permissions.
- **One-Click Focus / Do Not Disturb Loader**: Locally generates, signs (`shortcuts sign`), and imports macOS Focus shortcuts without manual workflow authoring.
- **Auto System Localization**: Automatically follows macOS system language (**English**, **简体中文**, **繁體中文**) with an optional manual language override.

---

## 📦 Download & Install

1. Go to the **Releases** page and download the latest `StageShield-*-macOS-Universal.dmg` (or `.zip` / `.tar.gz`).
2. Open the `.dmg` and drag **StageShield.app** into **Applications**.
3. Because the binary is ad-hoc signed (not Apple-notarized yet), macOS may warn on first launch. Either **Right-click → Open**, or run once in Terminal:

```bash
xattr -cr /Applications/StageShield.app
```

---

## 🚀 Quick Build & Install (No Full Xcode Required)

StageShield compiles in ~3 seconds using only macOS **Command Line Tools** (`swiftc`):

```bash
bash build.sh --install
```

Or right-click **`一键编译安装.command`** in Finder and choose **Open**.

*(To build a Universal `arm64 + x86_64` binary and generate `.dmg`, `.zip`, `.tar.gz`, and `SHA256SUMS.txt` locally, run `bash build.sh --universal && bash scripts/package_release.sh`. Pushing a git tag like `v1.2.0` triggers GitHub Actions to build and publish them automatically.)*

## 📄 License

Released under the [MIT License](LICENSE).
