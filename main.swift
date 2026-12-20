import Cocoa
import IOKit
import IOKit.ps
import SwiftUI

let folder = "/Library/Application Support/Plugged"
let daemon = "/Library/LaunchDaemons/local.plugged.power.plist"
let manager = FileManager.default
let flag = folder + "/enabled"
let login = NSHomeDirectory() + "/Library/LaunchAgents/local.plugged.menu.plist"

// A button inside a menu item handles the click without ending menu tracking.
final class SettingButton: NSButton {
    init(_ label: String, target: AnyObject, action: Selector) {
        super.init(frame: NSRect(x: 0, y: 0, width: 230, height: 24))
        title = label
        self.target = target
        self.action = action
        setButtonType(.switch)
        isBordered = false
        font = .menuFont(ofSize: 0)
        autoresizingMask = [.width]
        setAccessibilityLabel(label)
        addTrackingArea(NSTrackingArea(rect: .zero, options: [.inVisibleRect, .mouseEnteredAndExited, .activeAlways], owner: self))
    }

    required init?(coder: NSCoder) { fatalError() }

    private var hovered = false { didSet { needsDisplay = true } }
    override func mouseEntered(with event: NSEvent) { hovered = true }
    override func mouseExited(with event: NSEvent) { hovered = false }
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        hovered = false
    }

    override func draw(_ dirtyRect: NSRect) {
        let selected = isEnabled && (hovered || isHighlighted || enclosingMenuItem?.isHighlighted == true)
        if selected {
            NSColor.selectedContentBackgroundColor.setFill()
            NSBezierPath(roundedRect: bounds.insetBy(dx: 2, dy: 0), xRadius: 8, yRadius: 8).fill()
        }
        let color = !isEnabled ? NSColor.disabledControlTextColor : selected ? NSColor.selectedMenuItemTextColor : NSColor.labelColor
        let attrs: [NSAttributedString.Key: Any] = [.font: font!, .foregroundColor: color]
        let y = round((bounds.height - title.size(withAttributes: attrs).height) / 2)
        title.draw(at: NSPoint(x: 28, y: y), withAttributes: attrs)
        if state == .on {
            "✓".draw(at: NSPoint(x: 11, y: y), withAttributes: attrs)
        }
    }
}

private struct PowerStyle: ButtonStyle {
    static let diameter: CGFloat = 34
    let enabled: Bool
    @Environment(\.accessibilityReduceMotion) private var reduced

    @ViewBuilder private var surface: some View {
        let colors = [Color(white: 0.53), Color(white: 0.40), Color(white: 0.30)]
        let disc = Circle().fill(LinearGradient(colors: colors, startPoint: .topLeading, endPoint: .bottomTrailing))
        if #available(macOS 26, *) {
            disc.glassEffect(.regular.tint(.gray.opacity(0.15)).interactive(), in: Circle())
        } else {
            disc.overlay(Circle().strokeBorder(LinearGradient(colors: [.white.opacity(0.8), .clear, .white.opacity(0.35)], startPoint: .top, endPoint: .bottom)))
        }
    }

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 16, weight: .semibold))
            .foregroundStyle(enabled ? Color.white : Color(white: 0.075))
            .shadow(color: .white.opacity(enabled ? 0.85 : 0), radius: 2)
            .shadow(color: .white.opacity(enabled ? 0.55 : 0), radius: 5)
            .animation(reduced ? nil : .easeInOut(duration: 0.48), value: enabled)
            .frame(width: Self.diameter, height: Self.diameter)
            .background(surface)
            .shadow(color: .black.opacity(0.10), radius: 1, y: 1)
            .frame(width: 44, height: 44)
            .contentShape(Circle())
            .scaleEffect(configuration.isPressed && !reduced ? 0.94 : 1)
            .animation(reduced ? nil : .easeOut(duration: 0.13), value: configuration.isPressed)
    }
}

private struct PowerRow: View {
    let state: MenuState
    let change: () -> Void

