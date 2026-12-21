import Cocoa
import Carbon

// MARK: - 屏幕净化范围
enum ScreenScope: Codable, Equatable, Hashable {
    case allScreens
    case singleDisplay(displayID: UInt32, fallbackName: String)

    enum CodingKeys: String, CodingKey {
        case type, displayID, fallbackName
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let type = try container.decode(String.self, forKey: .type)
        if type == "single",
           let id = try container.decodeIfPresent(UInt32.self, forKey: .displayID) {
            let name = try container.decodeIfPresent(String.self, forKey: .fallbackName) ?? "Display"
            self = .singleDisplay(displayID: id, fallbackName: name)
        } else {
            self = .allScreens
        }
    }

    func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        switch self {
        case .allScreens:
            try container.encode("all", forKey: .type)
        case .singleDisplay(let id, let name):
            try container.encode("single", forKey: .type)
            try container.encode(id, forKey: .displayID)
            try container.encode(name, forKey: .fallbackName)
        }
    }
}

// MARK: - 私密封锁策略
enum BlockedAppMode: String, Codable, CaseIterable, Identifiable {
    case quitAndBlock = "quit_and_block"
    case keepAliveAndGuard = "keep_alive_guard"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .quitAndBlock:
            return L10n.tr(
                "硬核净场：静默退出 + 门神拦截",
                "硬核淨場：靜默結束 + 門神攔截",
                "Strict Clean: Silent Quit + Launch Guard"
            )
        case .keepAliveAndGuard:
            return L10n.tr(
                "后台保活：不退出应用，开启门神防误触锁",
                "背景保活：不結束應用，開啟門神防誤觸鎖",
                "Keep Running: Instant Activation Guard"
            )
        }
    }
}

// MARK: - 演示净场壁纸样式
enum WallpaperStyle: String, Codable, CaseIterable, Identifiable {
    case pureBlack = "pure_black"
    case deepCharcoal = "deep_charcoal"
    case midnightNavy = "midnight_navy"
    case customImage = "custom_image"

    var id: String { rawValue }

    var title: String {
        switch self {
        case .pureBlack:
            return L10n.tr("纯黑净场 (#000000)", "純黑淨場 (#000000)", "Pure Black (#000000)")
        case .deepCharcoal:
            return L10n.tr("深空暗灰 (#1C1C1E)", "深空暗灰 (#1C1C1E)", "Deep Charcoal (#1C1C1E)")
        case .midnightNavy:
            return L10n.tr("学术深蓝 (#0F172A)", "學術深藍 (#0F172A)", "Academic Midnight (#0F172A)")
        case .customImage:
            return L10n.tr("自定义壁纸图片…", "自訂桌布圖片…", "Custom Image…")
        }
    }
}

// MARK: - 自定义全局快捷键组合模型与键值翻译器
struct HotKeyCombo: Codable, Equatable, Hashable {
    var keyCode: UInt32
    var carbonModifiers: UInt32
    var isEnabled: Bool

    static let defaultPresentation = HotKeyCombo(
        keyCode: UInt32(kVK_ANSI_P),
        carbonModifiers: UInt32(cmdKey | shiftKey),
        isEnabled: true
    )

    static let defaultMicMute = HotKeyCombo(
        keyCode: UInt32(kVK_ANSI_M),
        carbonModifiers: UInt32(cmdKey | shiftKey),
        isEnabled: true
    )

    static let defaultSpeakerMute = HotKeyCombo(
        keyCode: UInt32(kVK_ANSI_K),
        carbonModifiers: UInt32(cmdKey | shiftKey),
        isEnabled: false
    )

    func conflicts(with other: HotKeyCombo) -> Bool {
        guard isEnabled && other.isEnabled else { return false }
        return keyCode == other.keyCode && carbonModifiers == other.carbonModifiers
    }

    var displayString: String {
        var text = ""
        if (carbonModifiers & UInt32(controlKey)) != 0 { text += "⌃" }
        if (carbonModifiers & UInt32(optionKey)) != 0 { text += "⌥" }
        if (carbonModifiers & UInt32(shiftKey)) != 0 { text += "⇧" }
        if (carbonModifiers & UInt32(cmdKey)) != 0 { text += "⌘" }
        text += KeyCodeTranslator.displayLabel(for: keyCode)
        return text
    }

