import Cocoa
import CoreAudio
import CoreGraphics
import Carbon

// MARK: - 安全命令行调用器
enum ShellRunner {
    @discardableResult
    static func run(_ executable: String, _ arguments: [String]) -> (code: Int32, out: String, err: String) {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: executable)
        process.arguments = arguments

        let outPipe = Pipe()
        let errPipe = Pipe()
        process.standardOutput = outPipe
        process.standardError = errPipe

        do {
            try process.run()
            process.waitUntilExit()
            let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
            let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
            return (
                process.terminationStatus,
                String(data: outData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? "",
                String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            )
        } catch {
            return (-1, "", error.localizedDescription)
        }
    }

    static func runAsync(_ executable: String, _ arguments: [String]) {
        DispatchQueue.global(qos: .userInitiated).async {
            _ = run(executable, arguments)
        }
    }

    static func readDefaultsBool(domain: String, key: String) -> Bool? {
        let res = run("/usr/bin/defaults", ["read", domain, key])
        guard res.code == 0 else { return nil }
        let val = res.out.lowercased()
        if val == "1" || val == "true" || val == "yes" { return true }
        if val == "0" || val == "false" || val == "no" { return false }
        return nil
    }

    static func readDefaultsString(domain: String, key: String) -> String? {
        let res = run("/usr/bin/defaults", ["read", domain, key])
        return res.code == 0 ? res.out : nil
    }
}

// MARK: - 多显示器与屏幕窗口坐标检测器
enum DisplayInspector {
    static func screenDisplayID(_ screen: NSScreen) -> UInt32? {
        guard let num = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? NSNumber else {
            return nil
        }
        return num.uint32Value
    }

    static func currentDisplays() -> [DisplayInfo] {
        let mainID = CGMainDisplayID()
        return NSScreen.screens.compactMap { screen in
            guard let id = screenDisplayID(screen) else { return nil }
            let size = screen.frame.size
            let res = "\(Int(size.width))×\(Int(size.height))"
            return DisplayInfo(
                displayID: id,
                name: screen.localizedName,
                isMain: id == mainID,
                resolutionText: res
            )
        }
    }

    static func resolveTargetScreens(for scope: ScreenScope) -> [NSScreen] {
        switch scope {
        case .allScreens:
            return NSScreen.screens
        case .singleDisplay(let targetID, _):
            let matched = NSScreen.screens.filter { screenDisplayID($0) == targetID }
            if !matched.isEmpty { return matched }
            let mainID = CGMainDisplayID()
            let mainMatched = NSScreen.screens.filter { screenDisplayID($0) == mainID }
            return mainMatched.isEmpty ? NSScreen.screens : mainMatched
        }
    }

    static func pidsWithWindows(on targetDisplayID: UInt32) -> Set<pid_t> {
        let targetBounds = CGDisplayBounds(targetDisplayID)
        guard let windowInfoList = CGWindowListCopyWindowInfo(
            [.optionOnScreenOnly, .excludeDesktopElements],
            kCGNullWindowID
        ) as? [[String: Any]] else {
            return []
        }

        var pids: Set<pid_t> = []
        for info in windowInfoList {
            guard let layer = info[kCGWindowLayer as String] as? Int, layer == 0,
                  let ownerPID = info[kCGWindowOwnerPID as String] as? pid_t,
                  let boundsObj = info[kCGWindowBounds as String] else {
                continue
            }
            let cfRef = boundsObj as CFTypeRef
            guard CFGetTypeID(cfRef) == CFDictionaryGetTypeID(),
                  let rect = CGRect(dictionaryRepresentation: (cfRef as! CFDictionary)) else {
                continue
            }
            let intersection = targetBounds.intersection(rect)
            if !intersection.isNull && intersection.width > 24 && intersection.height > 24 {
                pids.insert(ownerPID)
            }
        }
        return pids
    }
}

// MARK: - 零重启桌面图标与桌面小组件控制器
enum DesktopCleanController {
    static func apply(hideIcons: Bool, hideWidgets: Bool) {
        ShellRunner.run("/usr/bin/defaults", [
            "write", "com.apple.WindowManager", "StandardHideDesktopIcons", "-bool", hideIcons ? "true" : "false"
        ])
        ShellRunner.run("/usr/bin/defaults", [
            "write", "com.apple.WindowManager", "StandardHideWidgets", "-bool", hideWidgets ? "true" : "false"
        ])
        ShellRunner.run("/usr/bin/defaults", [
            "write", "com.apple.WindowManager", "StageManagerHideWidgets", "-bool", hideWidgets ? "true" : "false"
        ])
    }