    var body: some View {
        let label = state.installed ? (state.enabled ? "Turn Keep Awake off" : "Turn Keep Awake on") : "Install Power Helper…"
        HStack(spacing: 5) {
            VStack(alignment: .leading, spacing: 2) {
                Text(state.title).font(Font(NSFont.menuFont(ofSize: 0)))
                Text(state.detail).font(.system(size: 11)).foregroundStyle(.secondary)
                    .lineLimit(2).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
            Button(action: change) { Image(systemName: "power") }
                .buttonStyle(PowerStyle(enabled: state.active))
                .disabled(state.pending)
                .accessibilityLabel(label)
                .accessibilityValue(state.enabled ? "On" : "Off")
                .help(label)
        }
        .padding(.leading, 28)
        .padding(.trailing, 12)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

private final class BatteryPill: NSView {
    override func draw(_ dirtyRect: NSRect) {
        let path = NSBezierPath(roundedRect: bounds.insetBy(dx: 0.25, dy: 0.25), xRadius: 11, yRadius: 11)
        NSColor.labelColor.withAlphaComponent(0.075).setFill()
        path.fill()
        NSColor.labelColor.withAlphaComponent(0.12).setStroke()
        path.lineWidth = 0.5
        path.stroke()
    }
}

class MenuApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let glow = NSImageView()
    private var menuOpen = false
    private var quitRequestedAt: Date?
    private var lastState: MenuState?
    private lazy var header = NSHostingView(rootView: powerRow(for: MenuState()))

    private func powerRow(for state: MenuState) -> PowerRow {
        PowerRow(state: state) { [weak self] in self?.change() }
    }
    private let menu = NSMenu(title: "Plugged")
    private lazy var startup = SettingButton("Open at Login", target: self, action: #selector(loginToggle))
    private let artworkCanvas = NSView(frame: NSRect(x: 0, y: 0, width: 180, height: 111))
    private let warning = NSMenuItem()
    private let batteryIcon = NSImageView()
    private let warningText = NSTextField(labelWithString: "On battery")
    private let remove = NSMenuItem(title: "Uninstall Power Helper…", action: #selector(uninstall), keyEquivalent: "")
    var installed: Bool { manager.fileExists(atPath: daemon) }
    var enabled: Bool { (try? String(contentsOfFile: flag, encoding: .utf8)) == "1" }

    func applicationDidFinishLaunching(_ note: Notification) {
        menu.delegate = self
        let artwork = NSMenuItem()
        let canvas = artworkCanvas
        canvas.autoresizingMask = [.width]
        let laptop = NSImageView()
        laptop.image = NSImage(named: "Inactive")
        glow.image = NSImage(named: "Awake")
        glow.wantsLayer = true
        for image in [laptop, glow] {
            image.frame = NSRect(x: 10, y: -27, width: 160, height: 160)
            image.autoresizingMask = [.minXMargin, .maxXMargin, .minYMargin]
            image.imageScaling = .scaleProportionallyUpOrDown
            image.setAccessibilityElement(false)
            canvas.addSubview(image)
        }
        artwork.view = canvas
        menu.addItem(artwork)
        let notice = NSView(frame: NSRect(x: 0, y: 0, width: 180, height: 25))
        notice.autoresizingMask = [.width]
        let icon = batteryIcon
        icon.contentTintColor = .systemOrange.withAlphaComponent(0.85)
        icon.setAccessibilityElement(false)
        warningText.font = .systemFont(ofSize: 10, weight: .medium)
        warningText.textColor = .labelColor.withAlphaComponent(0.75)
        let caption = NSStackView(views: [icon, warningText])
        caption.orientation = .horizontal
        caption.alignment = .centerY
        caption.spacing = 4
        caption.translatesAutoresizingMaskIntoConstraints = false
        let pill = BatteryPill()
        pill.translatesAutoresizingMaskIntoConstraints = false
        notice.addSubview(pill)
        notice.addSubview(caption)
        NSLayoutConstraint.activate([
            caption.centerXAnchor.constraint(equalTo: notice.centerXAnchor),
            caption.centerYAnchor.constraint(equalTo: notice.centerYAnchor),
            pill.centerXAnchor.constraint(equalTo: caption.centerXAnchor),
            pill.centerYAnchor.constraint(equalTo: caption.centerYAnchor),
            pill.widthAnchor.constraint(equalTo: caption.widthAnchor, constant: 20),
            pill.heightAnchor.constraint(equalToConstant: 22),
            icon.widthAnchor.constraint(equalToConstant: 15),
            icon.heightAnchor.constraint(equalToConstant: 12)
        ])
        warning.view = notice
        menu.addItem(warning)

        let powerRow = NSMenuItem()
        powerRow.title = "Keep Awake"
        header.sizingOptions = []
        header.frame = NSRect(x: 0, y: 0, width: 278, height: 64)
        header.autoresizingMask = [.width]
        item.button?.imagePosition = .imageOnly
        powerRow.view = header
        menu.addItem(powerRow)
        menu.addItem(.separator())
        let loginRow = NSMenuItem()
        loginRow.title = startup.title
        loginRow.view = startup
        menu.addItem(loginRow)
        remove.target = self
        remove.indentationLevel = 1
        menu.addItem(remove)
        let quit = menu.addItem(withTitle: "Quit Plugged…", action: #selector(askToQuit), keyEquivalent: "q")
        quit.target = self
        quit.indentationLevel = 1
        item.menu = menu
        refresh()
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(timer, forMode: .common)
        if !installed { install() }
        if CommandLine.arguments.contains("--show-menu") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.item.button?.performClick(nil) }
        }
    }

    private func updateBatteryIcon() {
        var symbol = "battery.50percent"
        if let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
           let sources = IOPSCopyPowerSourcesList(snapshot)?.takeRetainedValue() as? [CFTypeRef] {
            for source in sources {
                guard let info = IOPSGetPowerSourceDescription(snapshot, source)?.takeUnretainedValue() as? [String: Any],
                      info[kIOPSTypeKey] as? String == kIOPSInternalBatteryType,
                      let charge = info[kIOPSCurrentCapacityKey] as? Int,
                      let capacity = info[kIOPSMaxCapacityKey] as? Int, capacity > 0 else { continue }
                let level = min(4, max(0, Int((4 * Double(charge) / Double(capacity)).rounded())))
                symbol = "battery.\(level * 25)percent"
                break
            }
        }
        batteryIcon.image = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)
    }

    func menuWillOpen(_ menu: NSMenu) {
        menuOpen = true
        refresh()
        if !warning.isHidden { updateBatteryIcon() }
    }

    private var menuTimer: Timer?

    private func updatePolling(pending: Bool) {
        let interval: TimeInterval = pending ? 0.08 : 0.25
        if menuOpen || pending {
            guard menuTimer?.timeInterval != interval else { return }
            menuTimer?.invalidate()
            let timer = Timer(timeInterval: interval, repeats: true) { [weak self] _ in self?.refresh() }
            RunLoop.main.add(timer, forMode: .common)
            menuTimer = timer
        } else {
            menuTimer?.invalidate()
            menuTimer = nil
        }
    }

    func menuDidClose(_ menu: NSMenu) {
        menuOpen = false
        updatePolling(pending: lastState?.pending == true)
        glow.layer?.removeAnimation(forKey: "pulse")
        glow.layer?.removeAnimation(forKey: "fade")
    }

    private func updateGlow(active: Bool) {
        guard let layer = glow.layer else { return }
        let animate = menuOpen && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion
        let target: CGFloat = active ? 1 : 0
        let changed = glow.alphaValue != target
        let current = layer.presentation()?.opacity ?? layer.opacity
        glow.alphaValue = target
        guard animate else {
            layer.removeAnimation(forKey: "fade")
            layer.removeAnimation(forKey: "pulse")
            return
        }
        let duration = 0.48
        if changed {
            layer.removeAnimation(forKey: "pulse")
            let fade = CABasicAnimation(keyPath: "opacity")
            fade.fromValue = current
            fade.toValue = target
            fade.duration = duration
            fade.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            layer.add(fade, forKey: "fade")
        }
        guard active && layer.animation(forKey: "pulse") == nil else { return }
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 1
        pulse.toValue = 0.82
        if changed { pulse.beginTime = layer.convertTime(CACurrentMediaTime(), from: nil) + duration }
        pulse.duration = 2.5
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(pulse, forKey: "pulse")
    }

    // Older helpers report the command they ran, then confirm it on the next poll.
    // Read the same property directly during that interval.
    private func sleepDisabled() -> Bool? {
        let root = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPMrootDomain"))
        guard root != 0 else { return nil }
        defer { IOObjectRelease(root) }
        return IORegistryEntryCreateCFProperty(root, "SleepDisabled" as CFString, kCFAllocatorDefault, 0)?
            .takeRetainedValue() as? Bool
    }

    private func notifyHelper() {
        // Never block the menu or rely on delivery. The helper also polls on timeout.
        let fd = open(folder + "/wake", O_WRONLY | O_NONBLOCK | O_NOFOLLOW | O_CLOEXEC)
        guard fd >= 0 else { return }
        defer { close(fd) }
        var info = stat()
        guard fstat(fd, &info) == 0, (info.st_mode & S_IFMT) == S_IFIFO,
              fcntl(fd, F_SETNOSIGPIPE, 1) == 0 else { return }
        var byte: UInt8 = 1
        _ = write(fd, &byte, 1)
    }

    func refresh() {
        let path = folder + "/status"
        let stamp = (try? manager.attributesOfItem(atPath: path)[.modificationDate] as? Date) ?? .distantPast
        let status = (try? String(contentsOfFile: path, encoding: .utf8)) ?? ""
        let batterySupported = manager.fileExists(atPath: folder + "/wake")
        let state = MenuState.read(installed: installed, enabled: enabled,
                                   login: manager.fileExists(atPath: login),
                                   status: status, batterySupported: batterySupported, sleepDisabled: sleepDisabled(),
                                   age: -stamp.timeIntervalSinceNow)
        if let requested = quitRequestedAt {
            // Wait for a new helper report, including when a toggle was in flight.
            let action = status.split(whereSeparator: { $0.isWhitespace }).last
            if stamp >= requested && !state.enabled && (action == "idle" || action == "external")
                && !manager.fileExists(atPath: folder + "/owned") {
                quitRequestedAt = nil
                NSApp.terminate(nil)
                return
            }
            if -requested.timeIntervalSinceNow >= 8 {
                quitRequestedAt = nil
                item.button?.isEnabled = true
                _ = alert("Couldn’t confirm Keep Awake is off", "Plugged stayed open. Check your Mac’s sleep settings before closing the lid.")
            }
        }
        updatePolling(pending: state.pending || quitRequestedAt != nil)
        updateGlow(active: state.active)
        if (startup.state == .on) != state.login { startup.state = state.login ? .on : .off }
        if lastState != state {
            if state.onBattery && warning.isHidden { updateBatteryIcon() }
            // Keep the laptop pinned to the top and tuck the pill beneath it.
            let artworkHeight: CGFloat = state.onBattery ? 101 : 111
            if artworkCanvas.frame.height != artworkHeight {
                artworkCanvas.setFrameSize(NSSize(width: artworkCanvas.frame.width, height: artworkHeight))
            }
            warning.isHidden = !state.onBattery
            header.rootView = powerRow(for: state)
            if item.button?.image == nil || (!state.pending && lastState?.active != state.active) {
                item.button?.image = NSImage(systemSymbolName: state.active ? "bolt.fill" : "bolt", accessibilityDescription: "Plugged")
            }
            item.button?.setAccessibilityLabel("Plugged — " + state.title)
            lastState = state
            remove.isHidden = !state.installed
            item.button?.toolTip = "Plugged — " + state.title + (state.onBattery ? " — On battery" : "")
        }
    }

    func alert(_ title:String,_ detail:String, _ confirm:String? = nil) -> Bool {
        if menuOpen { menu.cancelTracking() }
        NSApp.activate(ignoringOtherApps:true)
        let a = NSAlert()
        a.messageText = title
        a.informativeText = detail
        a.addButton(withTitle:confirm ?? "OK")
        if confirm != nil { a.addButton(withTitle:"Cancel") }
        return a.runModal() == .alertFirstButtonReturn
    }
    func admin(_ script:String) -> Bool {
        let escaped = script.replacingOccurrences(of:"\\",with:"\\\\").replacingOccurrences(of:"\"",with:"\\\"").replacingOccurrences(of:"\n",with:"\\n")
        var error: NSDictionary?
        guard let command = NSAppleScript(source:"do shell script \"\(escaped)\" with administrator privileges") else {
            _ = alert("Couldn’t prepare administrator command", "No changes were made.")
            return false
        }
        command.executeAndReturnError(&error)
        if let error {
            if error[NSAppleScript.errorNumber] as? Int != -128 { _ = alert("Power helper setup failed",error[NSAppleScript.errorMessage] as? String ?? "Check administrator access.") }
            return false
        }
        return true
    }
    func install() {
        guard alert("Install Plugged’s power helper?",
                    "A background service will run as root and use the undocumented pmset disablesleep setting on battery and external power. This can drain your battery, even with the lid closed. It stays active after you quit the menu. Setup also enables Open at Login.",
                    "Install") else { return }
        let script = """
        set -eu
        export PATH=/usr/bin:/bin:/usr/sbin:/sbin
        umask 022
        [ ! -e \(daemon) ] && [ ! -L \(daemon) ] || exit 1
        mkdir -m 755 '\(folder)'
        cd '\(folder)'
        trap 'rm -f enabled wake job.plist; rmdir "$PWD"' EXIT
        echo '\(payload)' | base64 -D > job.plist
        plutil -lint job.plist
        printf 1 > enabled
        chmod 600 enabled
        mkfifo -m 600 wake
        chown \(getuid()) enabled wake
        ln job.plist \(daemon)
        rm job.plist
        if ! launchctl bootstrap system \(daemon); then
            rm -f \(daemon)
            exit 1
        fi
        trap - EXIT
        """
        if admin(script) && !manager.fileExists(atPath:login) { loginToggle() }
        refresh()
    }
    @objc private func askToQuit() {
        guard quitRequestedAt == nil else { return }
        if menuOpen { menu.cancelTracking() }
        NSApp.activate(ignoringOtherApps: true)
        let dialog = NSAlert()
        dialog.messageText = "Quit Plugged?"
        dialog.informativeText = "Quit Menu closes the menu and leaves Keep Awake unchanged.\n\nQuit All turns off Keep Awake and closes the menu. If the lid is closed, your Mac may sleep and disconnect remote access."
        dialog.addButton(withTitle: "Quit Menu")
        dialog.addButton(withTitle: "Quit All")
        dialog.addButton(withTitle: "Cancel").keyEquivalent = "\u{1b}"

        switch dialog.runModal() {
        case .alertFirstButtonReturn:
            NSApp.terminate(nil)
        case .alertSecondButtonReturn:
            guard installed else { NSApp.terminate(nil); return }
            do {
                let requested = Date()
                try setKeepAwake(false)
                quitRequestedAt = requested
                item.button?.isEnabled = false
                refresh()
            } catch {
                _ = alert("Couldn’t turn off Keep Awake", error.localizedDescription)
            }
        default:
            break
        }
    }

    private func setKeepAwake(_ on: Bool) throws {
        try (on ? "1" : "0").write(toFile: flag, atomically: false, encoding: .utf8)
        notifyHelper()
    }

    private func change() {
        guard lastState?.pending != true else { return }
        guard installed else { menu.cancelTracking(); install(); return }
        do { try setKeepAwake(!enabled) }
        catch { _ = alert("Couldn’t change sleep mode",error.localizedDescription) }
        refresh()
    }

    @objc private func loginToggle() {
        do {
            if manager.fileExists(atPath:login) { try manager.removeItem(atPath:login) }
            else {
                let config:[String:Any] = ["Label":"local.plugged.menu","ProgramArguments":[Bundle.main.executablePath!],"RunAtLoad":true]
                try manager.createDirectory(atPath:(login as NSString).deletingLastPathComponent,withIntermediateDirectories:true)
                try PropertyListSerialization.data(fromPropertyList:config,format:.xml,options:0).write(to:URL(fileURLWithPath:login))
            }
        } catch { _ = alert("Login setting failed",error.localizedDescription) }
        refresh()
    }
    @objc func uninstall() {
        guard alert("Remove Plugged’s power helper?", "Normal sleep resumes. This may disconnect remote access if the lid is closed.", "Remove") else { return }
        if admin("""
        set -eu
        export PATH=/usr/bin:/bin:/usr/sbin:/sbin
        [ ! -L '\(folder)' ] || exit 1
        cd '\(folder)'
        [ "$(stat -f '%u:%Lp' .)" = 0:755 ] || exit 1
        if launchctl print system/local.plugged.power >/dev/null 2>&1; then launchctl bootout system/local.plugged.power; fi
        if [ -f owned ]; then
            pmset -a disablesleep 0
            ioreg -r -n IOPMrootDomain -d1 | grep -q '"SleepDisabled" = No'
        fi
        rm -f owned enabled wake status status.new \(daemon)
        cd /
        rmdir '\(folder)'
        """) {
            if manager.fileExists(atPath:login) { loginToggle() }
            NSApp.terminate(nil)
        }
    }
}
let app = NSApplication.shared
let delegate = MenuApp()
app.delegate = delegate
app.run()
