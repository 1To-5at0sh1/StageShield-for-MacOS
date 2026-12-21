import SwiftUI
import Combine
import AppKit
import UniformTypeIdentifiers

// MARK: - macOS「系统设置」原生风格圆角分组卡片与严格右对齐行组件（零问号图标、零密集感）
struct SettingsCard<Content: View>: View {
    let title: String
    let icon: String
    let content: Content

    init(title: String, icon: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.icon = icon
        self.content = content()
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.accentColor)
                Text(title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundColor(.secondary)
            }
            .padding(.leading, 4)

            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .background(
                RoundedRectangle(cornerRadius: 11)
                    .fill(Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
        }
    }
}

/// 严格右对齐的现代开关行：左标题（可选极简浅灰短副标题）+ 右侧对齐 Switch + 滑过联动底部静默说明栏
struct SettingsSwitchRow: View {
    let title: String
    var subtitle: String? = nil
    var inspectorNote: String = ""
    let isOn: Binding<Bool>
    @ObservedObject var ui: SettingsUIState

    var body: some View {
        HStack(alignment: .center, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13))
                    .foregroundColor(.primary)
                if let sub = subtitle, !sub.isEmpty {
                    Text(sub)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                }
            }
            Spacer(minLength: 12)
            Toggle("", isOn: isOn)
                .toggleStyle(.switch)
                .controlSize(.small)
                .labelsHidden()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onHover { hovering in
            if !inspectorNote.isEmpty {
                ui.updateHoverNote(inspectorNote, isHovering: hovering)
            }
        }
    }
}

struct CardDivider: View {
    var body: some View {
        Divider()
            .padding(.leading, 14)
    }
}