    static func restore(from snapshot: SessionSnapshot) {
        if let prevIcons = snapshot.prevHideDesktopIcons {
            ShellRunner.run("/usr/bin/defaults", [
                "write", "com.apple.WindowManager", "StandardHideDesktopIcons", "-bool", prevIcons ? "true" : "false"
            ])
        } else {
            ShellRunner.run("/usr/bin/defaults", ["delete", "com.apple.WindowManager", "StandardHideDesktopIcons"])
        }

        if let prevWidgets = snapshot.prevHideWidgets {
            ShellRunner.run("/usr/bin/defaults", [
                "write", "com.apple.WindowManager", "StandardHideWidgets", "-bool", prevWidgets ? "true" : "false"
            ])
        } else {
            ShellRunner.run("/usr/bin/defaults", ["delete", "com.apple.WindowManager", "StandardHideWidgets"])
        }

        if let prevStage = snapshot.prevStageHideWidgets {
            ShellRunner.run("/usr/bin/defaults", [
                "write", "com.apple.WindowManager", "StageManagerHideWidgets", "-bool", prevStage ? "true" : "false"
            ])
        } else {
            ShellRunner.run("/usr/bin/defaults", ["delete", "com.apple.WindowManager", "StageManagerHideWidgets"])
        }
    }
}

// MARK: - 净场壁纸生成与逐屏快照还原
enum WallpaperController {
    static func wallpaperURL(for style: WallpaperStyle, customPath: String) -> URL? {
        if style == .customImage && !customPath.isEmpty {
            let url = URL(fileURLWithPath: customPath)
            if FileManager.default.fileExists(atPath: url.path) {
                return url
            }
        }

        let filename: String
        let color: NSColor
        switch style {
        case .pureBlack, .customImage:
            filename = "stageshield_pure_black.png"
            color = NSColor(srgbRed: 0.0, green: 0.0, blue: 0.0, alpha: 1.0)
        case .deepCharcoal:
            filename = "stageshield_deep_charcoal.png"
            color = NSColor(srgbRed: 0.11, green: 0.11, blue: 0.12, alpha: 1.0)
        case .midnightNavy:
            filename = "stageshield_midnight_navy.png"
            color = NSColor(srgbRed: 0.06, green: 0.09, blue: 0.16, alpha: 1.0)
        }

        let fileURL = AppPaths.wallpapersDir.appendingPathComponent(filename)
        if !FileManager.default.fileExists(atPath: fileURL.path) {
            generateSolidPNG(color: color, to: fileURL)
        }
        return fileURL
    }

    private static func generateSolidPNG(color: NSColor, to url: URL) {
        let width = 64
        let height = 64
        guard let rep = NSBitmapImageRep(
            bitmapDataPlanes: nil,
            pixelsWide: width,
            pixelsHigh: height,
            bitsPerSample: 8,
            samplesPerPixel: 4,
            hasAlpha: true,
            isPlanar: false,
            colorSpaceName: .deviceRGB,
            bytesPerRow: 0,
            bitsPerPixel: 0
        ) else { return }

        NSGraphicsContext.saveGraphicsState()
        if let ctx = NSGraphicsContext(bitmapImageRep: rep) {
            NSGraphicsContext.current = ctx
            color.setFill()
            NSRect(x: 0, y: 0, width: width, height: height).fill()
            ctx.flushGraphics()
        }
        NSGraphicsContext.restoreGraphicsState()

        if let pngData = rep.representation(using: .png, properties: [:]) {
            try? pngData.write(to: url, options: .atomic)
        }
    }

    static func captureAndApply(
        screens: [NSScreen],
        style: WallpaperStyle,
        customPath: String,
        into snapshot: inout SessionSnapshot
    ) {
        guard let targetURL = wallpaperURL(for: style, customPath: customPath) else { return }
        for screen in screens {
            guard let id = DisplayInspector.screenDisplayID(screen) else { continue }
            let key = String(id)
            if snapshot.savedWallpapersByDisplayID[key] == nil,
               let currentURL = NSWorkspace.shared.desktopImageURL(for: screen) {
                snapshot.savedWallpapersByDisplayID[key] = currentURL.path
                let opts = NSWorkspace.shared.desktopImageOptions(for: screen)
                snapshot.savedWallpaperOptionsByDisplayID[key] = SavedWallpaperOption(
                    imageScaling: (opts?[.imageScaling] as? NSNumber)?.intValue,
                    allowClipping: (opts?[.allowClipping] as? NSNumber)?.boolValue
                )
            }
            let cleanOpts: [NSWorkspace.DesktopImageOptionKey: Any] = [
                .imageScaling: NSNumber(value: NSImageScaling.scaleAxesIndependently.rawValue),
                .allowClipping: NSNumber(value: true)
            ]
            try? NSWorkspace.shared.setDesktopImageURL(targetURL, for: screen, options: cleanOpts)
        }
    }

    static func restore(from snapshot: SessionSnapshot) {
        for screen in NSScreen.screens {
            guard let id = DisplayInspector.screenDisplayID(screen) else { continue }
            let key = String(id)
            guard let savedPath = snapshot.savedWallpapersByDisplayID[key] else { continue }
            let url = URL(fileURLWithPath: savedPath)
            guard FileManager.default.fileExists(atPath: url.path) else { continue }

            var opts: [NSWorkspace.DesktopImageOptionKey: Any] = [:]
            if let savedOpt = snapshot.savedWallpaperOptionsByDisplayID[key] {
                if let scaling = savedOpt.imageScaling {
                    opts[.imageScaling] = NSNumber(value: scaling)
                }
                if let clip = savedOpt.allowClipping {
                    opts[.allowClipping] = NSNumber(value: clip)
                }
            }
            try? NSWorkspace.shared.setDesktopImageURL(url, for: screen, options: opts)
        }
    }
}