    var menuEquivalent: (key: String, mask: NSEvent.ModifierFlags) {
        guard isEnabled else { return ("", []) }
        var mask: NSEvent.ModifierFlags = []
        if (carbonModifiers & UInt32(controlKey)) != 0 { mask.insert(.control) }
        if (carbonModifiers & UInt32(optionKey)) != 0 { mask.insert(.option) }
        if (carbonModifiers & UInt32(shiftKey)) != 0 { mask.insert(.shift) }
        if (carbonModifiers & UInt32(cmdKey)) != 0 { mask.insert(.command) }
        return (KeyCodeTranslator.menuKeyEquivalent(for: keyCode), mask)
    }
}

enum KeyCodeTranslator {
    static func carbonModifiers(from flags: NSEvent.ModifierFlags) -> UInt32 {
        var mods: UInt32 = 0
        if flags.contains(.command) { mods |= UInt32(cmdKey) }
        if flags.contains(.option) { mods |= UInt32(optionKey) }
        if flags.contains(.control) { mods |= UInt32(controlKey) }
        if flags.contains(.shift) { mods |= UInt32(shiftKey) }
        return mods
    }

    static func isFunctionKey(_ keyCode: UInt32) -> Bool {
        return functionKeyNumber(for: keyCode) != nil
    }

    static func functionKeyNumber(for keyCode: UInt32) -> Int? {
        switch Int(keyCode) {
        case kVK_F1: return 1
        case kVK_F2: return 2
        case kVK_F3: return 3
        case kVK_F4: return 4
        case kVK_F5: return 5
        case kVK_F6: return 6
        case kVK_F7: return 7
        case kVK_F8: return 8
        case kVK_F9: return 9
        case kVK_F10: return 10
        case kVK_F11: return 11
        case kVK_F12: return 12
        case kVK_F13: return 13
        case kVK_F14: return 14
        case kVK_F15: return 15
        case kVK_F16: return 16
        case kVK_F17: return 17
        case kVK_F18: return 18
        case kVK_F19: return 19
        default: return nil
        }
    }

    static func displayLabel(for keyCode: UInt32) -> String {
        if let fn = functionKeyNumber(for: keyCode) {
            return "F\(fn)"
        }
        switch Int(keyCode) {
        case kVK_ANSI_A: return "A"
        case kVK_ANSI_B: return "B"
        case kVK_ANSI_C: return "C"
        case kVK_ANSI_D: return "D"
        case kVK_ANSI_E: return "E"
        case kVK_ANSI_F: return "F"
        case kVK_ANSI_G: return "G"
        case kVK_ANSI_H: return "H"
        case kVK_ANSI_I: return "I"
        case kVK_ANSI_J: return "J"
        case kVK_ANSI_K: return "K"
        case kVK_ANSI_L: return "L"
        case kVK_ANSI_M: return "M"
        case kVK_ANSI_N: return "N"
        case kVK_ANSI_O: return "O"
        case kVK_ANSI_P: return "P"
        case kVK_ANSI_Q: return "Q"
        case kVK_ANSI_R: return "R"
        case kVK_ANSI_S: return "S"
        case kVK_ANSI_T: return "T"
        case kVK_ANSI_U: return "U"
        case kVK_ANSI_V: return "V"
        case kVK_ANSI_W: return "W"
        case kVK_ANSI_X: return "X"
        case kVK_ANSI_Y: return "Y"
        case kVK_ANSI_Z: return "Z"
        case kVK_ANSI_0: return "0"
        case kVK_ANSI_1: return "1"
        case kVK_ANSI_2: return "2"
        case kVK_ANSI_3: return "3"
        case kVK_ANSI_4: return "4"
        case kVK_ANSI_5: return "5"
        case kVK_ANSI_6: return "6"
        case kVK_ANSI_7: return "7"
        case kVK_ANSI_8: return "8"
        case kVK_ANSI_9: return "9"
        case kVK_ANSI_Minus: return "-"
        case kVK_ANSI_Equal: return "="
        case kVK_ANSI_LeftBracket: return "["
        case kVK_ANSI_RightBracket: return "]"
        case kVK_ANSI_Backslash: return "\\"
        case kVK_ANSI_Semicolon: return ";"
        case kVK_ANSI_Quote: return "'"
        case kVK_ANSI_Comma: return ","
        case kVK_ANSI_Period: return "."
        case kVK_ANSI_Slash: return "/"
        case kVK_ANSI_Grave: return "`"
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Tab: return "⇥"
        case kVK_LeftArrow: return "←"
        case kVK_RightArrow: return "→"
        case kVK_UpArrow: return "↑"
        case kVK_DownArrow: return "↓"
        default: return "Key\(keyCode)"
        }
    }