// MARK: - 应用列表红/绿双色滑动开关组件
struct StatusPillSwitch: View {
    let isOn: Bool
    let onLabel: String
    let offLabel: String
    let onSymbol: String
    let offSymbol: String
    let onColor: Color
    let offColor: Color
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                HStack(spacing: 4) {
                    Image(systemName: isOn ? onSymbol : offSymbol)
                        .font(.system(size: 10.5, weight: .semibold))
                    Text(isOn ? onLabel : offLabel)
                        .font(.system(size: 11.5, weight: .semibold))
                }
                .foregroundColor(isOn ? onColor : offColor)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    Capsule()
                        .fill((isOn ? onColor : offColor).opacity(0.14))
                )

                ZStack(alignment: isOn ? .trailing : .leading) {
                    Capsule()
                        .fill(isOn ? onColor : offColor)
                        .frame(width: 38, height: 21)

                    Circle()
                        .fill(Color.white)
                        .frame(width: 17, height: 17)
                        .padding(2)
                        .shadow(color: Color.black.opacity(0.22), radius: 1, x: 0, y: 1)
                }
                .animation(.easeInOut(duration: 0.16), value: isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - 主设置界面（6 清爽标签页 + 底部固定静默说明栏，全界面 0 个问号图标）
struct SettingsView: View {
    @ObservedObject var engine: PresentationEngine
    @ObservedObject var ui: SettingsUIState

    var body: some View {
        VStack(spacing: 0) {
            TabView(selection: $ui.selectedTab) {
                GeneralSettingsTab(engine: engine, ui: ui)
                    .tabItem {
                        Label(L10n.tr("常规", "一般", "General"), systemImage: "gearshape")
                    }
                    .tag(0)

                DisplaysSettingsTab(engine: engine, ui: ui)
                    .tabItem {
                        Label(L10n.tr("屏幕", "螢幕", "Displays"), systemImage: "display.2")
                    }
                    .tag(1)

                AppRulesSettingsTab(engine: engine, ui: ui)
                    .tabItem {
                        Label(L10n.tr("应用与 Dock", "應用與 Dock", "Apps & Dock"), systemImage: "lock.shield")
                    }
                    .tag(2)

                AudioDevicesSettingsTab(engine: engine, ui: ui)
                    .tabItem {
                        Label(L10n.tr("音频", "音訊", "Audio"), systemImage: "speaker.wave.2")
                    }
                    .tag(3)

                ShortcutsSettingsTab(engine: engine, ui: ui)
                    .tabItem {
                        Label(L10n.tr("快捷键", "快捷鍵", "Shortcuts"), systemImage: "command")
                    }
                    .tag(4)

                FinderAndFocusSettingsTab(engine: engine, ui: ui)
                    .tabItem {
                        Label(L10n.tr("访达与勿扰", "Finder 與勿擾", "Finder & Focus"), systemImage: "moon.stars")
                    }
                    .tag(5)
            }
            .padding(.horizontal, 18)
            .padding(.top, 14)
            .padding(.bottom, 10)

            Divider()

            // 窗口底部静默详情检查栏（滑过任意选项时安静浮现底层说明）
            HStack(spacing: 7) {
                Image(systemName: ui.hoveredInspectorText != nil ? "sparkles" : "checkmark.seal")
                    .font(.system(size: 11.5))
                    .foregroundColor(ui.hoveredInspectorText != nil ? .accentColor : .secondary)

                Text(ui.hoveredInspectorText ?? L10n.tr(
                    "StageShield v\(UpdateChecker.currentAppVersion) · 所有更改自动保存（将鼠标滑过任意选项可在此查看详细原理说明）",
                    "StageShield v\(UpdateChecker.currentAppVersion) · 所有設定自動儲存（將滑鼠滑過任意選項可在此查看詳細說明）",
                    "StageShield v\(UpdateChecker.currentAppVersion) · Auto-saved (hover over any setting to view details here)"
                ))
                .font(.system(size: 11.5))
                .foregroundColor(ui.hoveredInspectorText != nil ? .primary : .secondary)
                .lineLimit(2)

                Spacer()
            }
            .padding(.horizontal, 18)
            .frame(height: 36)
            .background(Color(nsColor: .windowBackgroundColor))
        }
        .frame(width: 760, height: 590)
    }
}

// MARK: - Tab 1：常规
private struct GeneralSettingsTab: View {
    @ObservedObject var engine: PresentationEngine
    @ObservedObject var ui: SettingsUIState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                // 顶部当前状态卡
                HStack(spacing: 12) {
                    ZStack {
                        Circle()
                            .fill(engine.isPresenting ? Color.green.opacity(0.16) : Color.primary.opacity(0.07))
                            .frame(width: 40, height: 40)
                        Image(systemName: engine.isPresenting ? "checkmark.shield.fill" : "shield.lefthalf.filled")
                            .font(.system(size: 20))
                            .foregroundColor(engine.isPresenting ? .green : .secondary)
                    }

                    VStack(alignment: .leading, spacing: 2) {
                        Text(engine.isPresenting
                             ? L10n.tr("StageShield 演示护盾运行中", "StageShield 簡報護盾運行中", "StageShield Presentation Active")
                             : L10n.tr("日常工作模式", "日常工作模式", "Normal Workspace Mode"))
                            .font(.system(size: 14, weight: .semibold))
                        Text(L10n.tr(
                            "点击顶部护盾图标打开现代快捷面板，或按住 ⌥ 单击图标秒切",
                            "點擊頂部護盾圖示開啟現代快捷面板，或按住 ⌥ 單擊圖示秒切",
                            "Click the menu bar shield for quick controls, or ⌥-click to toggle instantly"
                        ))
                        .font(.system(size: 11.5))
                        .foregroundColor(.secondary)
                    }
                    Spacer()
                    Button(engine.isPresenting
                           ? L10n.tr("关闭演示模式", "關閉簡報模式", "Turn Off")
                           : L10n.tr("立即开启演示", "立即開啟簡報", "Turn On Now")) {
                        engine.togglePresentationMode()
                    }
                    .controlSize(.large)
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 11)
                        .fill(Color(nsColor: .controlBackgroundColor))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 11)
                        .stroke(Color.primary.opacity(0.08), lineWidth: 1)
                )

                SettingsCard(title: L10n.tr("现场安全护航", "現場安全護航", "Live Safeguards"), icon: "lock.laptopcomputer") {
                    SettingsSwitchRow(
                        title: L10n.tr("剪贴板隐私暂存保护", "剪貼簿私隱暫存保護", "Stash & Clear Clipboard"),
                        subtitle: L10n.tr("开启演示时暂存并清空剪贴板，退出自动还回", "開啟簡報時暫存並清空剪貼簿，結束自動還原", "Prevents accidental ⌘V leaks; restores on exit"),
                        inspectorNote: L10n.tr(
                            "开启演示瞬间将系统剪贴板文本暂存到安全快照并清空，杜绝当众按 ⌘V 贴出刚复制的密码或私聊内容；退出演示立即还原。",
                            "開啟簡報瞬間將系統剪貼簿文字暫存並清空，杜絕當眾按 ⌘V 貼出私密內容；結束簡報立即還原。",
                            "Temporarily stashes and clears your clipboard when Presentation Mode starts so an accidental ⌘V never exposes passwords or private chats."
                        ),
                        isOn: $engine.settings.stashClipboard,
                        ui: ui
                    )

                    CardDivider()

                    SettingsSwitchRow(
                        title: L10n.tr("禁止屏幕变暗与系统休眠", "禁止螢幕變暗與系統休眠", "Prevent Display & System Sleep"),
                        inspectorNote: L10n.tr(
                            "演示期间自动挂载原生电源防休眠锁，演讲不碰鼠标也不会黑屏锁机，退出演示自动释放。",
                            "簡報期間自動掛載原生防休眠鎖，演講不碰滑鼠也不會黑屏鎖機，結束簡報自動釋放。",
                            "Holds a native macOS power assertion while presenting so your display never dims or locks mid-talk."
                        ),
                        isOn: $engine.settings.preventSleep,
                        ui: ui
                    )
                }

                SettingsCard(title: L10n.tr("语言与开机启动", "語言與開機啟動", "Language & Startup"), icon: "globe") {
                    HStack {
                        Text(L10n.tr("界面语言", "介面語言", "Display Language"))
                            .font(.system(size: 13))
                        Spacer()
                        Picker("", selection: $engine.settings.appLanguage) {
                            ForEach(AppLanguage.allCases) { lang in
                                Text(lang.displayName).tag(lang)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 210)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .onHover { hovering in
                        ui.updateHoverNote(
                            L10n.tr(
                                "默认自动跟随你的 macOS 系统首选语言；如有英文国际汇报需要，也可在此手动锁定为 English。",
                                "預設自動跟隨 macOS 系統首選語言；如有英文國際匯報需要，也可手動鎖定為 English。",
                                "Follows macOS system language automatically by default, or lock a specific display language manually."
                            ),
                            isHovering: hovering
                        )
                    }

                    CardDivider()

                    SettingsSwitchRow(
                        title: L10n.tr("登录 macOS 时自动启动", "登入 macOS 時自動啟動", "Launch at Login"),
                        inspectorNote: L10n.tr(
                            "开机后静默常驻顶部菜单栏，不占用程序坞图标，不弹窗打扰。",
                            "開機後靜默常駐頂部選單列，不佔用 Dock 圖示，不彈窗打擾。",
                            "Starts silently in the menu bar whenever you log into macOS."
                        ),
                        isOn: Binding(
                            get: { engine.isLaunchAtLoginEnabled },
                            set: { newValue in
                                ui.loginErrorMessage = engine.setLaunchAtLogin(newValue)
                            }
                        ),
                        ui: ui
                    )

                    if let msg = ui.loginErrorMessage {
                        Text(msg)
                            .font(.system(size: 11))
                            .foregroundColor(.orange)
                            .padding(.horizontal, 14)
                            .padding(.bottom, 8)
                    }
                }

                SettingsCard(title: L10n.tr("版本与软件更新", "版本與軟體更新", "Software Updates"), icon: "arrow.triangle.2.circlepath") {
                    SettingsSwitchRow(
                        title: L10n.tr("自动检查新版本", "自動檢查新版本", "Automatically Check for Updates"),
                        inspectorNote: L10n.tr(
                            "每 24 小时通过 GitHub Releases 接口静默比对一次语义化版本号，零遥测、不上传任何用户信息。",
                            "每 24 小時透過 GitHub Releases 介面靜默比對一次版本號，不收集任何個人資料。",
                            "Checks published GitHub Releases at most once every 24 hours with zero user telemetry."
                        ),
                        isOn: $engine.settings.autoCheckUpdates,
                        ui: ui
                    )

                    CardDivider()

                    HStack(spacing: 10) {
                        Text(L10n.tr("GitHub 更新源", "GitHub 更新來源", "GitHub Repository"))
                            .font(.system(size: 13))
                        Spacer()
                        TextField(
                            L10n.tr("用户名/StageShield", "使用者名稱/StageShield", "owner/StageShield"),
                            text: $engine.settings.githubRepoSlug
                        )
                        .textFieldStyle(.roundedBorder)
                        .frame(width: 210)

                        Button(ui.isCheckingUpdate
                               ? L10n.tr("检查中…", "檢查中…", "Checking…")
                               : L10n.tr("检查更新", "檢查更新", "Check Now")) {
                            engine.checkForUpdates(isUserInitiated: true)
                        }
                        .controlSize(.small)
                        .disabled(ui.isCheckingUpdate)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .onHover { hovering in
                        ui.updateHoverNote(
                            L10n.tr(
                                "将项目发布至 GitHub 并创建 Release 后，填入「用户名/StageShield」（也可在打包前写入 build.sh）即可支持在线检测更新。",
                                "將專案發佈至 GitHub 並建立 Release 後，填入「使用者名稱/StageShield」即可支援線上檢測更新。",
                                "Enter your 'owner/StageShield' GitHub repository path after publishing releases to enable one-click update checks."
                            ),
                            isHovering: hovering
                        )
                    }

                    if let statusMsg = ui.updateStatusMessage {
                        HStack {
                            Text(statusMsg)
                                .font(.system(size: 11.5))
                                .foregroundColor(ui.availableReleaseURL != nil ? .green : .secondary)
                            Spacer()
                            if let url = ui.availableReleaseURL {
                                Button(L10n.tr("前往下载新版", "前往下載新版", "Download Update")) {
                                    NSWorkspace.shared.open(url)
                                }
                                .controlSize(.small)
                            }
                        }
                        .padding(.horizontal, 14)
                        .padding(.bottom, 10)
                    }
                }
            }
            .padding(4)
        }
    }
}