// MARK: - CoreAudio 零权限硬件音频控制器
final class AudioController {
    static let shared = AudioController()
    private var previousMicVolume: Int = 75
    private var hudWindow: NSPanel?
    private var hudDismissWorkItem: DispatchWorkItem?

    private init() {}

    private func readStringProperty(
        objectID: AudioObjectID,
        selector: AudioObjectPropertySelector,
        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal
    ) -> String? {
        var address = AudioObjectPropertyAddress(
            mSelector: selector,
            mScope: scope,
            mElement: AudioObjectPropertyElement(0)
        )
        guard AudioObjectHasProperty(objectID, &address) else { return nil }
        var unmanagedString: Unmanaged<CFString>? = nil
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        let status = withUnsafeMutablePointer(to: &unmanagedString) { ptr in
            AudioObjectGetPropertyData(objectID, &address, 0, nil, &size, ptr)
        }
        guard status == noErr, let cfStr = unmanagedString?.takeRetainedValue() else {
            return nil
        }
        return cfStr as String
    }

    private func hasStreamsAndCanBeDefault(deviceID: AudioDeviceID, scope: AudioObjectPropertyScope) -> Bool {
        var streamAddr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyStreams,
            mScope: scope,
            mElement: AudioObjectPropertyElement(0)
        )
        var streamSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(deviceID, &streamAddr, 0, nil, &streamSize) == noErr,
              streamSize > 0 else {
            return false
        }

