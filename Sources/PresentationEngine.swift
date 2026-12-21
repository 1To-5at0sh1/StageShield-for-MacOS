import Cocoa
import Combine
import ServiceManagement

enum RecordableHotKeyTarget: String, Equatable {
    case presentation
    case micMute
    case speakerMute
}

final class SettingsUIState: ObservableObject {
    @Published var selectedTab: Int = 0
    @Published var loginErrorMessage: String? = nil
    @Published var ruleModeTab: Int = 0
    @Published var searchText: String = ""
    @Published var isImportingShortcuts: Bool = false
    @Published var shortcutImportMessage: String? = nil

    // 底部静默详情说明栏（鼠标滑过某行设置时平滑展示详细原理，无任何问号气泡干扰）
    @Published var hoveredInspectorText: String? = nil

    // 快捷键录制状态
    @Published var recordingTarget: RecordableHotKeyTarget? = nil
    @Published var hotKeyNoticeMessage: String? = nil

    // 更新检查状态
    @Published var isCheckingUpdate: Bool = false
    @Published var updateStatusMessage: String? = nil
    @Published var availableReleaseURL: URL? = nil
    @Published var availableVersionTag: String? = nil

    func updateHoverNote(_ note: String, isHovering: Bool) {
        if isHovering {
            hoveredInspectorText = note
        } else if hoveredInspectorText == note {
            hoveredInspectorText = nil
        }
    }
}

final class PresentationEngine: ObservableObject {
    static let shared = PresentationEngine()

    let uiState = SettingsUIState()

    @Published private(set) var isPresenting: Bool = false
    @Published private(set) var isSpeakerMuted: Bool = false
    @Published private(set) var isMicMuted: Bool = false
    @Published private(set) var connectedDisplays: [DisplayInfo] = []
    @Published private(set) var outputAudioDevices: [AudioDeviceInfo] = []
    @Published private(set) var inputAudioDevices: [AudioDeviceInfo] = []
    @Published private(set) var installedApps: [InstalledAppInfo] = []
    @Published private(set) var focusStatus: (onReady: Bool, offReady: Bool) = (false, false)

    @Published var settings: AppSettings {
        didSet {
            L10n.configuredLanguage = settings.appLanguage
            saveSettings()
            applyLiveUpdatesIfNeeded(from: oldValue, to: settings)
        }
    }

    var onStateChangedForMenuBar: (() -> Void)?

    private var activeSnapshot = SessionSnapshot()
    private var caffeinateProcess: Process?
    private var shortcutPollTimer: Timer?