// MARK: - Tab 2：屏幕
private struct DisplaysSettingsTab: View {
    @ObservedObject var engine: PresentationEngine
    @ObservedObject var ui: SettingsUIState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SettingsCard(title: L10n.tr("净化屏幕范围", "淨化螢幕範圍", "Target Display Scope"), icon: "rectangle.on.rectangle") {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack {
                            Text(L10n.tr("开启演示时净化的目标显示器", "開啟簡報時淨化的目標螢幕", "Clean Display Scope"))
                                .font(.system(size: 13, weight: .medium))
                            Spacer()
                            Button(L10n.tr("刷新显示器", "重新整理螢幕", "Refresh")) {
                                engine.refreshDisplays()
                            }
                            .controlSize(.small)
                        }

                        Picker("", selection: $engine.settings.screenScope) {
                            Text(L10n.tr("全部屏幕（所有显示器统一净场）", "全部螢幕（所有螢幕統一淨場）", "All Displays (Global Clean)"))
                                .tag(ScreenScope.allScreens)
                            ForEach(engine.connectedDisplays) { disp in
                                Text("\(L10n.tr("仅净化：", "僅淨化：", "Only Clean: "))\(disp.displayLabel)")
                                    .tag(ScreenScope.singleDisplay(displayID: disp.displayID, fallbackName: disp.name))
                            }
                        }
                        .pickerStyle(.radioGroup)
                        .labelsHidden()
                    }
                    .padding(14)
                    .onHover { hovering in
                        ui.updateHoverNote(
                            L10n.tr(
                                "与菜单栏快捷面板实时同步：双屏开会或带 iPad 随航演讲时，选择「仅净化某块屏幕」可原封不动保留另一块副屏上的讲稿窗口与原壁纸。",
                                "與選單列快捷面板即時同步：雙螢幕開會或搭配 iPad 並行時，選擇單一螢幕可原封不動保留另一塊副螢幕上的講稿與原桌布。",
                                "Synced live with the menu bar popover: selecting a single screen leaves speaker notes and wallpapers on your secondary monitor untouched."
                            ),
                            isHovering: hovering
                        )
                    }
                }

                SettingsCard(title: L10n.tr("桌面元素与窗口", "桌面元素與視窗", "Desktop & Windows"), icon: "menubar.dock.rectangle") {
                    SettingsSwitchRow(
                        title: L10n.tr("隐藏桌面图标", "隱藏桌面圖示", "Hide Desktop Icons"),
                        inspectorNote: L10n.tr(
                            "直接调用现代 macOS WindowManager 原生接口秒隐桌面文件图标，无需重启 Finder，绝不闪屏或打断文件传输。",
                            "直接呼叫現代 macOS WindowManager 原生介面秒隱桌面圖示，無需重啟 Finder。",
                            "Instantly hides desktop files via macOS WindowManager without restarting Finder or interrupting file copies."
                        ),
                        isOn: $engine.settings.hideDesktopIcons,
                        ui: ui
                    )

                    CardDivider()

                    SettingsSwitchRow(
                        title: L10n.tr("隐藏桌面与台前调度小组件", "隱藏桌面與幕前管理小工具", "Hide Desktop & Stage Manager Widgets"),
                        inspectorNote: L10n.tr(
                            "隐藏桌面上的日历、待办事项、相册回忆等所有小组件，防止个人日程与照片在共享屏幕时意外曝光。",
                            "隱藏桌面上的行事曆、待辦事項與相簿小工具，防止個人日程與相片意外曝光。",
                            "Hides Desktop and Stage Manager widgets so personal calendar events, notes, and photo widgets stay private."
                        ),
                        isOn: $engine.settings.hideDesktopWidgets,
                        ui: ui
                    )

                    CardDivider()

                    SettingsSwitchRow(
                        title: L10n.tr("隐藏非放行名单的活动窗口", "隱藏非放行名單的活動視窗", "Hide Non-Whitelisted Active Windows"),
                        subtitle: L10n.tr("精确记录隐藏快照，退出演示绝不乱弹原本隐藏的后台窗口", "精確記錄快照，結束簡報絕不亂彈原本隱藏的背景視窗", "Restores exact pre-presentation visibility without unhiding background apps"),
                        inspectorNote: L10n.tr(
                            "解决了老版 Pliim 退出演示时把所有后台隐藏软件一股脑弹出来的痛点：只恢复本次被 StageShield 隐藏的窗口。",
                            "只恢復本次被 StageShield 隱藏的視窗，你事先藏在背景的軟體依然保持隱藏。",
                            "Snapshots exact window visibility and unhides only the apps StageShield hid when Presentation Mode started."
                        ),
                        isOn: $engine.settings.hideActiveApps,
                        ui: ui
                    )
                }

                SettingsCard(title: L10n.tr("演示净场壁纸", "簡報淨場桌布", "Presentation Wallpaper"), icon: "photo") {
                    SettingsSwitchRow(
                        title: L10n.tr("切换演示净场壁纸", "切換簡報淨場桌布", "Switch to Clean Presentation Wallpaper"),
                        inspectorNote: L10n.tr(
                            "为每一块显示器独立建立壁纸与缩放属性快照，退出演示时逐屏精准还原各自原本的壁纸。",
                            "為每一塊螢幕獨立建立桌布快照，結束簡報時逐螢幕精準還原各自原本的桌布。",
                            "Captures per-display wallpaper snapshots and restores each monitor's individual wallpaper on exit."
                        ),
                        isOn: $engine.settings.changeWallpaper,
                        ui: ui
                    )

                    if engine.settings.changeWallpaper {
                        CardDivider()

                        HStack(spacing: 10) {
                            Text(L10n.tr("壁纸风格", "桌布風格", "Wallpaper Style"))
                                .font(.system(size: 13))
                            Spacer()
                            if engine.settings.wallpaperStyle == .customImage {
                                Text(engine.settings.customWallpaperPath.isEmpty
                                     ? L10n.tr("未选择图片", "未選擇圖片", "None selected")
                                     : (engine.settings.customWallpaperPath as NSString).lastPathComponent)
                                    .font(.system(size: 11.5))
                                    .foregroundColor(.secondary)
                                    .lineLimit(1)
                                    .frame(maxWidth: 140)
                                Button(L10n.tr("浏览…", "瀏覽…", "Browse…")) {
                                    pickCustomWallpaper()
                                }
                                .controlSize(.small)
                            }
                            Picker("", selection: $engine.settings.wallpaperStyle) {
                                ForEach(WallpaperStyle.allCases) { style in
                                    Text(style.title).tag(style)
                                }
                            }
                            .labelsHidden()
                            .frame(width: 200)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)
                    }
                }
            }
            .padding(4)
        }
    }

    private func pickCustomWallpaper() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = false
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.image]
        if panel.runModal() == .OK, let url = panel.url {
            engine.settings.customWallpaperPath = url.path
        }
    }
}