        var canDefaultAddr = AudioObjectPropertyAddress(
            mSelector: kAudioDevicePropertyDeviceCanBeDefaultDevice,
            mScope: scope,
            mElement: AudioObjectPropertyElement(0)
        )
        if AudioObjectHasProperty(deviceID, &canDefaultAddr) {
            var canBeDefault: UInt32 = 0
            var propSize = UInt32(MemoryLayout<UInt32>.size)
            if AudioObjectGetPropertyData(deviceID, &canDefaultAddr, 0, nil, &propSize, &canBeDefault) == noErr {
                return canBeDefault != 0
            }
        }
        return true
    }

    func listAudioDevices(isInput: Bool) -> [AudioDeviceInfo] {
        var addr = AudioObjectPropertyAddress(
            mSelector: kAudioHardwarePropertyDevices,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: AudioObjectPropertyElement(0)
        )
        var dataSize: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &dataSize) == noErr,
              dataSize > 0 else {
            return []
        }

        let count = Int(dataSize) / MemoryLayout<AudioDeviceID>.size
        var deviceIDs = [AudioDeviceID](repeating: 0, count: count)
        guard AudioObjectGetPropertyData(AudioObjectID(kAudioObjectSystemObject), &addr, 0, nil, &dataSize, &deviceIDs) == noErr else {
            return []
        }

        let scope = isInput ? kAudioDevicePropertyScopeInput : kAudioDevicePropertyScopeOutput
        var results: [AudioDeviceInfo] = []
        for id in deviceIDs where id != 0 {
            guard hasStreamsAndCanBeDefault(deviceID: id, scope: scope),
                  let uid = readStringProperty(objectID: id, selector: kAudioDevicePropertyDeviceUID),
                  let name = readStringProperty(objectID: id, selector: kAudioObjectPropertyName) else {
                continue
            }
            results.append(AudioDeviceInfo(deviceID: id, uid: uid, name: name, isInput: isInput))
        }
        return results
    }

    func defaultDeviceID(isInput: Bool) -> AudioDeviceID? {
        var address = AudioObjectPropertyAddress(
            mSelector: isInput ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: AudioObjectPropertyElement(0)
        )
        var deviceID = AudioDeviceID(0)
        var size = UInt32(MemoryLayout<AudioDeviceID>.size)
        let status = AudioObjectGetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            &size,
            &deviceID
        )
        return (status == noErr && deviceID != 0) ? deviceID : nil
    }

    func currentDefaultDeviceUID(isInput: Bool) -> String? {
        guard let id = defaultDeviceID(isInput: isInput) else { return nil }
        return readStringProperty(objectID: id, selector: kAudioDevicePropertyDeviceUID)
    }

    @discardableResult
    func setDefaultDevice(uid: String, isInput: Bool) -> Bool {
        guard !uid.isEmpty else { return false }
        let candidates = listAudioDevices(isInput: isInput)
        guard let target = candidates.first(where: { $0.uid == uid }) else {
            return false
        }
        var targetID = target.deviceID
        let size = UInt32(MemoryLayout<AudioDeviceID>.size)
        var address = AudioObjectPropertyAddress(
            mSelector: isInput ? kAudioHardwarePropertyDefaultInputDevice : kAudioHardwarePropertyDefaultOutputDevice,
            mScope: kAudioObjectPropertyScopeGlobal,
            mElement: AudioObjectPropertyElement(0)
        )
        let status = AudioObjectSetPropertyData(
            AudioObjectID(kAudioObjectSystemObject),
            &address,
            0,
            nil,
            size,
            &targetID
        )
        return status == noErr
    }

    func currentSpeakerVolume() -> Int? {
        let res = ShellRunner.run("/usr/bin/osascript", ["-e", "output volume of (get volume settings)"])
        return Int(res.out)
    }

    func setSpeakerVolume(_ volume: Int) {
        let clamped = max(0, min(100, volume))
        ShellRunner.run("/usr/bin/osascript", ["-e", "set volume output volume \(clamped)"])
    }

    func isSpeakerMuted() -> Bool {
        if let devID = defaultDeviceID(isInput: false) {
            var addr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: AudioObjectPropertyElement(0)
            )
            if AudioObjectHasProperty(devID, &addr) {
                var muted: UInt32 = 0
                var size = UInt32(MemoryLayout<UInt32>.size)
                if AudioObjectGetPropertyData(devID, &addr, 0, nil, &size, &muted) == noErr {
                    return muted != 0
                }
            }
        }
        let res = ShellRunner.run("/usr/bin/osascript", ["-e", "output muted of (get volume settings)"])
        return res.out.lowercased() == "true"
    }

    func setSpeakerMuted(_ shouldMute: Bool, showHUD: Bool = false) {
        if let devID = defaultDeviceID(isInput: false) {
            var addr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeOutput,
                mElement: AudioObjectPropertyElement(0)
            )
            if AudioObjectHasProperty(devID, &addr) {
                var muted: UInt32 = shouldMute ? 1 : 0
                let size = UInt32(MemoryLayout<UInt32>.size)
                _ = AudioObjectSetPropertyData(devID, &addr, 0, nil, size, &muted)
            }
        }
        let script = shouldMute ? "set volume with output muted" : "set volume without output muted"
        ShellRunner.run("/usr/bin/osascript", ["-e", script])

        if showHUD {
            DispatchQueue.main.async {
                let hudTitle = shouldMute
                    ? L10n.tr("扬声器已静音", "揚聲器已靜音", "Speakers Muted")
                    : L10n.tr("扬声器已恢复", "揚聲器已恢復", "Speakers Active")
                self.presentToast(
                    title: hudTitle,
                    symbolName: shouldMute ? "speaker.slash.fill" : "speaker.wave.2.fill",
                    tint: shouldMute ? .systemOrange : .systemGreen
                )
            }
        }
    }

    func isMicMuted() -> Bool {
        if let devID = defaultDeviceID(isInput: true) {
            var addr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeInput,
                mElement: AudioObjectPropertyElement(0)
            )
            if AudioObjectHasProperty(devID, &addr) {
                var muted: UInt32 = 0
                var size = UInt32(MemoryLayout<UInt32>.size)
                if AudioObjectGetPropertyData(devID, &addr, 0, nil, &size, &muted) == noErr && muted != 0 {
                    return true
                }
            }
        }
        let res = ShellRunner.run("/usr/bin/osascript", ["-e", "input volume of (get volume settings)"])
        if let vol = Int(res.out) {
            return vol == 0
        }
        return false
    }

    func setMicMuted(_ shouldMute: Bool, showHUD: Bool = false) {
        if shouldMute {
            let res = ShellRunner.run("/usr/bin/osascript", ["-e", "input volume of (get volume settings)"])
            if let currentVol = Int(res.out), currentVol > 0 {
                previousMicVolume = currentVol
            }
        }

        if let devID = defaultDeviceID(isInput: true) {
            var addr = AudioObjectPropertyAddress(
                mSelector: kAudioDevicePropertyMute,
                mScope: kAudioDevicePropertyScopeInput,
                mElement: AudioObjectPropertyElement(0)
            )
            if AudioObjectHasProperty(devID, &addr) {
                var muted: UInt32 = shouldMute ? 1 : 0
                let size = UInt32(MemoryLayout<UInt32>.size)
                _ = AudioObjectSetPropertyData(devID, &addr, 0, nil, size, &muted)
            }
        }

        let targetVol = shouldMute ? 0 : max(previousMicVolume, 60)
        ShellRunner.run("/usr/bin/osascript", ["-e", "set volume input volume \(targetVol)"])

        if showHUD {
            DispatchQueue.main.async {
                let hudTitle = shouldMute
                    ? L10n.tr("麦克风已硬件静音", "麥克風已硬體靜音", "Microphone Muted")
                    : L10n.tr("麦克风已恢复收音", "麥克風已恢復收音", "Microphone Active")
                self.presentToast(
                    title: hudTitle,
                    symbolName: shouldMute ? "mic.slash.fill" : "mic.fill",
                    tint: shouldMute ? .systemRed : .systemGreen
                )
            }
        }
    }

    func presentToast(title: String, symbolName: String, tint: NSColor) {
        hudDismissWorkItem?.cancel()

        let width: CGFloat = 250
        let height: CGFloat = 48
        let screen = NSScreen.main ?? NSScreen.screens.first
        let screenFrame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1280, height: 800)
        let origin = NSPoint(
            x: screenFrame.midX - width / 2,
            y: screenFrame.maxY - height - 36
        )

        let panel: NSPanel
        if let existing = hudWindow {
            panel = existing
            panel.setFrame(NSRect(origin: origin, size: NSSize(width: width, height: height)), display: true)
        } else {
            panel = NSPanel(
                contentRect: NSRect(origin: origin, size: NSSize(width: width, height: height)),
                styleMask: [.borderless, .nonactivatingPanel],
                backing: .buffered,
                defer: false
            )
            panel.isOpaque = false
            panel.backgroundColor = .clear
            panel.level = .statusBar
            panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
            panel.ignoresMouseEvents = true
            hudWindow = panel
        }

        let container = NSVisualEffectView(frame: NSRect(x: 0, y: 0, width: width, height: height))
        container.material = .hudWindow
        container.state = .active
        container.wantsLayer = true
        container.layer?.cornerRadius = 12

        let iconView = NSImageView(frame: NSRect(x: 16, y: 12, width: 24, height: 24))
        if let img = NSImage(systemSymbolName: symbolName, accessibilityDescription: title) {
            iconView.image = img
            iconView.contentTintColor = tint
        }

        let label = NSTextField(labelWithString: title)
        label.font = NSFont.systemFont(ofSize: 13.5, weight: .semibold)
        label.textColor = .labelColor
        label.frame = NSRect(x: 46, y: 14, width: width - 58, height: 20)

        container.addSubview(iconView)
        container.addSubview(label)
        panel.contentView = container
        panel.alphaValue = 1.0
        panel.orderFrontRegardless()

        let work = DispatchWorkItem { [weak panel] in
            NSAnimationContext.runAnimationGroup({ ctx in
                ctx.duration = 0.25
                panel?.animator().alphaValue = 0.0
            }, completionHandler: {
                panel?.orderOut(nil)
            })
        }
        hudDismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.35, execute: work)
    }
}