    static func menuKeyEquivalent(for keyCode: UInt32) -> String {
        if let fn = functionKeyNumber(for: keyCode),
           let scalar = UnicodeScalar(NSF1FunctionKey + fn - 1) {
            return String(Character(scalar))
        }
        switch Int(keyCode) {
        case kVK_Space: return " "
        case kVK_Return: return "\r"
        case kVK_Tab: return "\t"
        case kVK_LeftArrow: return String(Character(UnicodeScalar(NSLeftArrowFunctionKey)!))
        case kVK_RightArrow: return String(Character(UnicodeScalar(NSRightArrowFunctionKey)!))
        case kVK_UpArrow: return String(Character(UnicodeScalar(NSUpArrowFunctionKey)!))
        case kVK_DownArrow: return String(Character(UnicodeScalar(NSDownArrowFunctionKey)!))
        default:
            let label = displayLabel(for: keyCode)
            // 使用小写字母传入 NSMenuItem，避免 AppKit 自动隐式叠加 Shift 修饰符
            return label.count == 1 ? label.lowercased() : ""
        }
    }
}

// MARK: - 显示器、音频设备与已安装应用信息
struct DisplayInfo: Identifiable, Equatable, Hashable {
    let displayID: UInt32
    let name: String
    let isMain: Bool
    let resolutionText: String

    var id: UInt32 { displayID }

    var displayLabel: String {
        if isMain {
            let mainTag = L10n.tr("主屏", "主螢幕", "Main")
            return "\(name) (\(mainTag) · \(resolutionText))"
        }
        return "\(name) (\(resolutionText))"
    }
}

struct AudioDeviceInfo: Identifiable, Equatable, Hashable {
    let deviceID: UInt32
    let uid: String
    let name: String
    let isInput: Bool

    var id: String { uid }
}

struct InstalledAppInfo: Identifiable, Hashable {
    let bundleID: String
    let displayName: String
    let englishName: String
    let path: String

    var id: String { bundleID }

    func matches(query: String) -> Bool {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if trimmed.isEmpty { return true }
        return displayName.lowercased().contains(trimmed)
            || englishName.lowercased().contains(trimmed)
            || bundleID.lowercased().contains(trimmed)
    }
}

// MARK: - 用户持久化配置（带全字段向后兼容解码，升级版本绝不丢失旧设置）
struct AppSettings: Codable, Equatable {
    var appLanguage: AppLanguage = .system
    var screenScope: ScreenScope = .allScreens

    // 桌面、壁纸与现场安全防护
    var hideDesktopIcons: Bool = true
    var hideDesktopWidgets: Bool = true
    var changeWallpaper: Bool = true
    var wallpaperStyle: WallpaperStyle = .pureBlack
    var customWallpaperPath: String = ""
    var hideActiveApps: Bool = true
    var preventSleep: Bool = true
    var stashClipboard: Bool = true

    // 全新纯净 Dock 与放行应用
    var useCleanDock: Bool = true
    var clearDockFolders: Bool = true
    var freezeAutoHideDock: Bool = false
    var allowedDockBundleIDs: Set<String> = AppSettings.defaultAllowedBundleIDs

    // 私密应用封锁与防误触门神
    var enableBlockedAppsShield: Bool = true
    var blockedAppMode: BlockedAppMode = .quitAndBlock
    var reopenQuittedAppsOnExit: Bool = true
    var blockedBundleIDs: Set<String> = AppSettings.defaultBlockedBundleIDs

    // Finder「最近使用 (Recents)」防泄密
    var shieldFinderRecents: Bool = true
    var finderSafeFolderPath: String = AppSettings.defaultSafePresentationFolder
    var collapseFinderSidebar: Bool = false

    // 音频、专属设备锁定与安全音量
    var muteSpeakers: Bool = true
    var usePresetPresentationVolume: Bool = false
    var presetPresentationVolume: Int = 35
    var preferredOutputDeviceUID: String = ""
    var preferredInputDeviceUID: String = ""

    // 自定义全局快捷键
    var presentationHotKey: HotKeyCombo = .defaultPresentation
    var micMuteHotKey: HotKeyCombo = .defaultMicMute
    var speakerMuteHotKey: HotKeyCombo = .defaultSpeakerMute