// MARK: - Tab 3：应用与 Dock
private struct AppRulesSettingsTab: View {
    @ObservedObject var engine: PresentationEngine
    @ObservedObject var ui: SettingsUIState

    private var filteredApps: [InstalledAppInfo] {
        engine.installedApps.filter { $0.matches(query: ui.searchText) }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Picker("", selection: $ui.ruleModeTab) {
                Text(L10n.tr(
                    "私密封锁与放行权限 · 已封锁 \(engine.settings.blockedBundleIDs.count)",
                    "私密封鎖與放行權限 · 已封鎖 \(engine.settings.blockedBundleIDs.count)",
                    "Private App Shield · \(engine.settings.blockedBundleIDs.count) Blocked"
                )).tag(0)
                Text(L10n.tr(
                    "全新演示 Dock 保留名单 · 已保留 \(engine.settings.allowedDockBundleIDs.count)",
                    "全新簡報 Dock 保留名單 · 已保留 \(engine.settings.allowedDockBundleIDs.count)",
                    "Clean Presentation Dock · \(engine.settings.allowedDockBundleIDs.count) Kept"
                )).tag(1)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            if ui.ruleModeTab == 0 {
                blockedAppsConfigCard
            } else {
                cleanDockConfigCard
            }

            HStack(spacing: 8) {
                TextField(
                    L10n.tr(
                        "搜索应用名称（如：微信 / 照片 / 备忘录 / Keynote）…",
                        "搜尋應用名稱（如：微信 / 相片 / 備忘錄 / Keynote）…",
                        "Search apps (e.g. WeChat, Photos, Notes, Keynote)…"
                    ),
                    text: $ui.searchText
                )
                .textFieldStyle(.roundedBorder)

                if ui.ruleModeTab == 0 {
                    Button(L10n.tr("全部放行", "全部放行", "Allow All")) { engine.unblockAllApps() }
                    Button(L10n.tr("全部封锁", "全部封鎖", "Block All")) { engine.blockAllApps() }
                    Button(L10n.tr("恢复预设", "恢復預設", "Reset")) { engine.resetDefaultBlockedApps() }
                } else {
                    Button(L10n.tr("全部保留", "全部保留", "Keep All")) { engine.allowAllDockApps() }
                    Button(L10n.tr("全部隐藏", "全部隱藏", "Hide All")) { engine.clearAllDockApps() }
                    Button(L10n.tr("恢复预设", "恢復預設", "Reset")) { engine.resetDefaultAllowedDockApps() }
                }
            }

            List(filteredApps) { app in
                HStack(spacing: 10) {
                    Image(nsImage: NSWorkspace.shared.icon(forFile: app.path))
                        .resizable()
                        .frame(width: 26, height: 26)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(app.displayName)
                            .font(.system(size: 13, weight: .medium))
                        Text(app.bundleID)
                            .font(.system(size: 10.5))
                            .foregroundColor(.secondary)
                    }

                    Spacer()

                    if ui.ruleModeTab == 0 {
                        let isAllowed = !engine.settings.blockedBundleIDs.contains(app.bundleID)
                        StatusPillSwitch(
                            isOn: isAllowed,
                            onLabel: L10n.tr("放行", "放行", "Allowed"),
                            offLabel: L10n.tr("已封锁", "已封鎖", "Blocked"),
                            onSymbol: "checkmark.circle.fill",
                            offSymbol: "lock.fill",
                            onColor: Color(nsColor: .systemGreen),
                            offColor: Color(nsColor: .systemRed),
                            action: {
                                if isAllowed {
                                    engine.settings.blockedBundleIDs.insert(app.bundleID)
                                    engine.settings.allowedDockBundleIDs.remove(app.bundleID)
                                } else {
                                    engine.settings.blockedBundleIDs.remove(app.bundleID)
                                }
                            }
                        )
                    } else {
                        let keepInDock = engine.settings.allowedDockBundleIDs.contains(app.bundleID)
                        StatusPillSwitch(
                            isOn: keepInDock,
                            onLabel: L10n.tr("保留在 Dock", "保留於 Dock", "In Dock"),
                            offLabel: L10n.tr("不保留", "不保留", "Hidden"),
                            onSymbol: "checkmark.circle.fill",
                            offSymbol: "minus.circle",
                            onColor: Color(nsColor: .systemGreen),
                            offColor: Color.secondary,
                            action: {
                                if keepInDock {
                                    engine.settings.allowedDockBundleIDs.remove(app.bundleID)
                                } else {
                                    engine.settings.allowedDockBundleIDs.insert(app.bundleID)
                                    engine.settings.blockedBundleIDs.remove(app.bundleID)
                                }
                            }
                        )
                    }
                }
                .padding(.vertical, 3)
            }
            .listStyle(.inset(alternatesRowBackgrounds: true))
            .clipShape(RoundedRectangle(cornerRadius: 10))
            .overlay(
                RoundedRectangle(cornerRadius: 10)
                    .stroke(Color.primary.opacity(0.08), lineWidth: 1)
            )
        }
        .padding(4)
    }

    private var blockedAppsConfigCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsSwitchRow(
                title: L10n.tr("启用私密软件封锁与防误触保护", "啟用私密軟體封鎖與防誤觸保護", "Enable Private App Shield"),
                subtitle: L10n.tr("绿色开关允许正常访问；红色开关在演示期间自动保护防泄露", "綠色開關允許正常存取；紅色開關在簡報期間自動防洩露", "Green = allowed; Red = protected during presentations"),
                inspectorNote: L10n.tr(
                    "防止微信、照片、通讯录、备忘录、待办事项等私密应用在投屏时被误触点开或弹出消息。",
                    "防止微信、相片、通訊錄、備忘錄、提醒事項等私密應用在投屏時被誤觸點開或彈出通知。",
                    "Prevents private apps like WeChat, Photos, Contacts, Notes, and Reminders from exposing personal data on screen."
                ),
                isOn: $engine.settings.enableBlockedAppsShield,
                ui: ui
            )

            if engine.settings.enableBlockedAppsShield {
                CardDivider()

                HStack {
                    Text(L10n.tr("封锁执行策略", "封鎖執行策略", "Protection Mode"))
                        .font(.system(size: 13))
                    Spacer()
                    Picker("", selection: $engine.settings.blockedAppMode) {
                        ForEach(BlockedAppMode.allCases) { mode in
                            Text(mode.title).tag(mode)
                        }
                    }
                    .labelsHidden()
                    .frame(width: 280)
                }
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .onHover { hovering in
                    ui.updateHoverNote(
                        L10n.tr(
                            "硬核净场（推荐）：静默退出私密软件，彻底消除 Dock 残留图标、红点角标与微信语音来电弹窗；后台保活：不退出软件，误点时毫秒级自动压回后台（按住 ⌥ 点击临时放行）。",
                            "硬核淨場（推薦）：靜默結束私密軟體，徹底消除 Dock 殘留圖示、紅點與語音彈窗；背景保活：誤點時毫秒級壓回背景（按住 ⌥ 臨時放行）。",
                            "Strict Clean quits private apps to remove Dock badges & call popups; Keep Running re-hides accidental clicks instantly (hold ⌥ to bypass)."
                        ),
                        isHovering: hovering
                    )
                }

                if engine.settings.blockedAppMode == .quitAndBlock {
                    CardDivider()
                    SettingsSwitchRow(
                        title: L10n.tr("退出演示时在后台静默恢复先前运行的私密软件", "結束簡報時在背景靜默恢復先前運行的私密軟體", "Silently Relaunch Quitted Private Apps on Exit"),
                        inspectorNote: L10n.tr(
                            "退出演示后在后台自动拉起演示前曾打开过的私密应用，并保持隐藏状态不抢焦点。",
                            "結束簡報後在背景自動拉起簡報前曾開啟過的私密應用，不搶佔視窗焦點。",
                            "Relaunches previously running private apps hidden in the background when Presentation Mode turns off."
                        ),
                        isOn: $engine.settings.reopenQuittedAppsOnExit,
                        ui: ui
                    )
                }
            }
        }
        .background(RoundedRectangle(cornerRadius: 11).fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.primary.opacity(0.08), lineWidth: 1))
    }

    private var cleanDockConfigCard: some View {
        VStack(alignment: .leading, spacing: 0) {
            SettingsSwitchRow(
                title: L10n.tr("开启演示时切换为「全新纯净 Dock」", "開啟簡報時切換為「全新純淨 Dock」", "Switch to Clean Presentation Dock"),
                subtitle: L10n.tr("自动备份日常完整 Dock，仅保留下方绿色应用，退出无损还原", "自動備份日常完整 Dock，僅保留下方綠色應用，結束無損還原", "Atomically backs up everyday Dock & keeps only Green apps below"),
                inspectorNote: L10n.tr(
                    "通过系统 cfprefsd 原子导出日常 Dock 备份（即使意外断电重启也会自动恢复），演示期间仅展示你勾选的干净工作软件。",
                    "透過系統原子匯出日常 Dock 備份（即使意外斷電重啟也會自動恢復），簡報期間僅展示勾選的工作軟體。",
                    "Exports your full everyday Dock configuration before switching, restoring automatically on exit or crash recovery."
                ),
                isOn: $engine.settings.useCleanDock,
                ui: ui
            )

            if engine.settings.useCleanDock {
                CardDivider()
                SettingsSwitchRow(
                    title: L10n.tr("同时隐藏 Dock 右侧文件夹堆栈", "同時隱藏 Dock 右側資料夾堆疊", "Hide Dock Folder Stacks"),
                    inspectorNote: L10n.tr(
                        "临时隐藏 Dock 右侧的“下载”等常驻目录堆栈，避免误点展开私人下载文件。",
                        "臨時隱藏 Dock 右側的「下載項目」等資料夾堆疊，避免誤點展開私人檔案。",
                        "Temporarily hides folder stacks such as Downloads on the right side of the Dock."
                    ),
                    isOn: $engine.settings.clearDockFolders,
                    ui: ui
                )

                CardDivider()
                SettingsSwitchRow(
                    title: L10n.tr("冻结自动隐藏 Dock", "凍結自動隱藏 Dock", "Freeze Auto-Hidden Dock"),
                    inspectorNote: L10n.tr(
                        "自动隐藏 Dock 并拉长边缘停留延迟，防止演讲移动鼠标到底部时误弹出 Dock 栏。",
                        "自動隱藏 Dock 並拉長邊緣停留延遲，防止滑鼠移到底部時誤彈出 Dock。",
                        "Auto-hides the Dock with a long hover delay so moving your cursor to the bottom screen edge won't pop it up."
                    ),
                    isOn: $engine.settings.freezeAutoHideDock,
                    ui: ui
                )
            }
        }
        .background(RoundedRectangle(cornerRadius: 11).fill(Color(nsColor: .controlBackgroundColor)))
        .overlay(RoundedRectangle(cornerRadius: 11).stroke(Color.primary.opacity(0.08), lineWidth: 1))
    }
}