// MARK: - 全新纯净演示 Dock 控制器
enum DockController {
    static func applyCleanDock(
        allowedBundleIDs: Set<String>,
        clearFolders: Bool,
        freezeAutoHide: Bool,
        into snapshot: inout SessionSnapshot
    ) {
        let backupURL = AppPaths.dockBackupFile
        if !FileManager.default.fileExists(atPath: backupURL.path) {
            let res = ShellRunner.run("/usr/bin/defaults", ["export", "com.apple.dock", backupURL.path])
            if res.code == 0 {
                snapshot.didBackupDock = true
            } else {
                return
            }
        } else {
            snapshot.didBackupDock = true
        }

        var xmlEntries: [String] = []
        let sortedIDs = allowedBundleIDs.sorted()
        for bundleID in sortedIDs {
            if bundleID == "com.apple.finder" { continue }
            guard let appURL = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else {
                continue
            }
            let fileURLString = URL(fileURLWithPath: appURL.path, isDirectory: true).absoluteString
            let escaped = fileURLString
                .replacingOccurrences(of: "&", with: "&amp;")
                .replacingOccurrences(of: "<", with: "&lt;")
                .replacingOccurrences(of: ">", with: "&gt;")
            let entry = "<dict><key>tile-data</key><dict><key>file-data</key><dict><key>_CFURLString</key><string>\(escaped)</string><key>_CFURLStringType</key><integer>15</integer></dict></dict></dict>"
            xmlEntries.append(entry)
        }

        if xmlEntries.isEmpty {
            ShellRunner.run("/usr/bin/defaults", ["write", "com.apple.dock", "persistent-apps", "-array"])
        } else {
            ShellRunner.run("/usr/bin/defaults", ["write", "com.apple.dock", "persistent-apps", "-array"] + xmlEntries)
        }

        ShellRunner.run("/usr/bin/defaults", ["write", "com.apple.dock", "show-recents", "-bool", "false"])

        if clearFolders {
            ShellRunner.run("/usr/bin/defaults", ["write", "com.apple.dock", "persistent-others", "-array"])
        }

        if freezeAutoHide {
            ShellRunner.run("/usr/bin/defaults", ["write", "com.apple.dock", "autohide", "-bool", "true"])
            ShellRunner.run("/usr/bin/defaults", ["write", "com.apple.dock", "autohide-delay", "-float", "1000.0"])
        }

        ShellRunner.run("/usr/bin/killall", ["Dock"])
    }

    static func restoreDockIfBackedUp() {
        let backupURL = AppPaths.dockBackupFile
        guard FileManager.default.fileExists(atPath: backupURL.path) else { return }
        let res = ShellRunner.run("/usr/bin/defaults", ["import", "com.apple.dock", backupURL.path])
        if res.code == 0 {
            try? FileManager.default.removeItem(at: backupURL)
            ShellRunner.run("/usr/bin/killall", ["Dock"])
        }
    }
}