    // 专注模式（免打扰）
    var enableFocusMode: Bool = true
    var focusOnShortcutName: String = "StageShield DND On"
    var focusOffShortcutName: String = "StageShield DND Off"

    // 自动检查更新
    var autoCheckUpdates: Bool = true
    var githubRepoSlug: String = ""
    var lastUpdateCheckTimestamp: Double = 0

    init() {}

    enum CodingKeys: String, CodingKey {
        case appLanguage, screenScope
        case hideDesktopIcons, hideDesktopWidgets, changeWallpaper, wallpaperStyle, customWallpaperPath
        case hideActiveApps, preventSleep, stashClipboard
        case useCleanDock, clearDockFolders, freezeAutoHideDock, allowedDockBundleIDs
        case enableBlockedAppsShield, blockedAppMode, reopenQuittedAppsOnExit, blockedBundleIDs
        case shieldFinderRecents, finderSafeFolderPath, collapseFinderSidebar
        case muteSpeakers, usePresetPresentationVolume, presetPresentationVolume
        case preferredOutputDeviceUID, preferredInputDeviceUID
        case presentationHotKey, micMuteHotKey, speakerMuteHotKey
        case enableGlobalPresentationShortcut, enableGlobalMicShortcut // 兼容 v1.0 旧布尔字段
        case enableFocusMode, focusOnShortcutName, focusOffShortcutName
        case autoCheckUpdates, githubRepoSlug, lastUpdateCheckTimestamp
    }

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = AppSettings()

        appLanguage = try c.decodeIfPresent(AppLanguage.self, forKey: .appLanguage) ?? d.appLanguage
        screenScope = try c.decodeIfPresent(ScreenScope.self, forKey: .screenScope) ?? d.screenScope

        hideDesktopIcons = try c.decodeIfPresent(Bool.self, forKey: .hideDesktopIcons) ?? d.hideDesktopIcons
        hideDesktopWidgets = try c.decodeIfPresent(Bool.self, forKey: .hideDesktopWidgets) ?? d.hideDesktopWidgets
        changeWallpaper = try c.decodeIfPresent(Bool.self, forKey: .changeWallpaper) ?? d.changeWallpaper
        wallpaperStyle = try c.decodeIfPresent(WallpaperStyle.self, forKey: .wallpaperStyle) ?? d.wallpaperStyle
        customWallpaperPath = try c.decodeIfPresent(String.self, forKey: .customWallpaperPath) ?? d.customWallpaperPath
        hideActiveApps = try c.decodeIfPresent(Bool.self, forKey: .hideActiveApps) ?? d.hideActiveApps
        preventSleep = try c.decodeIfPresent(Bool.self, forKey: .preventSleep) ?? d.preventSleep
        stashClipboard = try c.decodeIfPresent(Bool.self, forKey: .stashClipboard) ?? d.stashClipboard

        useCleanDock = try c.decodeIfPresent(Bool.self, forKey: .useCleanDock) ?? d.useCleanDock
        clearDockFolders = try c.decodeIfPresent(Bool.self, forKey: .clearDockFolders) ?? d.clearDockFolders
        freezeAutoHideDock = try c.decodeIfPresent(Bool.self, forKey: .freezeAutoHideDock) ?? d.freezeAutoHideDock
        allowedDockBundleIDs = try c.decodeIfPresent(Set<String>.self, forKey: .allowedDockBundleIDs) ?? d.allowedDockBundleIDs

        enableBlockedAppsShield = try c.decodeIfPresent(Bool.self, forKey: .enableBlockedAppsShield) ?? d.enableBlockedAppsShield
        blockedAppMode = try c.decodeIfPresent(BlockedAppMode.self, forKey: .blockedAppMode) ?? d.blockedAppMode
        reopenQuittedAppsOnExit = try c.decodeIfPresent(Bool.self, forKey: .reopenQuittedAppsOnExit) ?? d.reopenQuittedAppsOnExit
        blockedBundleIDs = try c.decodeIfPresent(Set<String>.self, forKey: .blockedBundleIDs) ?? d.blockedBundleIDs

        shieldFinderRecents = try c.decodeIfPresent(Bool.self, forKey: .shieldFinderRecents) ?? d.shieldFinderRecents
        finderSafeFolderPath = try c.decodeIfPresent(String.self, forKey: .finderSafeFolderPath) ?? d.finderSafeFolderPath
        collapseFinderSidebar = try c.decodeIfPresent(Bool.self, forKey: .collapseFinderSidebar) ?? d.collapseFinderSidebar