// MARK: - Tab 4：音频
private struct AudioDevicesSettingsTab: View {
    @ObservedObject var engine: PresentationEngine
    @ObservedObject var ui: SettingsUIState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SettingsCard(title: L10n.tr("实时音频状态", "即時音訊狀態", "Live Audio Controls"), icon: "waveform") {
                    HStack {
                        Circle()
                            .fill(engine.isSpeakerMuted ? Color.orange : Color.green)
                            .frame(width: 9, height: 9)
                        Text(engine.isSpeakerMuted
                             ? L10n.tr("扬声器：已静音", "揚聲器：已靜音", "Speakers: Muted")
                             : L10n.tr("扬声器：正常外放中", "揚聲器：正常外放中", "Speakers: Active"))
                            .font(.system(size: 13))
                        Spacer()
                        Button(engine.isSpeakerMuted
                               ? L10n.tr("恢复外放", "恢復外放", "Unmute")
                               : L10n.tr("立即静音", "立即靜音", "Mute Now")) {
                            engine.toggleSpeakerMute()
                        }
                        .controlSize(.small)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)

                    CardDivider()

                    HStack {
                        Circle()
                            .fill(engine.isMicMuted ? Color.red : Color.green)
                            .frame(width: 9, height: 9)
                        Text(engine.isMicMuted
                             ? L10n.tr("麦克风：已硬件闭麦", "麥克風：已硬體閉麥", "Microphone: Hardware Muted")
                             : L10n.tr("麦克风：正常收音中", "麥克風：正常收音中", "Microphone: Active"))
                            .font(.system(size: 13))
                        Spacer()
                        Button(engine.isMicMuted
                               ? L10n.tr("恢复收音", "恢復收音", "Unmute")
                               : L10n.tr("立即闭麦", "立即閉麥", "Mute Mic")) {
                            engine.toggleMicMute()
                        }
                        .controlSize(.small)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .onHover { hovering in
                        ui.updateHoverNote(
                            L10n.tr(
                                "基于 macOS CoreAudio 硬件输入层静音，对 Zoom、Teams、腾讯会议与网页端会议全部实时生效。",
                                "基於 macOS CoreAudio 硬體輸入層靜音，對 Zoom、Teams、騰訊會議與網頁會議全部即時生效。",
                                "Mutes the active macOS CoreAudio input hardware directly—works across Zoom, Teams, Tencent Meeting, and browsers."
                            ),
                            isHovering: hovering
                        )
                    }
                }

                SettingsCard(title: L10n.tr("演示音量策略", "簡報音量策略", "Presentation Volume Policy"), icon: "speaker.wave.2") {
                    SettingsSwitchRow(
                        title: L10n.tr("开启演示模式时自动静音扬声器", "開啟簡報模式時自動靜音揚聲器", "Mute Speakers When Presentation Starts"),
                        inspectorNote: L10n.tr(
                            "开启演示自动静音外放，演示中途也可随时在顶部护盾面板一键恢复声音；退出演示还原原状态。",
                            "開啟簡報自動靜音外放，簡報中途也可隨時在頂部面板一鍵恢復；結束簡報還原原狀態。",
                            "Silences speakers automatically when Presentation Mode starts and restores prior mute state on exit."
                        ),
                        isOn: $engine.settings.muteSpeakers,
                        ui: ui
                    )

                    if !engine.settings.muteSpeakers {
                        CardDivider()

                        SettingsSwitchRow(
                            title: L10n.tr("锁定演示安全外放音量", "鎖定簡報安全外放音量", "Lock Safe Preset Output Volume"),
                            subtitle: L10n.tr("防止播放演示视频时音量过大炸场，退出自动恢复原音量", "防止播放影片時音量過大炸場，結束自動還原原音量", "Prevents sudden loud video playback; restores prior volume on exit"),
                            inspectorNote: L10n.tr(
                                "当演示需要播放声音时，自动将系统输出音量调整至设定百分比，退出演示恢复原本音量。",
                                "當簡報需要播放聲音時，自動將系統輸出音量調整至設定百分比，結束後恢復原本音量。",
                                "Sets output volume to your chosen percentage upon entering Presentation Mode and restores previous volume afterward."
                            ),
                            isOn: $engine.settings.usePresetPresentationVolume,
                            ui: ui
                        )

                        if engine.settings.usePresetPresentationVolume {
                            CardDivider()
                            HStack(spacing: 12) {
                                Text(L10n.tr("预设安全音量", "預設安全音量", "Safe Volume Level"))
                                    .font(.system(size: 13))
                                Spacer()
                                Slider(
                                    value: Binding(
                                        get: { Double(engine.settings.presetPresentationVolume) },
                                        set: { engine.settings.presetPresentationVolume = Int($0.rounded()) }
                                    ),
                                    in: 5...100,
                                    step: 5
                                )
                                .frame(width: 220)
                                Text("\(engine.settings.presetPresentationVolume)%")
                                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                                    .frame(width: 42, alignment: .trailing)
                            }
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                        }
                    }
                }

                SettingsCard(title: L10n.tr("演示专属设备锁定", "簡報專屬裝置鎖定", "Presentation Hardware Device Lock"), icon: "cable.connector.horizontal") {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(L10n.tr("声音输出设备", "聲音輸出裝置", "Speaker Output Device"))
                                .font(.system(size: 13))
                            Text(L10n.tr("防止插 HDMI 投影仪后声音被切到无喇叭显示器", "防止插 HDMI 投影機後聲音被切到無喇叭螢幕", "Prevents HDMI projectors without speakers from hijacking audio"))
                                .font(.system(size: 11))
                                .foregroundColor(.secondary)
                        }
                        Spacer()
                        Picker("", selection: $engine.settings.preferredOutputDeviceUID) {
                            Text(L10n.tr("保持当前设备不变", "保持目前裝置不變", "Keep Current Output"))
                                .tag("")
                            ForEach(engine.outputAudioDevices) { dev in
                                Text(dev.name).tag(dev.uid)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 230)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .onHover { hovering in
                        ui.updateHoverNote(
                            L10n.tr(
                                "零录屏敏感权限的原生 CoreAudio 硬件路由：无需劫持进程音频即可锁定输出硬件，零会议回声风险，退出自动还原。",
                                "零螢幕錄製權限的原生 CoreAudio 硬體路由：無需劫持音訊流即可鎖定輸出硬體，零回音風險。",
                                "Zero-permission native CoreAudio hardware routing—no Screen/Audio Recording permission needed and zero VoIP echo risk."
                            ),
                            isHovering: hovering
                        )
                    }

                    CardDivider()

                    HStack {
                        Text(L10n.tr("麦克风输入设备", "麥克風輸入裝置", "Microphone Input Device"))
                            .font(.system(size: 13))
                        Spacer()
                        Button(L10n.tr("刷新", "重新整理", "Refresh")) {
                            engine.refreshAudioDevicesAndStates()
                        }
                        .controlSize(.small)
                        Picker("", selection: $engine.settings.preferredInputDeviceUID) {
                            Text(L10n.tr("保持当前麦克风不变", "保持目前麥克風不變", "Keep Current Microphone"))
                                .tag("")
                            ForEach(engine.inputAudioDevices) { dev in
                                Text(dev.name).tag(dev.uid)
                            }
                        }
                        .labelsHidden()
                        .frame(width: 230)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .onHover { hovering in
                        ui.updateHoverNote(
                            L10n.tr(
                                "可指定开会或汇报时固定使用 MacBook Pro 内置麦克风阵列或桌面 USB 麦，退出演示自动切回原设备。",
                                "可指定開會或簡報時固定使用內建麥克風陣列或桌面 USB 麥克風，結束自動切回原裝置。",
                                "Locks your preferred microphone hardware while presenting and restores your previous input device on exit."
                            ),
                            isHovering: hovering
                        )
                    }
                }
            }
            .padding(4)
        }
    }
}