// MARK: - Finder「最近使用 (Recents)」防泄密控制器
enum FinderPrivacyController {
    static func apply(
        safeFolderPath: String,
        collapseSidebar: Bool,
        into snapshot: inout SessionSnapshot
    ) {
        let safeDirURL = URL(fileURLWithPath: safeFolderPath, isDirectory: true)
        try? FileManager.default.createDirectory(at: safeDirURL, withIntermediateDirectories: true)

        if snapshot.prevFinderNewWindowTarget == nil {
            snapshot.prevFinderNewWindowTarget = ShellRunner.readDefaultsString(domain: "com.apple.finder", key: "NewWindowTarget") ?? "PfAF"
            snapshot.prevFinderNewWindowTargetPath = ShellRunner.readDefaultsString(domain: "com.apple.finder", key: "NewWindowTargetPath")
            snapshot.prevFinderShowSidebar = ShellRunner.readDefaultsBool(domain: "com.apple.finder", key: "ShowSidebar")
        }

        ShellRunner.run("/usr/bin/defaults", ["write", "com.apple.finder", "NewWindowTarget", "-string", "PfLo"])
        ShellRunner.run("/usr/bin/defaults", ["write", "com.apple.finder", "NewWindowTargetPath", "-string", safeDirURL.absoluteString])

        if collapseSidebar {
            ShellRunner.run("/usr/bin/defaults", ["write", "com.apple.finder", "ShowSidebar", "-bool", "false"])
        }

        let escapedPath = safeFolderPath.replacingOccurrences(of: "\"", with: "\\\"")
        var scriptLines = [
            "tell application \"Finder\"",
            "    set safeFolder to POSIX file \"\(escapedPath)\" as alias",
            "    repeat with w in Finder windows",
            "        try",
            "            set p to POSIX path of (target of w as alias)",
            "        on error",
            "            set target of w to safeFolder",
            "        end try"
        ]
        if collapseSidebar {
            scriptLines.append("        try")
            scriptLines.append("            set sidebar width of w to 0")
            scriptLines.append("        end try")
            snapshot.didCollapseFinderSidebar = true
        }
        scriptLines.append("    end repeat")
        scriptLines.append("end tell")
        ShellRunner.run("/usr/bin/osascript", ["-e", scriptLines.joined(separator: "\n")])

        if snapshot.prevNavRecentPlaces == nil,
           let currentNav = CFPreferencesCopyAppValue("NSNavRecentPlaces" as CFString, kCFPreferencesAnyApplication) as? [String] {
            snapshot.prevNavRecentPlaces = currentNav
        }
        CFPreferencesSetAppValue("NSNavRecentPlaces" as CFString, nil, kCFPreferencesAnyApplication)
        CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
    }

    static func restore(from snapshot: SessionSnapshot) {
        if let prevTarget = snapshot.prevFinderNewWindowTarget {
            ShellRunner.run("/usr/bin/defaults", ["write", "com.apple.finder", "NewWindowTarget", "-string", prevTarget])
        }
        if let prevPath = snapshot.prevFinderNewWindowTargetPath {
            ShellRunner.run("/usr/bin/defaults", ["write", "com.apple.finder", "NewWindowTargetPath", "-string", prevPath])
        }
        if let prevSidebar = snapshot.prevFinderShowSidebar {
            ShellRunner.run("/usr/bin/defaults", ["write", "com.apple.finder", "ShowSidebar", "-bool", prevSidebar ? "true" : "false"])
        } else if snapshot.didCollapseFinderSidebar {
            ShellRunner.run("/usr/bin/defaults", ["delete", "com.apple.finder", "ShowSidebar"])
        }

        if snapshot.didCollapseFinderSidebar {
            let script = """
            tell application "Finder"
                repeat with w in Finder windows
                    try
                        if sidebar width of w is 0 then set sidebar width of w to 180
                    end try
                end repeat
            end tell
            """
            ShellRunner.run("/usr/bin/osascript", ["-e", script])
        }

        if let savedNav = snapshot.prevNavRecentPlaces {
            CFPreferencesSetAppValue("NSNavRecentPlaces" as CFString, savedNav as CFArray, kCFPreferencesAnyApplication)
            CFPreferencesAppSynchronize(kCFPreferencesAnyApplication)
        }
    }
}

// MARK: - 专注模式（Shortcuts 免打扰）桥接器 + 自动生成签名 .shortcut 文件一键导入引擎
enum FocusModeController {
    static func checkShortcutsStatus(onName: String, offName: String) -> (onReady: Bool, offReady: Bool) {
        let res = ShellRunner.run("/usr/bin/shortcuts", ["list"])
        guard res.code == 0 else { return (false, false) }
        let lines = Set(res.out.components(separatedBy: .newlines).map { $0.trimmingCharacters(in: .whitespaces) })
        return (lines.contains(onName), lines.contains(offName))
    }

    static func setFocus(enabled: Bool, onName: String, offName: String) -> Bool {
        let targetName = enabled ? onName : offName
        let status = checkShortcutsStatus(onName: onName, offName: offName)
        let ready = enabled ? status.onReady : status.offReady
        guard ready else { return false }
        ShellRunner.runAsync("/usr/bin/shortcuts", ["run", targetName])
        return true
    }