        muteSpeakers = try c.decodeIfPresent(Bool.self, forKey: .muteSpeakers) ?? d.muteSpeakers
        usePresetPresentationVolume = try c.decodeIfPresent(Bool.self, forKey: .usePresetPresentationVolume) ?? d.usePresetPresentationVolume
        presetPresentationVolume = try c.decodeIfPresent(Int.self, forKey: .presetPresentationVolume) ?? d.presetPresentationVolume
        preferredOutputDeviceUID = try c.decodeIfPresent(String.self, forKey: .preferredOutputDeviceUID) ?? d.preferredOutputDeviceUID
        preferredInputDeviceUID = try c.decodeIfPresent(String.self, forKey: .preferredInputDeviceUID) ?? d.preferredInputDeviceUID

        if let savedPresHK = try c.decodeIfPresent(HotKeyCombo.self, forKey: .presentationHotKey) {
            presentationHotKey = savedPresHK
        } else {
            var hk = HotKeyCombo.defaultPresentation
            if let legacyEnabled = try c.decodeIfPresent(Bool.self, forKey: .enableGlobalPresentationShortcut) {
                hk.isEnabled = legacyEnabled
            }
            presentationHotKey = hk
        }

        if let savedMicHK = try c.decodeIfPresent(HotKeyCombo.self, forKey: .micMuteHotKey) {
            micMuteHotKey = savedMicHK
        } else {
            var hk = HotKeyCombo.defaultMicMute
            if let legacyEnabled = try c.decodeIfPresent(Bool.self, forKey: .enableGlobalMicShortcut) {
                hk.isEnabled = legacyEnabled
            }
            micMuteHotKey = hk
        }

        speakerMuteHotKey = try c.decodeIfPresent(HotKeyCombo.self, forKey: .speakerMuteHotKey) ?? d.speakerMuteHotKey

        enableFocusMode = try c.decodeIfPresent(Bool.self, forKey: .enableFocusMode) ?? d.enableFocusMode
        focusOnShortcutName = try c.decodeIfPresent(String.self, forKey: .focusOnShortcutName) ?? d.focusOnShortcutName
        focusOffShortcutName = try c.decodeIfPresent(String.self, forKey: .focusOffShortcutName) ?? d.focusOffShortcutName