// MARK: - Tab 5：快捷键
private struct ShortcutsSettingsTab: View {
    @ObservedObject var engine: PresentationEngine
    @ObservedObject var ui: SettingsUIState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SettingsCard(title: L10n.tr("自定义全局快捷键", "自訂全域快捷鍵", "Custom Global Keyboard Shortcuts"), icon: "keyboard") {
                    hotKeyRow(
                        title: L10n.tr("开启 / 关闭 Presentation 模式", "開啟 / 關閉 Presentation 模式", "Toggle Presentation Mode"),
                        hoverNote: L10n.tr(
                            "点击右侧按键胶囊即可直接录制新组合键，全屏播放 Keynote 或 PPT 时也能随时一键开关。",
                            "點擊右側按鍵膠囊即可直接錄製新組合鍵，全螢幕播放簡報時也能隨時一鍵開關。",
                            "Click the key pill to record any custom shortcut. Works globally even inside full-screen slide decks."
                        ),
                        target: .presentation,
                        combo: $engine.settings.presentationHotKey,
                        defaultCombo: .defaultPresentation
                    )

                    CardDivider()

                    hotKeyRow(
                        title: L10n.tr("全局硬件级麦克风闭麦 / 恢复", "全域硬體級麥克風閉麥 / 恢復", "Global Hardware Microphone Mute"),
                        hoverNote: L10n.tr(
                            "无论焦点在哪个窗口，按下即可瞬间切断或恢复系统麦克风收音并显示顶部状态提示。",
                            "無論焦點在哪個視窗，按下即可瞬間切斷或恢復系統麥克風收音。",
                            "Instantly mutes or unmutes your active macOS microphone from any app with an on-screen HUD indicator."
                        ),
                        target: .micMute,
                        combo: $engine.settings.micMuteHotKey,
                        defaultCombo: .defaultMicMute
                    )

                    CardDivider()

                    hotKeyRow(
                        title: L10n.tr("全局扬声器静音 / 恢复", "全域揚聲器靜音 / 恢復", "Global Speaker Mute"),
                        hoverNote: L10n.tr(
                            "打开右侧开关即可启用全局外放静音热键，点击按键框可自由绑定任意顺手的组合键。",
                            "打開右側開關即可啟用全域外放靜音熱鍵，點擊按鍵框可自由綁定組合鍵。",
                            "Enable the switch on the right to activate a global speaker mute hotkey and record your preferred keys."
                        ),
                        target: .speakerMute,
                        combo: $engine.settings.speakerMuteHotKey,
                        defaultCombo: .defaultSpeakerMute
                    )

                    CardDivider()

                    HStack {
                        Text(L10n.tr("遇到按键冲突或想重新开始？", "遇到按鍵衝突或想重新開始？", "Want to reset all shortcuts?"))
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                        Spacer()
                        Button(L10n.tr("全部恢复默认快捷键", "全部恢復預設快捷鍵", "Restore All Defaults")) {
                            engine.resetAllHotKeysToDefault()
                        }
                        .controlSize(.small)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                }

                if let msg = ui.hotKeyNoticeMessage {
                    HStack(spacing: 8) {
                        Image(systemName: ui.recordingTarget != nil ? "record.circle.fill" : "checkmark.circle")
                            .foregroundColor(ui.recordingTarget != nil ? .accentColor : .secondary)
                        Text(msg)
                            .font(.system(size: 12))
                        Spacer()
                        if ui.recordingTarget != nil {
                            Button(L10n.tr("取消 (Esc)", "取消 (Esc)", "Cancel (Esc)")) {
                                engine.cancelRecordingHotKey()
                            }
                            .controlSize(.small)
                        }
                    }
                    .padding(12)
                    .background(RoundedRectangle(cornerRadius: 10).fill(Color(nsColor: .controlBackgroundColor)))
                    .overlay(RoundedRectangle(cornerRadius: 10).stroke(Color.accentColor.opacity(0.35), lineWidth: 1))
                }

                SettingsCard(title: L10n.tr("内置修饰键手势", "內建修飾鍵手勢", "Built-in Modifier Gestures"), icon: "hand.tap") {
                    HStack {
                        Text(L10n.tr("秒切演示模式", "秒切簡報模式", "Instant Presentation Toggle"))
                            .font(.system(size: 13))
                        Spacer()
                        Text(L10n.tr("按住 Option (⌥) + 单击菜单栏护盾图标", "按住 Option (⌥) + 單擊選單列護盾圖示", "Option (⌥) + Click Menu Bar Icon"))
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)

                    CardDivider()

                    HStack {
                        Text(L10n.tr("临时放行受保护应用", "臨時放行受保護應用", "Temporary Guard Bypass"))
                            .font(.system(size: 13))
                        Spacer()
                        Text(L10n.tr("后台保活模式下按住 Option (⌥) + 点击应用", "背景保活模式下按住 Option (⌥) + 點擊應用", "Option (⌥) + Click Blocked App"))
                            .font(.system(size: 12, design: .monospaced))
                            .foregroundColor(.secondary)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                }
            }
            .padding(4)
        }
    }

    private func hotKeyRow(
        title: String,
        hoverNote: String,
        target: RecordableHotKeyTarget,
        combo: Binding<HotKeyCombo>,
        defaultCombo: HotKeyCombo
    ) -> some View {
        let isRecordingThis = (ui.recordingTarget == target)
        return HStack(spacing: 10) {
            Text(title)
                .font(.system(size: 13))
                .foregroundColor(combo.wrappedValue.isEnabled ? .primary : .secondary)

            Spacer()

            Button(action: {
                if isRecordingThis {
                    engine.cancelRecordingHotKey()
                } else {
                    engine.beginRecordingHotKey(for: target)
                }
            }) {
                Text(isRecordingThis
                     ? L10n.tr("按下新快捷键…", "按下新快捷鍵…", "Press keys…")
                     : combo.wrappedValue.displayString)
                    .font(.system(size: 12, weight: .semibold, design: .monospaced))
                    .foregroundColor(isRecordingThis ? .white : (combo.wrappedValue.isEnabled ? .primary : .secondary))
                    .frame(minWidth: 108)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 4)
                    .background(
                        RoundedRectangle(cornerRadius: 7)
                            .fill(isRecordingThis ? Color.accentColor : Color.primary.opacity(0.06))
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 7)
                            .stroke(isRecordingThis ? Color.accentColor : Color.primary.opacity(0.14), lineWidth: 1)
                    )
            }
            .buttonStyle(.plain)

            Button(L10n.tr("重置", "重置", "Reset")) {
                if isRecordingThis {
                    engine.cancelRecordingHotKey()
                }
                combo.wrappedValue = defaultCombo
            }
            .controlSize(.small)

            Toggle(
                "",
                isOn: Binding(
                    get: { combo.wrappedValue.isEnabled },
                    set: { enabled in
                        var updated = combo.wrappedValue
                        updated.isEnabled = enabled
                        combo.wrappedValue = updated
                    }
                )
            )
            .toggleStyle(.switch)
            .controlSize(.small)
            .labelsHidden()
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .contentShape(Rectangle())
        .onHover { hovering in
            ui.updateHoverNote(hoverNote, isHovering: hovering)
        }
    }
}