    static func generateSignAndOpenShortcut(name: String, enableDND: Bool) -> String? {
        let fm = FileManager.default
        let unsignedDir = AppPaths.supportDir.appendingPathComponent("UnsignedShortcuts", isDirectory: true)
        let signedDir = AppPaths.supportDir.appendingPathComponent("SignedShortcuts", isDirectory: true)
        try? fm.createDirectory(at: unsignedDir, withIntermediateDirectories: true)
        try? fm.createDirectory(at: signedDir, withIntermediateDirectories: true)

        let unsignedURL = unsignedDir.appendingPathComponent("\(name).shortcut")
        let signedURL = signedDir.appendingPathComponent("\(name).shortcut")

        let actionParams: [String: Any] = enableDND ? ["Enabled": 1] : ["Enabled": 0]
        let plistDict: [String: Any] = [
            "WFQuickActionSurfaces": [] as [Any],
            "WFWorkflowActions": [
                [
                    "WFWorkflowActionIdentifier": "is.workflow.actions.dnd.set",
                    "WFWorkflowActionParameters": actionParams
                ]
            ],
            "WFWorkflowClientVersion": "3514.0.4.200",
            "WFWorkflowHasOutputFallback": false,
            "WFWorkflowHasShortcutInputVariables": false,
            "WFWorkflowIcon": [
                "WFWorkflowIconGlyphNumber": 59782,
                "WFWorkflowIconStartColor": enableDND ? 2071128575 : 4292093695
            ],
            "WFWorkflowImportQuestions": [] as [Any],
            "WFWorkflowInputContentItemClasses": [
                "WFAppContentItem",
                "WFStringContentItem"
            ],
            "WFWorkflowMinimumClientVersion": 900,
            "WFWorkflowMinimumClientVersionString": "900",
            "WFWorkflowOutputContentItemClasses": [] as [Any],
            "WFWorkflowTypes": [] as [Any]
        ]

        do {
            let binaryData = try PropertyListSerialization.data(fromPropertyList: plistDict, format: .binary, options: 0)
            try binaryData.write(to: unsignedURL, options: .atomic)
        } catch {
            return error.localizedDescription
        }

        try? fm.removeItem(at: signedURL)

        var signRes = ShellRunner.run("/usr/bin/shortcuts", [
            "sign", "--mode", "anyone",
            "--input", unsignedURL.path,
            "--output", signedURL.path
        ])
        if signRes.code != 0 || !fm.fileExists(atPath: signedURL.path) {
            signRes = ShellRunner.run("/usr/bin/shortcuts", [
                "sign", "--mode", "people-who-know-me",
                "--input", unsignedURL.path,
                "--output", signedURL.path
            ])
        }

        guard signRes.code == 0, fm.fileExists(atPath: signedURL.path) else {
            let detail = signRes.err.isEmpty ? signRes.out : signRes.err
            return L10n.tr(
                "本地签名快捷指令失败（请确认 Mac 已登录 iCloud 账号）：\(detail)",
                "本機簽署捷徑失敗（請確認 Mac 已登入 iCloud 帳號）：\(detail)",
                "Failed to sign shortcut locally (ensure iCloud is signed in on this Mac): \(detail)"
            )
        }

        NSWorkspace.shared.open(signedURL)
        return nil
    }
}

// MARK: - 私密软件防误触门神拦截器
final class PrivacyAppGuard {
    static let shared = PrivacyAppGuard()

    private var observers: [NSObjectProtocol] = []
    private weak var lastSafeApp: NSRunningApplication?
    var isActive: Bool = false
    var mode: BlockedAppMode = .quitAndBlock
    var blockedBundleIDs: Set<String> = []

    private init() {
        let nc = NSWorkspace.shared.notificationCenter
        let handler: (Notification) -> Void = { [weak self] note in
            self?.handleWorkspaceEvent(note)
        }
        observers.append(nc.addObserver(forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main, using: handler))
        observers.append(nc.addObserver(forName: NSWorkspace.didLaunchApplicationNotification, object: nil, queue: .main, using: handler))
        observers.append(nc.addObserver(forName: NSWorkspace.didUnhideApplicationNotification, object: nil, queue: .main, using: handler))
    }

    private func handleWorkspaceEvent(_ note: Notification) {
        guard let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication,
              let bundleID = app.bundleIdentifier else { return }

        let selfBundleID = Bundle.main.bundleIdentifier ?? "com.stageshield.app"
        if bundleID == selfBundleID { return }

        if !isActive || !blockedBundleIDs.contains(bundleID) {
            if app.activationPolicy == .regular {
                lastSafeApp = app
            }
            return
        }

        if NSEvent.modifierFlags.contains(.option) {
            return
        }

        app.hide()
        if let safe = lastSafeApp, !safe.isTerminated {
            safe.activate(options: [])
        }

        if mode == .quitAndBlock {
            app.terminate()
        }
    }
}

// MARK: - 支持用户自定义绑定的 Carbon 全局快捷键与实时按键录制管理器
final class HotKeyManager {
    static let shared = HotKeyManager()

    var onTogglePresentation: (() -> Void)?
    var onToggleMicMute: (() -> Void)?
    var onToggleSpeakerMute: (() -> Void)?