    private init() {
        let fm = FileManager.default
        let legacySettings = AppPaths.legacySupportDir.appendingPathComponent("settings.json")
        if !fm.fileExists(atPath: AppPaths.settingsFile.path),
           fm.fileExists(atPath: legacySettings.path) {
            try? fm.copyItem(at: legacySettings, to: AppPaths.settingsFile)
        }

        if let data = try? Data(contentsOf: AppPaths.settingsFile),
           var decoded = try? JSONDecoder().decode(AppSettings.self, from: data) {
            if decoded.focusOnShortcutName == "Pliim DND On" {
                let oldCheck = FocusModeController.checkShortcutsStatus(
                    onName: decoded.focusOnShortcutName,
                    offName: decoded.focusOffShortcutName
                )
                if !oldCheck.onReady && !oldCheck.offReady {
                    decoded.focusOnShortcutName = "StageShield DND On"
                    decoded.focusOffShortcutName = "StageShield DND Off"
                }
            }
            self.settings = decoded
        } else {
            self.settings = AppSettings()
        }
        L10n.configuredLanguage = self.settings.appLanguage
        saveSettings()

        recoverFromCrashIfNeeded()

        refreshDisplays()
        refreshAudioDevicesAndStates()
        refreshFocusShortcutsStatus()
        configureHotKeys()
        scanInstalledAppsAsync()
        performAutoUpdateCheckIfDue()

        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleScreenParametersChanged),
            name: NSApplication.didChangeScreenParametersNotification,
            object: nil
        )
        NotificationCenter.default.addObserver(
            self,
            selector: #selector(handleSystemLocaleChanged),
            name: NSLocale.currentLocaleDidChangeNotification,
            object: nil
        )
    }

    private func saveSettings() {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        if let data = try? encoder.encode(settings) {
            try? data.write(to: AppPaths.settingsFile, options: .atomic)
        }
    }

    private func saveSnapshot() {
        if let data = try? JSONEncoder().encode(activeSnapshot) {
            try? data.write(to: AppPaths.snapshotFile, options: .atomic)
        }
    }

    private func clearSnapshotFile() {
        try? FileManager.default.removeItem(at: AppPaths.snapshotFile)
    }

    private func recoverFromCrashIfNeeded() {
        let hasSnapshot = FileManager.default.fileExists(atPath: AppPaths.snapshotFile.path)
        let hasDockBackup = FileManager.default.fileExists(atPath: AppPaths.dockBackupFile.path)
        guard hasSnapshot || hasDockBackup else { return }

        if let data = try? Data(contentsOf: AppPaths.snapshotFile),
           let crashedSnapshot = try? JSONDecoder().decode(SessionSnapshot.self, from: data) {
            DesktopCleanController.restore(from: crashedSnapshot)
            WallpaperController.restore(from: crashedSnapshot)
            FinderPrivacyController.restore(from: crashedSnapshot)
            if let prevOutUID = crashedSnapshot.prevOutputDeviceUID {
                AudioController.shared.setDefaultDevice(uid: prevOutUID, isInput: false)
            }
            if let prevInUID = crashedSnapshot.prevInputDeviceUID {
                AudioController.shared.setDefaultDevice(uid: prevInUID, isInput: true)
            }
            if let prevVol = crashedSnapshot.prevSpeakerVolume {
                AudioController.shared.setSpeakerVolume(prevVol)
            }
            if let prevMuted = crashedSnapshot.prevSpeakerMuted {
                AudioController.shared.setSpeakerMuted(prevMuted)
            }
            if let stashed = crashedSnapshot.stashedClipboardString {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(stashed, forType: .string)
            }
            if crashedSnapshot.didTriggerFocusMode {
                _ = FocusModeController.setFocus(
                    enabled: false,
                    onName: settings.focusOnShortcutName,
                    offName: crashedSnapshot.focusOffShortcutName
                )
            }
        }
        DockController.restoreDockIfBackedUp()
        clearSnapshotFile()
    }

    @objc private func handleScreenParametersChanged() {
        refreshDisplays()
        refreshAudioDevicesAndStates()
        onStateChangedForMenuBar?()
    }

    @objc private func handleSystemLocaleChanged() {
        objectWillChange.send()
        scanInstalledAppsAsync()
        onStateChangedForMenuBar?()
    }

    func refreshDisplays() {
        connectedDisplays = DisplayInspector.currentDisplays()
    }

    func refreshAudioDevicesAndStates() {
        outputAudioDevices = AudioController.shared.listAudioDevices(isInput: false)
        inputAudioDevices = AudioController.shared.listAudioDevices(isInput: true)
        isSpeakerMuted = AudioController.shared.isSpeakerMuted()
        isMicMuted = AudioController.shared.isMicMuted()
    }

    func refreshFocusShortcutsStatus() {
        let onName = settings.focusOnShortcutName
        let offName = settings.focusOffShortcutName
        DispatchQueue.global(qos: .utility).async { [weak self] in
            let status = FocusModeController.checkShortcutsStatus(onName: onName, offName: offName)
            DispatchQueue.main.async {
                self?.focusStatus = status
            }
        }
    }

    // MARK: - 自动与手动更新检查
    private func performAutoUpdateCheckIfDue() {
        guard settings.autoCheckUpdates else { return }
        let now = Date().timeIntervalSince1970
        guard now - settings.lastUpdateCheckTimestamp > 86400 else { return }
        checkForUpdates(isUserInitiated: false)
    }

    func checkForUpdates(isUserInitiated: Bool) {
        if isUserInitiated {
            uiState.isCheckingUpdate = true
            uiState.updateStatusMessage = L10n.tr("正在连接 GitHub 检查最新版本…", "正在連線 GitHub 檢查最新版本…", "Checking GitHub for updates…")
        }

        UpdateChecker.check(repoSlug: settings.githubRepoSlug) { [weak self] outcome in
            guard let self = self else { return }
            self.uiState.isCheckingUpdate = false
            self.settings.lastUpdateCheckTimestamp = Date().timeIntervalSince1970

            switch outcome {
            case .upToDate(let ver):
                self.uiState.availableReleaseURL = nil
                self.uiState.availableVersionTag = nil
                if isUserInitiated {
                    self.uiState.updateStatusMessage = L10n.tr(
                        "✅ 当前已是最新版本 (v\(ver))",
                        "✅ 目前已是最新版本 (v\(ver))",
                        "✅ StageShield is up to date (v\(ver))"
                    )
                }
            case .updateAvailable(_, let latest, let url, _):
                self.uiState.availableReleaseURL = url
                self.uiState.availableVersionTag = latest
                self.uiState.updateStatusMessage = L10n.tr(
                    "🎉 发现新版本 v\(latest)！点击右侧按钮即可前往下载。",
                    "🎉 發現新版本 v\(latest)！點擊右側按鈕即可前往下載。",
                    "🎉 New version v\(latest) is available!"
                )
            case .repoNotConfigured(let ver):
                self.uiState.availableReleaseURL = nil
                self.uiState.availableVersionTag = nil
                if isUserInitiated {
                    self.uiState.updateStatusMessage = L10n.tr(
                        "当前版本 v\(ver)。将项目发布至 GitHub 后，在上方填入「用户名/StageShield」即可启用在线版本检测。",
                        "目前版本 v\(ver)。將專案發佈至 GitHub 後，在上方填入「使用者名稱/StageShield」即可啟用線上版本檢測。",
                        "Current version v\(ver). Enter your 'owner/StageShield' GitHub repository above after publishing to check releases."
                    )
                }
            case .failed(let msg):
                if isUserInitiated {
                    self.uiState.updateStatusMessage = L10n.tr(
                        "检查更新失败：\(msg)",
                        "檢查更新失敗：\(msg)",
                        "Update check failed: \(msg)"
                    )
                }
            }
        }
    }

    // MARK: - 自定义全局快捷键录制与绑定
    func beginRecordingHotKey(for target: RecordableHotKeyTarget) {
        uiState.recordingTarget = target
        uiState.hotKeyNoticeMessage = L10n.tr(
            "请直接按下你想绑定的新快捷键组合（需含 ⌘ / ⌥ / ⌃ 修饰键，或按 F1–F19；按 Esc 取消）…",
            "請直接按下你想綁定的新快捷鍵組合（需含 ⌘ / ⌥ / ⌃ 修飾鍵，或按 F1–F19；按 Esc 取消）…",
            "Press your desired shortcut combination (include ⌘ / ⌥ / ⌃ or F1–F19; press Esc to cancel)…"
        )

        HotKeyManager.shared.startRecording(
            onCaptured: { [weak self] keyCode, carbonMods in
                guard let self = self else { return }
                self.applyCapturedHotKey(target: target, keyCode: keyCode, carbonMods: carbonMods)
            },
            onCancelled: { [weak self] in
                self?.cancelRecordingHotKey()
            },
            onNeedModifier: { [weak self] in
                self?.uiState.hotKeyNoticeMessage = L10n.tr(
                    "⚠️ 普通字母或数字需配合 ⌘、⌥ 或 ⌃ 修饰键使用（按 Esc 取消录制）",
                    "⚠️ 普通字母或數字需配合 ⌘、⌥ 或 ⌃ 修飾鍵使用（按 Esc 取消錄製）",
                    "⚠️ Regular keys must include ⌘, ⌥, or ⌃ (press Esc to cancel)"
                )
            }
        )
    }

    func cancelRecordingHotKey() {
        uiState.recordingTarget = nil
        uiState.hotKeyNoticeMessage = nil
        HotKeyManager.shared.stopRecording(reRegisterWith: (
            settings.presentationHotKey,
            settings.micMuteHotKey,
            settings.speakerMuteHotKey
        ))
    }

    private func applyCapturedHotKey(target: RecordableHotKeyTarget, keyCode: UInt32, carbonMods: UInt32) {
        let candidate = HotKeyCombo(keyCode: keyCode, carbonModifiers: carbonMods, isEnabled: true)

        let conflictExists: Bool = {
            switch target {
            case .presentation:
                return candidate.conflicts(with: settings.micMuteHotKey) || candidate.conflicts(with: settings.speakerMuteHotKey)
            case .micMute:
                return candidate.conflicts(with: settings.presentationHotKey) || candidate.conflicts(with: settings.speakerMuteHotKey)
            case .speakerMute:
                return candidate.conflicts(with: settings.presentationHotKey) || candidate.conflicts(with: settings.micMuteHotKey)
            }
        }()

        if conflictExists {
            uiState.hotKeyNoticeMessage = L10n.tr(
                "⚠️ \(candidate.displayString) 已绑定给其他功能，请换一个组合键（按 Esc 取消）",
                "⚠️ \(candidate.displayString) 已綁定給其他功能，請換一個組合鍵（按 Esc 取消）",
                "⚠️ \(candidate.displayString) is already assigned to another action (press Esc to cancel)"
            )
            return
        }

        uiState.recordingTarget = nil
        HotKeyManager.shared.stopRecording(reRegisterWith: nil)

        switch target {
        case .presentation:
            settings.presentationHotKey = candidate
        case .micMute:
            settings.micMuteHotKey = candidate
        case .speakerMute:
            settings.speakerMuteHotKey = candidate
        }

        configureHotKeys()
        onStateChangedForMenuBar?()
        uiState.hotKeyNoticeMessage = L10n.tr(
            "✅ 已成功绑定快捷键：\(candidate.displayString)",
            "✅ 已成功綁定快捷鍵：\(candidate.displayString)",
            "✅ Shortcut updated to \(candidate.displayString)"
        )
    }

    func resetAllHotKeysToDefault() {
        cancelRecordingHotKey()
        settings.presentationHotKey = .defaultPresentation
        settings.micMuteHotKey = .defaultMicMute
        settings.speakerMuteHotKey = .defaultSpeakerMute
        configureHotKeys()
        onStateChangedForMenuBar?()
        uiState.hotKeyNoticeMessage = L10n.tr(
            "已恢复默认快捷键配置",
            "已恢復預設快捷鍵設定",
            "Restored default keyboard shortcuts"
        )
    }

    // MARK: - 一键自动生成并加载免打扰快捷指令文件
    func oneClickInstallFocusShortcuts() {
        shortcutPollTimer?.invalidate()
        uiState.isImportingShortcuts = true
        uiState.shortcutImportMessage = L10n.tr(
            "正在本地生成并签名快捷指令文件，请在弹出的窗口中点击「添加快捷指令」…",
            "正在本機產生並簽署捷徑檔案，請在彈出視窗點擊「加入捷徑」…",
            "Generating & signing Shortcut file locally — please click 'Add Shortcut' in the popup…"
        )

        let onName = settings.focusOnShortcutName
        let offName = settings.focusOffShortcutName

        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            guard let self = self else { return }
            let initial = FocusModeController.checkShortcutsStatus(onName: onName, offName: offName)
            DispatchQueue.main.async {
                self.focusStatus = initial
            }

            if initial.onReady && initial.offReady {
                DispatchQueue.main.async {
                    self.uiState.isImportingShortcuts = false
                    self.uiState.shortcutImportMessage = L10n.tr(
                        "✅ 免打扰开启与关闭快捷指令均已就绪！",
                        "✅ 勿擾開啟與關閉捷徑均已就緒！",
                        "✅ Both Focus ON & OFF shortcuts are already installed!"
                    )
                }
                return
            }

            let firstIsOn = !initial.onReady
            let firstName = firstIsOn ? onName : offName
            if let err = FocusModeController.generateSignAndOpenShortcut(name: firstName, enableDND: firstIsOn) {
                DispatchQueue.main.async {
                    self.uiState.isImportingShortcuts = false
                    self.uiState.shortcutImportMessage = err
                }
                return
            }

            DispatchQueue.main.async {
                var openedSecond = !firstIsOn
                var elapsed = 0
                self.shortcutPollTimer = Timer.scheduledTimer(withTimeInterval: 1.0, repeats: true) { [weak self] timer in
                    guard let self = self else {
                        timer.invalidate()
                        return
                    }
                    elapsed += 1
                    if elapsed > 60 {
                        timer.invalidate()
                        self.uiState.isImportingShortcuts = false
                        return
                    }

                    DispatchQueue.global(qos: .utility).async {
                        let st = FocusModeController.checkShortcutsStatus(onName: onName, offName: offName)
                        DispatchQueue.main.async {
                            self.focusStatus = st
                            if st.onReady && st.offReady {
                                timer.invalidate()
                                self.uiState.isImportingShortcuts = false
                                self.uiState.shortcutImportMessage = L10n.tr(
                                    "✅ 两个免打扰快捷指令已全部自动导入成功！",
                                    "✅ 兩個勿擾捷徑已全部自動匯入成功！",
                                    "✅ Both Focus shortcuts imported and ready!"
                                )
                                AudioController.shared.presentToast(
                                    title: L10n.tr("免打扰快捷指令已就绪", "勿擾捷徑已就緒", "Focus Shortcuts Ready"),
                                    symbolName: "checkmark.circle.fill",
                                    tint: .systemGreen
                                )
                            } else if st.onReady && !st.offReady && !openedSecond {
                                openedSecond = true
                                self.uiState.shortcutImportMessage = L10n.tr(
                                    "已检测到开启指令！正在自动弹出第二个「关闭勿扰」指令，请再点一次「添加快捷指令」…",
                                    "已偵測到開啟捷徑！正在自動彈出第二個「關閉勿擾」捷徑，請再點一次「加入捷徑」…",
                                    "ON shortcut added! Opening OFF shortcut now — click 'Add Shortcut' one more time…"
                                )
                                DispatchQueue.global(qos: .userInitiated).asyncAfter(deadline: .now() + 0.5) {
                                    if let err2 = FocusModeController.generateSignAndOpenShortcut(name: offName, enableDND: false) {
                                        DispatchQueue.main.async {
                                            timer.invalidate()
                                            self.uiState.isImportingShortcuts = false
                                            self.uiState.shortcutImportMessage = err2
                                        }
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    func scanInstalledAppsAsync() {
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let dirs = [
                "/Applications",
                "/System/Applications",
                "/System/Applications/Utilities",
                (NSHomeDirectory() as NSString).appendingPathComponent("Applications")
            ]

            let fm = FileManager.default
            var byBundleID: [String: InstalledAppInfo] = [:]
            let selfBundleID = Bundle.main.bundleIdentifier ?? "com.stageshield.app"

            for dir in dirs {
                guard let enumerator = fm.enumerator(
                    at: URL(fileURLWithPath: dir),
                    includingPropertiesForKeys: [.isDirectoryKey],
                    options: [.skipsHiddenFiles, .skipsPackageDescendants]
                ) else { continue }

                for case let url as URL in enumerator {
                    guard url.pathExtension.lowercased() == "app" else { continue }
                    guard let bundle = Bundle(url: url),
                          let bundleID = bundle.bundleIdentifier,
                          bundleID != selfBundleID,
                          bundleID != "com.pliimnext.app",
                          bundleID != "com.apple.finder" else {
                        continue
                    }

                    if byBundleID[bundleID] != nil { continue }

                    var localized = fm.displayName(atPath: url.path)
                    if localized.lowercased().hasSuffix(".app") {
                        localized = String(localized.dropLast(4))
                    }
                    let english = url.deletingPathExtension().lastPathComponent
                    byBundleID[bundleID] = InstalledAppInfo(
                        bundleID: bundleID,
                        displayName: localized,
                        englishName: english,
                        path: url.path
                    )
                }
            }

            let sorted = byBundleID.values.sorted {
                $0.displayName.localizedStandardCompare($1.displayName) == .orderedAscending
            }
            DispatchQueue.main.async {
                self?.installedApps = sorted
            }
        }
    }

    func blockAllApps() {
        settings.blockedBundleIDs = Set(installedApps.map(\.bundleID))
    }

    func unblockAllApps() {
        settings.blockedBundleIDs.removeAll()
    }

    func resetDefaultBlockedApps() {
        settings.blockedBundleIDs = AppSettings.defaultBlockedBundleIDs
    }

    func allowAllDockApps() {
        settings.allowedDockBundleIDs = Set(installedApps.map(\.bundleID))
    }

    func clearAllDockApps() {
        settings.allowedDockBundleIDs.removeAll()
    }

    func resetDefaultAllowedDockApps() {
        settings.allowedDockBundleIDs = AppSettings.defaultAllowedBundleIDs
    }

    var isLaunchAtLoginEnabled: Bool {
        SMAppService.mainApp.status == .enabled
    }

    func setLaunchAtLogin(_ enabled: Bool) -> String? {
        do {
            if enabled {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
            objectWillChange.send()
            return nil
        } catch {
            return L10n.tr(
                "请先将 StageShield.app 放入「应用程序 (/Applications)」目录后再开启开机自启（\(error.localizedDescription)）",
                "請先將 StageShield.app 放入「應用程式 (/Applications)」目錄後再開啟開機自啟（\(error.localizedDescription)）",
                "Please move StageShield.app to /Applications before enabling Launch at Login (\(error.localizedDescription))"
            )
        }
    }

    private func configureHotKeys() {
        HotKeyManager.shared.onTogglePresentation = { [weak self] in
            self?.togglePresentationMode()
        }
        HotKeyManager.shared.onToggleMicMute = { [weak self] in
            self?.toggleMicMute()
        }
        HotKeyManager.shared.onToggleSpeakerMute = { [weak self] in
            self?.toggleSpeakerMute()
        }
        HotKeyManager.shared.updateRegistrations(
            presentation: settings.presentationHotKey,
            micMute: settings.micMuteHotKey,
            speakerMute: settings.speakerMuteHotKey
        )
    }

    func toggleSpeakerMute() {
        let next = !AudioController.shared.isSpeakerMuted()
        AudioController.shared.setSpeakerMuted(next, showHUD: true)
        isSpeakerMuted = next
        onStateChangedForMenuBar?()
    }

    func toggleMicMute() {
        let next = !AudioController.shared.isMicMuted()
        AudioController.shared.setMicMuted(next, showHUD: true)
        isMicMuted = next
        onStateChangedForMenuBar?()
    }

    func togglePresentationMode() {
        if isPresenting {
            deactivatePresentationMode()
        } else {
            activatePresentationMode()
        }
    }

    func activatePresentationMode() {
        guard !isPresenting else { return }
        var snap = SessionSnapshot()
        let selfBundleID = Bundle.main.bundleIdentifier ?? "com.stageshield.app"

        snap.prevHideDesktopIcons = ShellRunner.readDefaultsBool(domain: "com.apple.WindowManager", key: "StandardHideDesktopIcons")
        snap.prevHideWidgets = ShellRunner.readDefaultsBool(domain: "com.apple.WindowManager", key: "StandardHideWidgets")
        snap.prevStageHideWidgets = ShellRunner.readDefaultsBool(domain: "com.apple.WindowManager", key: "StageManagerHideWidgets")
        DesktopCleanController.apply(
            hideIcons: settings.hideDesktopIcons,
            hideWidgets: settings.hideDesktopWidgets
        )

        if settings.changeWallpaper {
            let targetScreens = DisplayInspector.resolveTargetScreens(for: settings.screenScope)
            WallpaperController.captureAndApply(
                screens: targetScreens,
                style: settings.wallpaperStyle,
                customPath: settings.customWallpaperPath,
                into: &snap
            )
        }

        if settings.enableBlockedAppsShield {
            if settings.blockedAppMode == .quitAndBlock {
                for app in NSWorkspace.shared.runningApplications {
                    guard let bid = app.bundleIdentifier,
                          bid != selfBundleID,
                          bid != "com.apple.finder",
                          settings.blockedBundleIDs.contains(bid) else { continue }
                    if let bundleURL = app.bundleURL {
                        snap.quittedPrivateAppPaths.append(bundleURL.path)
                    }
                    app.terminate()
                }
            } else {
                for app in NSWorkspace.shared.runningApplications {
                    guard let bid = app.bundleIdentifier,
                          bid != selfBundleID,
                          bid != "com.apple.finder",
                          settings.blockedBundleIDs.contains(bid),
                          !app.isHidden else { continue }
                    snap.hiddenAppBundleIDs.append(bid)
                    app.hide()
                }
            }
            PrivacyAppGuard.shared.blockedBundleIDs = settings.blockedBundleIDs
            PrivacyAppGuard.shared.mode = settings.blockedAppMode
            PrivacyAppGuard.shared.isActive = true
        }

        if settings.hideActiveApps {
            hideClutterApps(scope: settings.screenScope, into: &snap)
        }

        if settings.useCleanDock {
            DockController.applyCleanDock(
                allowedBundleIDs: settings.allowedDockBundleIDs,
                clearFolders: settings.clearDockFolders,
                freezeAutoHide: settings.freezeAutoHideDock,
                into: &snap
            )
        }

        if settings.shieldFinderRecents {
            FinderPrivacyController.apply(
                safeFolderPath: settings.finderSafeFolderPath,
                collapseSidebar: settings.collapseFinderSidebar,
                into: &snap
            )
        }

        if !settings.preferredOutputDeviceUID.isEmpty {
            snap.prevOutputDeviceUID = AudioController.shared.currentDefaultDeviceUID(isInput: false)
            AudioController.shared.setDefaultDevice(uid: settings.preferredOutputDeviceUID, isInput: false)
        }
        if !settings.preferredInputDeviceUID.isEmpty {
            snap.prevInputDeviceUID = AudioController.shared.currentDefaultDeviceUID(isInput: true)
            AudioController.shared.setDefaultDevice(uid: settings.preferredInputDeviceUID, isInput: true)
        }

        snap.prevSpeakerMuted = AudioController.shared.isSpeakerMuted()
        snap.prevSpeakerVolume = AudioController.shared.currentSpeakerVolume()

        if settings.muteSpeakers {
            AudioController.shared.setSpeakerMuted(true)
            isSpeakerMuted = true
        } else if settings.usePresetPresentationVolume {
            AudioController.shared.setSpeakerMuted(false)
            AudioController.shared.setSpeakerVolume(settings.presetPresentationVolume)
            isSpeakerMuted = false
        }

        if settings.stashClipboard {
            if let currentClip = NSPasteboard.general.string(forType: .string), !currentClip.isEmpty {
                snap.stashedClipboardString = currentClip
            }
            NSPasteboard.general.clearContents()
        }

        updateSleepAssertion(active: settings.preventSleep)

        if settings.enableFocusMode {
            snap.focusOffShortcutName = settings.focusOffShortcutName
            snap.didTriggerFocusMode = FocusModeController.setFocus(
                enabled: true,
                onName: settings.focusOnShortcutName,
                offName: settings.focusOffShortcutName
            )
        }

        activeSnapshot = snap
        saveSnapshot()
        isPresenting = true
        onStateChangedForMenuBar?()
    }

    func deactivatePresentationMode() {
        guard isPresenting else { return }
        let snap = activeSnapshot

        PrivacyAppGuard.shared.isActive = false
        updateSleepAssertion(active: false)

        DesktopCleanController.restore(from: snap)
        WallpaperController.restore(from: snap)

        if snap.didBackupDock {
            DockController.restoreDockIfBackedUp()
        }

        FinderPrivacyController.restore(from: snap)

        let hiddenSet = Set(snap.hiddenAppBundleIDs)
        for app in NSWorkspace.shared.runningApplications {
            if let bid = app.bundleIdentifier, hiddenSet.contains(bid) {
                app.unhide()
            }
        }

        if settings.reopenQuittedAppsOnExit && !snap.quittedPrivateAppPaths.isEmpty {
            let config = NSWorkspace.OpenConfiguration()
            config.activates = false
            config.hides = true
            for path in snap.quittedPrivateAppPaths {
                let url = URL(fileURLWithPath: path)
                if FileManager.default.fileExists(atPath: url.path) {
                    NSWorkspace.shared.openApplication(at: url, configuration: config, completionHandler: nil)
                }
            }
        }

        if let prevOutUID = snap.prevOutputDeviceUID {
            AudioController.shared.setDefaultDevice(uid: prevOutUID, isInput: false)
        }
        if let prevInUID = snap.prevInputDeviceUID {
            AudioController.shared.setDefaultDevice(uid: prevInUID, isInput: true)
        }
        if let prevVol = snap.prevSpeakerVolume {
            AudioController.shared.setSpeakerVolume(prevVol)
        }
        if let prevMuted = snap.prevSpeakerMuted {
            AudioController.shared.setSpeakerMuted(prevMuted)
            isSpeakerMuted = prevMuted
        }

        if let stashed = snap.stashedClipboardString {
            NSPasteboard.general.clearContents()
            NSPasteboard.general.setString(stashed, forType: .string)
        }

        if snap.didTriggerFocusMode {
            _ = FocusModeController.setFocus(
                enabled: false,
                onName: settings.focusOnShortcutName,
                offName: snap.focusOffShortcutName
            )
        }

        activeSnapshot = SessionSnapshot()
        clearSnapshotFile()
        isPresenting = false
        onStateChangedForMenuBar?()
    }

    private func hideClutterApps(scope: ScreenScope, into snapshot: inout SessionSnapshot) {
        let selfBundleID = Bundle.main.bundleIdentifier ?? "com.stageshield.app"
        let pidsFilter: Set<pid_t>?
        switch scope {
        case .allScreens:
            pidsFilter = nil
        case .singleDisplay(let targetID, _):
            let resolved = DisplayInspector.resolveTargetScreens(for: scope)
            let resolvedID = resolved.first.flatMap { DisplayInspector.screenDisplayID($0) } ?? targetID
            pidsFilter = DisplayInspector.pidsWithWindows(on: resolvedID)
        }

        for app in NSWorkspace.shared.runningApplications {
            guard app.activationPolicy == .regular,
                  !app.isHidden,
                  let bid = app.bundleIdentifier,
                  bid != selfBundleID,
                  bid != "com.apple.finder",
                  !settings.allowedDockBundleIDs.contains(bid) else {
                continue
            }

            if let targetPIDs = pidsFilter, !targetPIDs.contains(app.processIdentifier) {
                continue
            }

            if app.hide() {
                snapshot.hiddenAppBundleIDs.append(bid)
            }
        }
    }

    private func updateSleepAssertion(active: Bool) {
        if active {
            guard caffeinateProcess == nil else { return }
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: "/usr/bin/caffeinate")
            proc.arguments = ["-d", "-i", "-w", "\(ProcessInfo.processInfo.processIdentifier)"]
            try? proc.run()
            caffeinateProcess = proc
        } else {
            if let proc = caffeinateProcess, proc.isRunning {
                proc.terminate()
            }
            caffeinateProcess = nil
        }
    }

    private func applyLiveUpdatesIfNeeded(from old: AppSettings, to current: AppSettings) {
        if old.appLanguage != current.appLanguage {
            onStateChangedForMenuBar?()
        }

        if old.presentationHotKey != current.presentationHotKey
            || old.micMuteHotKey != current.micMuteHotKey
            || old.speakerMuteHotKey != current.speakerMuteHotKey {
            configureHotKeys()
            onStateChangedForMenuBar?()
        }

        if old.screenScope != current.screenScope {
            onStateChangedForMenuBar?()
        }

        guard isPresenting else { return }

        if old.hideDesktopIcons != current.hideDesktopIcons || old.hideDesktopWidgets != current.hideDesktopWidgets {
            DesktopCleanController.apply(hideIcons: current.hideDesktopIcons, hideWidgets: current.hideDesktopWidgets)
        }

        if old.muteSpeakers != current.muteSpeakers {
            AudioController.shared.setSpeakerMuted(current.muteSpeakers)
            isSpeakerMuted = current.muteSpeakers
            onStateChangedForMenuBar?()
        }

        if !current.muteSpeakers && current.usePresetPresentationVolume
            && (old.usePresetPresentationVolume != current.usePresetPresentationVolume
                || old.presetPresentationVolume != current.presetPresentationVolume) {
            AudioController.shared.setSpeakerVolume(current.presetPresentationVolume)
        }

        if old.preferredOutputDeviceUID != current.preferredOutputDeviceUID && !current.preferredOutputDeviceUID.isEmpty {
            if activeSnapshot.prevOutputDeviceUID == nil {
                activeSnapshot.prevOutputDeviceUID = AudioController.shared.currentDefaultDeviceUID(isInput: false)
            }
            AudioController.shared.setDefaultDevice(uid: current.preferredOutputDeviceUID, isInput: false)
            saveSnapshot()
        }

        if old.preferredInputDeviceUID != current.preferredInputDeviceUID && !current.preferredInputDeviceUID.isEmpty {
            if activeSnapshot.prevInputDeviceUID == nil {
                activeSnapshot.prevInputDeviceUID = AudioController.shared.currentDefaultDeviceUID(isInput: true)
            }
            AudioController.shared.setDefaultDevice(uid: current.preferredInputDeviceUID, isInput: true)
            saveSnapshot()
        }

        if old.preventSleep != current.preventSleep {
            updateSleepAssertion(active: current.preventSleep)
        }

        if old.changeWallpaper != current.changeWallpaper
            || old.wallpaperStyle != current.wallpaperStyle
            || old.customWallpaperPath != current.customWallpaperPath
            || old.screenScope != current.screenScope {
            WallpaperController.restore(from: activeSnapshot)
            if current.changeWallpaper {
                let targetScreens = DisplayInspector.resolveTargetScreens(for: current.screenScope)
                WallpaperController.captureAndApply(
                    screens: targetScreens,
                    style: current.wallpaperStyle,
                    customPath: current.customWallpaperPath,
                    into: &activeSnapshot
                )
            }
            saveSnapshot()
        }

        if old.enableBlockedAppsShield != current.enableBlockedAppsShield
            || old.blockedAppMode != current.blockedAppMode
            || old.blockedBundleIDs != current.blockedBundleIDs {
            PrivacyAppGuard.shared.isActive = current.enableBlockedAppsShield
            PrivacyAppGuard.shared.mode = current.blockedAppMode
            PrivacyAppGuard.shared.blockedBundleIDs = current.blockedBundleIDs
        }
    }
}