// MARK: - Tab 6：访达与勿扰
private struct FinderAndFocusSettingsTab: View {
    @ObservedObject var engine: PresentationEngine
    @ObservedObject var ui: SettingsUIState

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                SettingsCard(title: L10n.tr("Finder 隐私保护", "Finder 私隱保護", "Finder Privacy Shield"), icon: "folder") {
                    SettingsSwitchRow(
                        title: L10n.tr("屏蔽 Finder「最近使用」并接管新建窗口", "屏蔽 Finder「最近項目」並接管新增視窗", "Shield Finder 'Recents' & Redirect New Windows"),
                        subtitle: L10n.tr("同时临时清空打开/上传文件框里的“最近访问目录”", "同時臨時清空檔案對話框中的「最近使用過的位置」", "Also clears Open/Save dialog recent places while presenting"),
                        inspectorNote: L10n.tr(
                            "开启演示时自动将新建 Finder 窗口及正停留在「最近使用」的窗口跳回安全目录，并备份清空 NSNavRecentPlaces，退出演示完整还原。",
                            "開啟簡報時自動將新增 Finder 視窗及停留在「最近項目」的視窗跳回安全目錄，結束簡報完整還原。",
                            "Redirects new and open Finder 'Recents' windows to your safe folder and restores your original Finder preferences on exit."
                        ),
                        isOn: $engine.settings.shieldFinderRecents,
                        ui: ui
                    )

                    if engine.settings.shieldFinderRecents {
                        CardDivider()

                        HStack {
                            Text(L10n.tr("演示安全默认目录", "簡報安全預設目錄", "Safe Presentation Folder"))
                                .font(.system(size: 13))
                            Spacer()
                            Text(engine.settings.finderSafeFolderPath)
                                .font(.system(size: 11.5))
                                .foregroundColor(.secondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                                .frame(maxWidth: 280, alignment: .trailing)
                            Button(L10n.tr("更改…", "更改…", "Change…")) {
                                pickSafeFinderFolder()
                            }
                            .controlSize(.small)
                        }
                        .padding(.horizontal, 14)
                        .padding(.vertical, 9)

                        CardDivider()

                        SettingsSwitchRow(
                            title: L10n.tr("演示期间自动收起 Finder 窗口左侧边栏", "簡報期間自動收起 Finder 視窗左側邊欄", "Auto-Collapse Finder Left Sidebar"),
                            inspectorNote: L10n.tr(
                                "临时折叠 Finder 窗口侧边栏，避免投屏时观众扫到侧边栏里的“最近使用”入口及私人收藏夹名称。",
                                "臨時折疊 Finder 視窗側邊欄，避免投屏時觀眾看到側邊欄裡的私人喜好項目名稱。",
                                "Collapses Finder's sidebar while presenting so sidebar favorites and Recents stay hidden."
                            ),
                            isOn: $engine.settings.collapseFinderSidebar,
                            ui: ui
                        )
                    }
                }

                SettingsCard(title: L10n.tr("macOS 专注模式与横幅通知", "macOS 專注模式與橫幅通知", "macOS Focus Mode & Notifications"), icon: "moon.fill") {
                    SettingsSwitchRow(
                        title: L10n.tr("开启演示时自动激活专注模式（免打扰）", "開啟簡報時自動啟用專注模式（勿擾模式）", "Enable macOS Focus / Do Not Disturb"),
                        inspectorNote: L10n.tr(
                            "拦截屏幕右上角所有系统通知横幅；若电脑意外没电关机，下次启动也会自动解除残留的勿扰状态。",
                            "攔截螢幕右上角所有系統通知橫幅；若意外關機，下次啟動也會自動解除殘留勿擾狀態。",
                            "Blocks all macOS notification banners during presentations, with crash-safe recovery on next launch."
                        ),
                        isOn: $engine.settings.enableFocusMode,
                        ui: ui
                    )

                    CardDivider()

                    HStack(spacing: 10) {
                        Label(
                            engine.focusStatus.onReady
                                ? L10n.tr("开启指令已就绪", "開啟捷徑已就緒", "ON Ready")
                                : L10n.tr("待加载开启指令", "待載入開啟捷徑", "ON Missing"),
                            systemImage: engine.focusStatus.onReady ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                        )
                        .font(.system(size: 12))
                        .foregroundColor(engine.focusStatus.onReady ? .green : .orange)

                        Label(
                            engine.focusStatus.offReady
                                ? L10n.tr("关闭指令已就绪", "關閉捷徑已就緒", "OFF Ready")
                                : L10n.tr("待加载关闭指令", "待載入關閉捷徑", "OFF Missing"),
                            systemImage: engine.focusStatus.offReady ? "checkmark.circle.fill" : "exclamationmark.triangle.fill"
                        )
                        .font(.system(size: 12))
                        .foregroundColor(engine.focusStatus.offReady ? .green : .orange)

                        Spacer()

                        if !(engine.focusStatus.onReady && engine.focusStatus.offReady) {
                            Button(L10n.tr(
                                "⚡ 一键自动加载快捷指令文件",
                                "⚡ 一鍵自動載入捷徑檔案",
                                "⚡ Auto-Load Shortcut Files"
                            )) {
                                engine.oneClickInstallFocusShortcuts()
                            }
                            .controlSize(.small)
                            .disabled(ui.isImportingShortcuts)
                        }

                        Button(L10n.tr("重新检测", "重新偵測", "Re-check")) {
                            engine.refreshFocusShortcutsStatus()
                        }
                        .controlSize(.small)
                    }
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .onHover { hovering in
                        ui.updateHoverNote(
                            L10n.tr(
                                "无需手写快捷指令：点击「⚡ 一键自动加载快捷指令文件」，软件会在本机自动生成并签名 .shortcut 文件唤起系统导入框，只需点两下「添加快捷指令」即永久生效。",
                                "無需手寫捷徑：點擊按鈕後軟體會在本機自動產生並簽署 .shortcut 檔案喚起匯入框，只需點兩下「加入捷徑」即永久生效。",
                                "Generates and locally signs the .shortcut files so you only click 'Add Shortcut' twice—zero manual scripting."
                            ),
                            isHovering: hovering
                        )
                    }

                    if let msg = ui.shortcutImportMessage {
                        Text(msg)
                            .font(.system(size: 11.5))
                            .foregroundColor((engine.focusStatus.onReady && engine.focusStatus.offReady) ? .green : .secondary)
                            .padding(.horizontal, 14)
                            .padding(.bottom, 10)
                    }
                }
            }
            .padding(4)
        }
    }

    private func pickSafeFinderFolder() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = false
        panel.canChooseDirectories = true
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        if panel.runModal() == .OK, let url = panel.url {
            engine.settings.finderSafeFolderPath = url.path
        }
    }
}