    private var eventHandlerRef: EventHandlerRef?
    private var presentationHotKeyRef: EventHotKeyRef?
    private var micHotKeyRef: EventHotKeyRef?
    private var speakerHotKeyRef: EventHotKeyRef?
    private var recordingMonitor: Any?
    private(set) var isRecordingKey: Bool = false

    private init() {
        var eventType = EventTypeSpec(
            eventClass: OSType(kEventClassKeyboard),
            eventKind: UInt32(kEventHotKeyPressed)
        )
        let callback: EventHandlerUPP = { (_, theEvent, _) -> OSStatus in
            guard let theEvent = theEvent else { return OSStatus(eventNotHandledErr) }
            var hkID = EventHotKeyID()
            let status = GetEventParameter(
                theEvent,
                EventParamName(kEventParamDirectObject),
                EventParamType(typeEventHotKeyID),
                nil,
                MemoryLayout<EventHotKeyID>.size,
                nil,
                &hkID
            )
            if status == noErr {
                DispatchQueue.main.async {
                    HotKeyManager.shared.handleHotKey(id: hkID.id)
                }
            }
            return noErr
        }
        InstallEventHandler(GetApplicationEventTarget(), callback, 1, &eventType, nil, &eventHandlerRef)
    }

    func unregisterAll() {
        if let ref = presentationHotKeyRef {
            UnregisterEventHotKey(ref)
            presentationHotKeyRef = nil
        }
        if let ref = micHotKeyRef {
            UnregisterEventHotKey(ref)
            micHotKeyRef = nil
        }
        if let ref = speakerHotKeyRef {
            UnregisterEventHotKey(ref)
            speakerHotKeyRef = nil
        }
    }

    func updateRegistrations(
        presentation: HotKeyCombo,
        micMute: HotKeyCombo,
        speakerMute: HotKeyCombo
    ) {
        unregisterAll()
        guard !isRecordingKey else { return }

        let signature = OSType(0x53545348) // 'STSH'
        if presentation.isEnabled {
            let hkID = EventHotKeyID(signature: signature, id: 1)
            RegisterEventHotKey(
                presentation.keyCode,
                presentation.carbonModifiers,
                hkID,
                GetApplicationEventTarget(),
                0,
                &presentationHotKeyRef
            )
        }
        if micMute.isEnabled {
            let hkID = EventHotKeyID(signature: signature, id: 2)
            RegisterEventHotKey(
                micMute.keyCode,
                micMute.carbonModifiers,
                hkID,
                GetApplicationEventTarget(),
                0,
                &micHotKeyRef
            )
        }
        if speakerMute.isEnabled {
            let hkID = EventHotKeyID(signature: signature, id: 3)
            RegisterEventHotKey(
                speakerMute.keyCode,
                speakerMute.carbonModifiers,
                hkID,
                GetApplicationEventTarget(),
                0,
                &speakerHotKeyRef
            )
        }
    }

    /// 启动交互式快捷键录制（按 Esc 取消，支持任意修饰键组合或独立 F1-F19 功能键）
    func startRecording(
        onCaptured: @escaping (_ keyCode: UInt32, _ carbonMods: UInt32) -> Void,
        onCancelled: @escaping () -> Void,
        onNeedModifier: @escaping () -> Void
    ) {
        stopRecording(reRegisterWith: nil)
        isRecordingKey = true
        unregisterAll()

        recordingMonitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown]) { event in
            let code = UInt32(event.keyCode)
            // Esc 取消录制
            if Int(code) == kVK_Escape {
                onCancelled()
                return nil
            }
            // 忽略单纯按下修饰键本身
            let modifierOnlyCodes: Set<Int> = [
                kVK_Command, kVK_RightCommand,
                kVK_Shift, kVK_RightShift,
                kVK_Option, kVK_RightOption,
                kVK_Control, kVK_RightControl,
                kVK_CapsLock, kVK_Function
            ]
            if modifierOnlyCodes.contains(Int(code)) {
                return nil
            }

            let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
            let hasPrimaryMod = !flags.intersection([.command, .option, .control]).isEmpty
            let isFn = KeyCodeTranslator.isFunctionKey(code)

            guard hasPrimaryMod || isFn else {
                onNeedModifier()
                return nil
            }

            let carbonMods = KeyCodeTranslator.carbonModifiers(from: flags)
            onCaptured(code, carbonMods)
            return nil
        }
    }

    func stopRecording(reRegisterWith combos: (HotKeyCombo, HotKeyCombo, HotKeyCombo)?) {
        isRecordingKey = false
        if let monitor = recordingMonitor {
            NSEvent.removeMonitor(monitor)
            recordingMonitor = nil
        }
        if let (p, m, s) = combos {
            updateRegistrations(presentation: p, micMute: m, speakerMute: s)
        }
    }

    fileprivate func handleHotKey(id: UInt32) {
        guard !isRecordingKey else { return }
        switch id {
        case 1: onTogglePresentation?()
        case 2: onToggleMicMute?()
        case 3: onToggleSpeakerMute?()
        default: break
        }
    }
}
