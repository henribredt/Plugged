import SwiftUI

struct MenuState: Equatable {
    var installed = false
    var enabled = false
    var login = false
    var title = "Install helper"
    var detail = "Enable closed-lid mode."
    var symbol = "powerplug"
    var active = false

    static func read(installed: Bool, enabled: Bool, login: Bool, status: String, age: TimeInterval) -> Self {
        var result = Self(installed: installed, enabled: enabled && installed, login: login)
        guard installed else { return result }
        let fields = status.split(whereSeparator: { $0.isWhitespace })
        switch (fields.first, fields.last) {
        case _ where abs(age) > 12:
            result.title = "Helper unavailable"
            result.detail = "Sleep status unconfirmed."
            result.symbol = "exclamationmark.triangle"
        case ("AC", "active") where enabled && fields.count == 2:
            result.title = "Keep Awake is on"
            result.detail = "Stays awake with the lid closed."
            result.symbol = "bolt.fill"
            result.active = true
        case (_, "external"):
            result.title = "Sleep disabled"
            result.detail = "Another setting is active."
        case ("battery", "idle") where enabled:
            result.title = "On battery"
            result.detail = "Resumes when plugged in."
            result.symbol = "battery.50"
        case (_, "idle") where !enabled:
            result.title = "Keep Awake is off"
            result.detail = "Your Mac can sleep normally."
        case (_, "idle"), (_, "active"), (_, "acquire"), (_, "release"):
            result.title = enabled ? "Turning on…" : "Turning off…"
            result.detail = "Checking sleep settings."
        default:
            result.title = "Check power helper"
            result.detail = "Sleep status unconfirmed."
            result.symbol = "exclamationmark.triangle"
        }
        return result
    }
}

final class MenuModel: ObservableObject {
    @Published var state = MenuState()
    @Published var visible = false
}

private struct Laptop: View {
    let active: Bool
    let visible: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced

    private static let unlit = Image(nsImage: NSImage(named: "Inactive")!)
    private static let lit = Image(nsImage: NSImage(named: "Awake")!)

    var body: some View {
        ZStack {
            Self.unlit.resizable()
            Self.lit.resizable()
                .opacity(active ? 1 : 0)
                .animation(reduced ? nil : .easeInOut(duration: 0.3), value: active)
            if active && visible && !reduced {
                TimelineView(.animation(minimumInterval: 1.0 / 24)) { time in
                    let phase = time.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 5)
                    RadialGradient(colors: [.white, .white.opacity(0.5), .clear],
                                   center: .center, startRadius: 0, endRadius: 35)
                        .offset(y: -5)
                        .opacity(0.20 + 0.16 * sin(phase * 2 * .pi / 5))
                }
            }
        }
        .frame(width: 200, height: 200)
        .shadow(color: .black.opacity(0.23), radius: 4, y: 3)
        .frame(height: 101)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct PowerStyle: ButtonStyle {
    static let diameter: CGFloat = 46
    let enabled: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced

    @ViewBuilder private var surface: some View {
        let colors: [Color] = enabled
            ? [Color(red: 0.32, green: 0.70, blue: 1), .blue, Color(red: 0.03, green: 0.31, blue: 0.82)]
            : [.gray, Color(white: 0.32), Color(white: 0.22)]
        let disc = Circle().fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
        if #available(macOS 26, *) {
            disc.glassEffect(.regular.tint(enabled ? .blue.opacity(0.45) : .gray.opacity(0.25)).interactive(), in: Circle())
        } else {
            disc.overlay(Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.8), .clear, .white.opacity(0.35)], startPoint: .top, endPoint: .bottom)))
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 21, weight: .semibold))
            .foregroundStyle(.white)
            .frame(width: Self.diameter, height: Self.diameter)
            .background(surface)
            .background(Circle().fill(.black.opacity(0.35)).padding(-3))
            .contentShape(Circle())
            .scaleEffect(configuration.isPressed && !reduced ? 0.94 : 1)
            .animation(reduced ? nil : .easeOut(duration: 0.13), value: configuration.isPressed)
    }
}

private struct MenuRow: View {
    let title: String
    let icon: String
    var checked: Bool? = nil
    var quit = false
    let action: () -> Void
    @State private var hovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 10) {
                Image(systemName: icon)
                    .frame(width: 17)
                    .foregroundStyle(.white.opacity(hovered ? 1 : 0.74))
                    .accessibilityHidden(true)
                Text(title)
                Spacer()
                if checked == true {
                    Image(systemName: "checkmark").fontWeight(.semibold).accessibilityHidden(true)
                }
                if quit { Text("⌘Q").foregroundStyle(.secondary).accessibilityHidden(true) }
            }
            .font(.system(size: 14))
            .foregroundStyle(.white.opacity(hovered ? 1 : 0.93))
            .padding(.horizontal, 15)
            .frame(height: 36)
            .background(RoundedRectangle(cornerRadius: 8).fill(hovered ? Color.blue : .clear))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { hovered = $0 }
        .accessibilityValue(checked.map { $0 ? "On" : "Off" } ?? "")
    }
}

struct MenuView: View {
    @ObservedObject var model: MenuModel
    let change: () -> Void
    let loginToggle: () -> Void
    let uninstall: () -> Void
    let quit: () -> Void

    var body: some View {
        let s = model.state
        let label = s.installed ? "Stay Awake When Plugged In" : "Install Power Helper…"
        VStack(spacing: 0) {
            Laptop(active: s.active, visible: model.visible)
                .padding(.top, 15).padding(.bottom, 24)
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 4) {
                    Text(s.title).font(.system(size: 18, weight: .semibold))
                    Text(s.detail).font(.system(size: 13))
                        .foregroundStyle(Color(white: 0.81)).fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
                Button(action: change) { Image(systemName: "power") }
                    .buttonStyle(PowerStyle(enabled: s.enabled))
                    .accessibilityLabel(label)
                    .accessibilityValue(s.enabled ? "On" : "Off")
                    .help(label)
            }
            .padding(.horizontal, 15)
            .frame(height: 90)
            .background(RoundedRectangle(cornerRadius: PowerStyle.diameter / 2, style: .circular)
                .fill(Color(red: 0.095, green: 0.105, blue: 0.125)))
            .padding(.bottom, 10)
            MenuRow(title: "Open at Login", icon: "person.crop.circle", checked: s.login, action: loginToggle)
            if s.installed {
                MenuRow(title: "Uninstall Power Helper…", icon: "trash", action: uninstall)
            }
            MenuRow(title: "Quit Menu Only", icon: "rectangle.portrait.and.arrow.right", quit: true, action: quit)
                .keyboardShortcut("q")
        }
        .padding(10)
        .frame(width: 354)
        .background(LinearGradient(colors: [Color(red: 0.205, green: 0.21, blue: 0.235), Color(red: 0.145, green: 0.15, blue: 0.175)], startPoint: .topLeading, endPoint: .bottomTrailing))
        .foregroundStyle(.white)
        .environment(\.colorScheme, .dark)
    }
}
