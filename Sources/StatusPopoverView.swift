import SwiftUI
import Combine
import AppKit

// MARK: - 现代 macOS 控制中心风格菜单栏弹出面板（替代传统纯文字老派菜单）
struct StatusPopoverView: View {
    @ObservedObject var engine: PresentationEngine
    let onOpenSettings: () -> Void
    let onQuit: () -> Void

    var body: some View {
        VStack(spacing: 12) {
            // 1. 顶部核心演示护盾总控大卡片
            heroPresentationCard

            // 2. 双列控制中心快捷磁贴：扬声器静音 & 麦克风硬件闭麦
            HStack(spacing: 10) {
                quickAudioTile(
                    isActive: engine.isSpeakerMuted,
                    activeColor: Color(nsColor: .systemOrange),
                    symbol: engine.isSpeakerMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                    title: L10n.tr("扬声器", "揚聲器", "Speakers"),
                    subtitle: engine.isSpeakerMuted
                        ? L10n.tr("已静音", "已靜音", "Muted")
                        : L10n.tr("正常外放", "正常外放", "Active"),
                    badge: engine.settings.speakerMuteHotKey.isEnabled
                        ? engine.settings.speakerMuteHotKey.displayString
                        : nil,
                    action: { engine.toggleSpeakerMute() }
                )

                quickAudioTile(
                    isActive: engine.isMicMuted,
                    activeColor: Color(nsColor: .systemRed),
                    symbol: engine.isMicMuted ? "mic.slash.fill" : "mic.fill",
                    title: L10n.tr("麦克风", "麥克風", "Microphone"),
                    subtitle: engine.isMicMuted
                        ? L10n.tr("已硬件闭麦", "已硬體閉麥", "Muted")
                        : L10n.tr("收音中", "收音中", "Active"),
                    badge: engine.settings.micMuteHotKey.isEnabled
                        ? engine.settings.micMuteHotKey.displayString
                        : nil,
                    action: { engine.toggleMicMute() }
                )
            }

            // 3. 净化屏幕范围现代卡片选择器
            displayScopeCard

            // 4. 底部工具栏（版本号 + 设置 + 退出）
            HStack(spacing: 10) {
                Text("StageShield v\(UpdateChecker.currentAppVersion)")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)

                Spacer()

                Button(action: onOpenSettings) {
                    HStack(spacing: 4) {
                        Image(systemName: "gearshape.fill")
                            .font(.system(size: 11.5))
                        Text(L10n.tr("设置", "設定", "Settings"))
                            .font(.system(size: 12, weight: .medium))
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(Color.primary.opacity(0.07))
                    )
                }
                .buttonStyle(.plain)

                Button(action: onQuit) {
                    HStack(spacing: 4) {
                        Image(systemName: "power")
                            .font(.system(size: 11))
                        Text(L10n.tr("退出", "結束", "Quit"))
                            .font(.system(size: 12, weight: .medium))
                    }
                    .foregroundColor(.secondary)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .background(
                        Capsule()
                            .fill(Color.primary.opacity(0.05))
                    )
                }
                .buttonStyle(.plain)
            }
            .padding(.top, 2)
        }
        .padding(14)
        .frame(width: 324)
    }

    // MARK: 顶部演示模式主控英雄卡片
    private var heroPresentationCard: some View {
        let active = engine.isPresenting
        let greenAccent = Color(nsColor: .systemGreen)

        return Button(action: {
            engine.togglePresentationMode()
        }) {
            HStack(spacing: 12) {
                ZStack {
                    Circle()
                        .fill(active ? Color.white.opacity(0.22) : Color.accentColor.opacity(0.15))
                        .frame(width: 40, height: 40)

                    Image(systemName: active ? "checkmark.shield.fill" : "shield.lefthalf.filled")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundColor(active ? .white : .accentColor)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(active
                         ? L10n.tr("演示护盾已开启", "簡報護盾已開啟", "Presentation Active")
                         : L10n.tr("开启演示模式", "開啟簡報模式", "Presentation Mode"))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundColor(active ? .white : .primary)

                    Text(active
                         ? L10n.tr("隐私已保护 · 点击恢复日常桌面", "私隱已保護 · 點擊恢復日常桌面", "Privacy active · Click to restore")
                         : L10n.tr("一键净化桌面、Dock 与私密通知", "一鍵淨化桌面、Dock 與私密通知", "One click to clean desktop & privacy"))
                        .font(.system(size: 11))
                        .foregroundColor(active ? Color.white.opacity(0.86) : .secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 4)

                if engine.settings.presentationHotKey.isEnabled {
                    Text(engine.settings.presentationHotKey.displayString)
                        .font(.system(size: 11, weight: .semibold, design: .monospaced))
                        .foregroundColor(active ? .white : .secondary)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 3)
                        .background(
                            RoundedRectangle(cornerRadius: 6)
                                .fill(active ? Color.white.opacity(0.20) : Color.primary.opacity(0.07))
                        )
                }
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 13)
                    .fill(
                        active
                            ? LinearGradient(
                                colors: [greenAccent, greenAccent.opacity(0.82)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                              )
                            : LinearGradient(
                                colors: [
                                    Color(nsColor: .controlBackgroundColor),
                                    Color(nsColor: .controlBackgroundColor).opacity(0.9)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                              )
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 13)
                    .stroke(active ? Color.white.opacity(0.25) : Color.primary.opacity(0.08), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 双列控制中心快捷磁贴
    private func quickAudioTile(
        isActive: Bool,
        activeColor: Color,
        symbol: String,
        title: String,
        subtitle: String,
        badge: String?,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 10) {
                ZStack {
                    Circle()
                        .fill(isActive ? activeColor : Color.primary.opacity(0.08))
                        .frame(width: 32, height: 32)

                    Image(systemName: symbol)
                        .font(.system(size: 14, weight: .semibold))
                        .foregroundColor(isActive ? .white : .primary)
                }

                VStack(alignment: .leading, spacing: 1) {
                    Text(title)
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundColor(.primary)
                        .lineLimit(1)

                    Text(subtitle)
                        .font(.system(size: 10.5))
                        .foregroundColor(isActive ? activeColor : .secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .frame(maxWidth: .infinity)
            .background(
                RoundedRectangle(cornerRadius: 11)
                    .fill(isActive ? activeColor.opacity(0.12) : Color(nsColor: .controlBackgroundColor))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11)
                    .stroke(isActive ? activeColor.opacity(0.35) : Color.primary.opacity(0.08), lineWidth: 1)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    // MARK: 净化屏幕范围现代卡片
    private var displayScopeCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 5) {
                Image(systemName: "rectangle.on.rectangle")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                Text(L10n.tr("净化屏幕范围", "淨化螢幕範圍", "TARGET DISPLAY SCOPE"))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundColor(.secondary)
                Spacer()
            }
            .padding(.horizontal, 4)

            VStack(spacing: 4) {
                scopeOptionRow(
                    isSelected: engine.settings.screenScope == .allScreens,
                    icon: "display.2",
                    title: L10n.tr("全部屏幕", "全部螢幕", "All Displays"),
                    detail: L10n.tr("全局净场", "全域淨場", "Global"),
                    action: {
                        engine.settings.screenScope = .allScreens
                    }
                )

                ForEach(engine.connectedDisplays) { disp in
                    let selected: Bool = {
                        if case .singleDisplay(let id, _) = engine.settings.screenScope {
                            return id == disp.displayID
                        }
                        return false
                    }()
                    let iconName = disp.name.lowercased().contains("retina") || disp.name.lowercased().contains("macbook")
                        ? "laptopcomputer"
                        : "display"
                    let tagText = disp.isMain
                        ? "\(L10n.tr("主屏", "主螢幕", "Main")) · \(disp.resolutionText)"
                        : disp.resolutionText

                    scopeOptionRow(
                        isSelected: selected,
                        icon: iconName,
                        title: "\(L10n.tr("仅净化：", "僅淨化：", "Only: "))\(disp.name)",
                        detail: tagText,
                        action: {
                            engine.settings.screenScope = .singleDisplay(displayID: disp.displayID, fallbackName: disp.name)
                        }
                    )
                }
            }
            .padding(6)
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

    private func scopeOptionRow(
        isSelected: Bool,
        icon: String,
        title: String,
        detail: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: icon)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundColor(isSelected ? .accentColor : .secondary)
                    .frame(width: 18)

                Text(title)
                    .font(.system(size: 12.5, weight: isSelected ? .semibold : .regular))
                    .foregroundColor(.primary)
                    .lineLimit(1)

                Spacer(minLength: 4)

                Text(detail)
                    .font(.system(size: 10.5))
                    .foregroundColor(.secondary)
                    .lineLimit(1)

                Image(systemName: isSelected ? "checkmark.circle.fill" : "circle")
                    .font(.system(size: 13))
                    .foregroundColor(isSelected ? .accentColor : Color.secondary.opacity(0.35))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 6)
            .background(
                RoundedRectangle(cornerRadius: 8)
                    .fill(isSelected ? Color.accentColor.opacity(0.12) : Color.clear)
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