        autoCheckUpdates = try c.decodeIfPresent(Bool.self, forKey: .autoCheckUpdates) ?? d.autoCheckUpdates
        githubRepoSlug = try c.decodeIfPresent(String.self, forKey: .githubRepoSlug) ?? d.githubRepoSlug
        lastUpdateCheckTimestamp = try c.decodeIfPresent(Double.self, forKey: .lastUpdateCheckTimestamp) ?? 0
    }

    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(appLanguage, forKey: .appLanguage)
        try c.encode(screenScope, forKey: .screenScope)
        try c.encode(hideDesktopIcons, forKey: .hideDesktopIcons)
        try c.encode(hideDesktopWidgets, forKey: .hideDesktopWidgets)
        try c.encode(changeWallpaper, forKey: .changeWallpaper)
        try c.encode(wallpaperStyle, forKey: .wallpaperStyle)
        try c.encode(customWallpaperPath, forKey: .customWallpaperPath)
        try c.encode(hideActiveApps, forKey: .hideActiveApps)
        try c.encode(preventSleep, forKey: .preventSleep)
        try c.encode(stashClipboard, forKey: .stashClipboard)
        try c.encode(useCleanDock, forKey: .useCleanDock)
        try c.encode(clearDockFolders, forKey: .clearDockFolders)
        try c.encode(freezeAutoHideDock, forKey: .freezeAutoHideDock)
        try c.encode(allowedDockBundleIDs, forKey: .allowedDockBundleIDs)
        try c.encode(enableBlockedAppsShield, forKey: .enableBlockedAppsShield)
        try c.encode(blockedAppMode, forKey: .blockedAppMode)
        try c.encode(reopenQuittedAppsOnExit, forKey: .reopenQuittedAppsOnExit)
        try c.encode(blockedBundleIDs, forKey: .blockedBundleIDs)
        try c.encode(shieldFinderRecents, forKey: .shieldFinderRecents)
        try c.encode(finderSafeFolderPath, forKey: .finderSafeFolderPath)
        try c.encode(collapseFinderSidebar, forKey: .collapseFinderSidebar)
        try c.encode(muteSpeakers, forKey: .muteSpeakers)
        try c.encode(usePresetPresentationVolume, forKey: .usePresetPresentationVolume)
        try c.encode(presetPresentationVolume, forKey: .presetPresentationVolume)
        try c.encode(preferredOutputDeviceUID, forKey: .preferredOutputDeviceUID)
        try c.encode(preferredInputDeviceUID, forKey: .preferredInputDeviceUID)
        try c.encode(presentationHotKey, forKey: .presentationHotKey)
        try c.encode(micMuteHotKey, forKey: .micMuteHotKey)
        try c.encode(speakerMuteHotKey, forKey: .speakerMuteHotKey)
        try c.encode(enableFocusMode, forKey: .enableFocusMode)
        try c.encode(focusOnShortcutName, forKey: .focusOnShortcutName)
        try c.encode(focusOffShortcutName, forKey: .focusOffShortcutName)
        try c.encode(autoCheckUpdates, forKey: .autoCheckUpdates)
        try c.encode(githubRepoSlug, forKey: .githubRepoSlug)
        try c.encode(lastUpdateCheckTimestamp, forKey: .lastUpdateCheckTimestamp)
    }

    static let defaultAllowedBundleIDs: Set<String> = [
        "com.apple.iWork.Keynote",
        "com.microsoft.Powerpoint",
        "com.apple.Preview",
        "com.apple.Safari",
        "com.google.Chrome",
        "org.mozilla.firefox",
        "company.thebrowser.Browser",
        "us.zoom.xos",
        "com.tencent.meeting",
        "com.microsoft.teams2"
    ]

    static let defaultBlockedBundleIDs: Set<String> = [
        "com.tencent.xinWeChat",
        "com.tencent.qq",
        "ru.keepcoder.Telegram",
        "org.telegram.desktop",
        "net.whatsapp.WhatsApp",
        "com.hnc.Discord",
        "com.apple.MobileSMS",
        "com.apple.FaceTime",
        "com.apple.mail",
        "com.apple.Photos",
        "com.apple.AddressBook",
        "com.apple.Notes",
        "com.apple.reminders",
        "com.apple.journal"
    ]

    static var defaultSafePresentationFolder: String {
        let docs = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSHomeDirectory()).appendingPathComponent("Documents")
        return docs.appendingPathComponent("Presentation").path
    }
}

// MARK: - 崩溃安全恢复快照
struct SavedWallpaperOption: Codable {
    var imageScaling: Int?
    var allowClipping: Bool?
}

struct SessionSnapshot: Codable {
    var timestamp: Date = Date()

    var prevHideDesktopIcons: Bool?
    var prevHideWidgets: Bool?
    var prevStageHideWidgets: Bool?

    var savedWallpapersByDisplayID: [String: String] = [:]
    var savedWallpaperOptionsByDisplayID: [String: SavedWallpaperOption] = [:]

    var hiddenAppBundleIDs: [String] = []
    var quittedPrivateAppPaths: [String] = []

    var prevSpeakerMuted: Bool?
    var prevSpeakerVolume: Int?
    var prevOutputDeviceUID: String?
    var prevInputDeviceUID: String?
    var stashedClipboardString: String?

    var didBackupDock: Bool = false
    var prevFinderNewWindowTarget: String?
    var prevFinderNewWindowTargetPath: String?
    var prevFinderShowSidebar: Bool?
    var prevNavRecentPlaces: [String]?
    var didCollapseFinderSidebar: Bool = false

    var didTriggerFocusMode: Bool = false
    var focusOffShortcutName: String = "StageShield DND Off"
}

enum AppPaths {
    static var supportDir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        let dir = base.appendingPathComponent("StageShield", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static var legacySupportDir: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first!
        return base.appendingPathComponent("PliimNext", isDirectory: true)
    }

    static var wallpapersDir: URL {
        let dir = supportDir.appendingPathComponent("Wallpapers", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    static var settingsFile: URL {
        supportDir.appendingPathComponent("settings.json")
    }

    static var snapshotFile: URL {
        supportDir.appendingPathComponent("active_session_snapshot.json")
    }

    static var dockBackupFile: URL {
        supportDir.appendingPathComponent("dock_backup.plist")
    }
}
