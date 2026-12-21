import Cocoa
import IOKit
import IOKit.ps
import notify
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

// Keep motion independent of helper confirmations and menu tracking transactions.
private final class SwitchMotion: ObservableObject {
    @Published private(set) var position: CGFloat = 0
    var dragStart: CGFloat?
    private var timer: Timer?

    func move(to target: CGFloat, animated: Bool) {
        timer?.invalidate()
        timer = nil
        let start = position
        guard start != target else { return }
        guard animated, !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            position = target
            return
        }
        let began = CACurrentMediaTime()
        let timer = Timer(timeInterval: 1.0 / 120, repeats: true) { [weak self] timer in
            guard let self else { timer.invalidate(); return }
            let t = min(1, (CACurrentMediaTime() - began) / 0.24)
            self.position = start + (target - start) * (t * t * (3 - 2 * t))
            if t >= 1 { timer.invalidate(); self.timer = nil }
        }
        self.timer = timer
        RunLoop.main.add(timer, forMode: .common)
    }
}

// Use an AppKit tooltip so hovering works while NSMenu tracks the pointer.
private struct BatteryIndicator: NSViewRepresentable {
    let image: NSImage
    let active: Bool

    func makeNSView(context: Context) -> NSImageView {
        let view = NSImageView(image: image)
        view.imageScaling = .scaleProportionallyDown
        view.toolTip = "Your Mac is running on battery. Keep Awake still works without the power adapter."
        view.setAccessibilityLabel("Power adapter disconnected")
        return view
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSImageView, context: Context) -> CGSize? {
        CGSize(width: 15, height: 14)
    }

    func updateNSView(_ view: NSImageView, context: Context) {
        view.contentTintColor = active ? .systemOrange : NSColor.labelColor.withAlphaComponent(0.55)
    }
}

private struct PowerRow: View {
    @Environment(\.colorScheme) private var colorScheme
    let state: MenuState
    @ObservedObject var motion: SwitchMotion
    let change: () -> Void

    private var on: Bool { state.enabled }

    @ViewBuilder private var thumb: some View {
        let disc = Circle().fill(LinearGradient(
            colors: [.white.opacity(0.87), Color(white: 0.83).opacity(0.87), .white.opacity(0.82)],
            startPoint: .topLeading, endPoint: .bottomTrailing))
        if #available(macOS 26, *) {
            disc.glassEffect(.regular.tint(.white.opacity(0.10)), in: Circle())
        } else {
            disc
        }
    }

    private let trackWidth: CGFloat = 60
    private let trackHeight: CGFloat = 30
    private let thumbSize: CGFloat = 25
    private var travel: CGFloat { trackWidth - trackHeight }
    private var thumbOffset: CGFloat { travel * (motion.position - 0.5) }

    // Keep the text fixed. The mask edges meet underneath the sliding thumb.
    private func legend(_ text: String, leading: Bool) -> some View {
        let freeWidth = trackWidth - (trackHeight + thumbSize) / 2
        let direction: CGFloat = leading ? -1 : 1
        return Text(text)
            .font(.system(size: 9, weight: .semibold, design: .rounded))
            .foregroundStyle(.white.opacity(0.9))
            // Optical offsets bring both legends slightly toward the thumb.
            .offset(x: leading ? 2 : -0.5, y: leading ? -0.5 : 0)
            .frame(width: freeWidth)
            .frame(width: trackWidth, alignment: leading ? .leading : .trailing)
            .mask(Rectangle().offset(x: thumbOffset + direction * trackWidth / 2))
    }

    private var track: some View {
        ZStack {
            Capsule().fill(LinearGradient(
                colors: colorScheme == .dark
                    ? [Color(red: 0.15, green: 0.16, blue: 0.18), Color(red: 0.105, green: 0.11, blue: 0.13)]
                    : [Color(red: 0.42, green: 0.43, blue: 0.46), Color(red: 0.33, green: 0.34, blue: 0.38)],
                startPoint: .top, endPoint: .bottom))
            Capsule().strokeBorder(LinearGradient(colors: [.white.opacity(0.09), .white.opacity(0.23)],
                                                  startPoint: .top, endPoint: .bottom), lineWidth: 0.75)
            legend("ON", leading: true)
            legend("OFF", leading: false)
            thumb
                .background(Circle().fill(Color(white: 0.55)))
                .overlay(Circle().strokeBorder(.white.opacity(0.45), lineWidth: 0.7))
                .frame(width: thumbSize, height: thumbSize)
                .shadow(color: .black.opacity(0.22), radius: 1.5, y: 1)
                .overlay {
                    Image(systemName: "power")
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Color(red: 0.19, green: 0.20, blue: 0.23))
                }
                .offset(x: thumbOffset)
        }
        .frame(width: trackWidth, height: trackHeight)
        .transaction { $0.animation = nil }
    }

    private static let unpluggedIcon: NSImage? = {
        guard let plug = NSImage(systemSymbolName: "powerplug.fill", accessibilityDescription: nil)?
            .withSymbolConfiguration(.init(pointSize: 15, weight: .medium)) else {
            return NSImage(systemSymbolName: "cable.connector.slash", accessibilityDescription: "Power adapter disconnected")
        }
        let icon = NSImage(size: NSSize(width: 22, height: 20), flipped: false) { rect in
            plug.draw(at: NSPoint(x: rect.midX - plug.size.width / 2, y: rect.midY - plug.size.height / 2),
                      from: .zero, operation: .sourceOver, fraction: 1)
            guard let context = NSGraphicsContext.current?.cgContext else { return false }
            context.setLineCap(.round)
            context.setStrokeColor(NSColor.black.cgColor)
            let slash = [CGPoint(x: 3, y: 18), CGPoint(x: 19, y: 2)]
            // Leave a transparent gutter so the slash stays legible on either menu material.
            context.setBlendMode(.clear)
            context.setLineWidth(3.5)
            context.strokeLineSegments(between: slash)
            context.setBlendMode(.normal)
            context.setLineWidth(1.5)
            context.strokeLineSegments(between: slash)
            return true
        }
        icon.isTemplate = true
        return icon
    }()

    var body: some View {
        let label = state.installed ? "Keep Awake" : "Install Power Helper…"
        let statusHelp = state.installed ? state.title + " — " + state.detail : label
        HStack(alignment: .center, spacing: 5) {
            Text(state.installed ? "Keep Awake" : "Install Helper")
                .font(.system(size: 16, weight: .semibold))
                .offset(x: -1) // Align the visible letter edge with the menu separator.
                .help(statusHelp)
            if state.installed && state.onBattery, let icon = Self.unpluggedIcon {
                BatteryIndicator(image: icon, active: state.active)
                    .padding(.leading, 1)
            }
            Spacer(minLength: 0)
            track
                .help(statusHelp)
                .contentShape(Rectangle())
                .gesture(DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard !state.pending, abs(value.translation.width) >= 4 || motion.dragStart != nil else { return }
                        let start = motion.dragStart ?? motion.position
                        motion.dragStart = start
                        motion.move(to: min(1, max(0, start + value.translation.width / travel)), animated: false)
                    }
                    .onEnded { value in
                        let dx = value.translation.width
                        motion.dragStart = nil
                        guard !state.pending else { return }
                        motion.move(to: on ? 1 : 0, animated: true)
                        guard abs(value.translation.height) < 24 else { return }
                        if abs(dx) < 4 || (abs(dx) >= 9 && (dx > 0) != on) { change() }
                    })
                .accessibilityRepresentation {
                    Toggle(label, isOn: Binding(get: { on }, set: { if $0 != on { change() } }))
                        .disabled(state.pending)
                        .accessibilityHint(state.onBattery ? "Power adapter disconnected" : "")
                }
        }
        .padding(.horizontal, 16)
        .frame(height: 44)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}

// Keep the native menu material, with a single tint behind all menu items.
private final class MenuTint: NSView {
    override func hitTest(_ point: NSPoint) -> NSView? { nil }
    override func viewDidChangeEffectiveAppearance() {
        super.viewDidChangeEffectiveAppearance()
        needsDisplay = true
    }
    override func draw(_ dirtyRect: NSRect) {
        let dark = effectiveAppearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
        (dark ? NSColor(srgbRed: 0.105, green: 0.11, blue: 0.13, alpha: 0.68)
              : NSColor(srgbRed: 0.94, green: 0.945, blue: 0.96, alpha: 0.65)).setFill()
        NSBezierPath(roundedRect: bounds, xRadius: 12, yRadius: 12).fill()
    }
}

private final class ArtworkView: NSView {
    private let tint = MenuTint()
    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        tint.removeFromSuperview()
        guard let content = window?.contentView else { return }
        tint.frame = content.bounds
        tint.autoresizingMask = [.width, .height]
        content.addSubview(tint, positioned: .below, relativeTo: nil)
    }
}

class MenuApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
    private let glow = NSImageView()
    private var powerToken: Int32?
    private var onBattery: Bool?
    private var menuOpen = false
    private var quitRequestedAt: Date?
    private var lastState: MenuState?
    private let motion = SwitchMotion()
    private lazy var header = NSHostingView(rootView: powerRow(for: MenuState()))

    private func powerRow(for state: MenuState) -> PowerRow {
        PowerRow(state: state, motion: motion) { [weak self] in self?.change() }
    }
    private let menu = NSMenu(title: "Plugged")
    private lazy var startup = SettingButton("Open at Login", target: self, action: #selector(loginToggle))
    private let remove = NSMenuItem(title: "Uninstall Power Helper…", action: #selector(uninstall), keyEquivalent: "")
    var installed: Bool { manager.fileExists(atPath: daemon) }
    var enabled: Bool { (try? String(contentsOfFile: flag, encoding: .utf8)) == "1" }

    func applicationDidFinishLaunching(_ note: Notification) {
        menu.delegate = self
        let powerRow = NSMenuItem()
        powerRow.title = "Keep Awake"
        header.sizingOptions = []
        header.frame = NSRect(x: 0, y: 0, width: 248, height: 52)
        header.autoresizingMask = [.width]
        item.button?.imagePosition = .imageOnly
        powerRow.view = header
        menu.addItem(powerRow)

        let artwork = NSMenuItem()
        let canvas = ArtworkView(frame: NSRect(x: 0, y: 0, width: 248, height: 104))
        canvas.autoresizingMask = [.width]
        let laptop = NSImageView()
        laptop.image = NSImage(named: "Inactive")
        glow.image = NSImage(named: "Awake")
        for image in [laptop, glow] {
            image.frame = NSRect(x: 41, y: -28, width: 166, height: 166)
            image.autoresizingMask = [.minXMargin, .maxXMargin, .minYMargin]
            image.wantsLayer = true
            // Lift the graphite midtones while preserving the dark bolt and white glow.
            if let finish = CIFilter(name: "CIGammaAdjust") {
                finish.setValue(0.88, forKey: "inputPower")
                image.contentFilters = [finish]
            }
            image.imageScaling = .scaleProportionallyUpOrDown
            image.setAccessibilityElement(false)
            canvas.addSubview(image)
        }
        // Limit the hit area to the laptop, excluding the transparent image padding.
        let laptopButton = NSButton(frame: NSRect(x: 54, y: 17, width: 140, height: 76))
        laptopButton.autoresizingMask = [.minXMargin, .maxXMargin]
        laptopButton.isTransparent = true
        laptopButton.title = ""
        laptopButton.setAccessibilityElement(false)
        laptopButton.target = self
        laptopButton.action = #selector(change)
        canvas.addSubview(laptopButton)
        artwork.view = canvas
        menu.addItem(artwork)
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
        // At login, recheck the same saved preference the daemon reads at boot.
        if installed { notifyHelper() }
        var token: Int32 = 0
        if notify_register_dispatch(kIOPSNotifyPowerSource, &token, .main, { [weak self] _ in
            self?.refreshPowerSource()
        }) == NOTIFY_STATUS_OK {
            powerToken = token
        }
        refreshPowerSource()
        // Also resync on the existing helper timer in case a notification was missed.
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.refreshPowerSource() }
        RunLoop.main.add(timer, forMode: .common)
        if !installed { install() }
        if CommandLine.arguments.contains("--show-menu") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.item.button?.performClick(nil) }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let powerToken { notify_cancel(powerToken) }
    }

    private func refreshPowerSource() {
        if let snapshot = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
           let source = IOPSGetProvidingPowerSourceType(snapshot)?.takeUnretainedValue() {
            onBattery = (source as String) == kIOPMBatteryPowerKey
        } else {
            onBattery = nil
        }
        refresh()
    }

    private func menuBarIcon(active: Bool, onBattery: Bool) -> NSImage? {
        guard let bolt = NSImage(systemSymbolName: active ? "bolt.fill" : "bolt",
                                 accessibilityDescription: "Plugged") else { return nil }
        guard active && onBattery else { return bolt }

        // A non-template image keeps the battery color in the status bar.
        let icon = NSImage(size: bolt.size, flipped: false) { rect in
            bolt.draw(in: rect)
            NSColor.systemOrange.setFill()
            rect.fill(using: .sourceIn)
            return true
        }
        icon.isTemplate = false
        return icon
    }

    func menuWillOpen(_ menu: NSMenu) {
        menuOpen = true
        refreshPowerSource()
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
        motion.dragStart = nil
        motion.move(to: enabled ? 1 : 0, animated: false)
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
        var state = MenuState.read(installed: installed, enabled: enabled,
                                   login: manager.fileExists(atPath: login),
                                   status: status, batterySupported: batterySupported, sleepDisabled: sleepDisabled(),
                                   age: -stamp.timeIntervalSinceNow)
        // The helper confirms the sleep override, but its power reading may lag the system.
        if let onBattery { state.onBattery = onBattery }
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
            if lastState?.enabled != state.enabled {
                motion.move(to: state.enabled ? 1 : 0, animated: menuOpen && lastState != nil)
            }
            header.rootView = powerRow(for: state)
            let iconChanged = lastState?.active != state.active || lastState?.onBattery != state.onBattery
            if item.button?.image == nil || (!state.pending && (iconChanged || lastState?.pending == true)) {
                item.button?.image = menuBarIcon(active: state.active, onBattery: state.onBattery)
                item.button?.alphaValue = state.active ? 1 : 0.55
            }
            item.button?.setAccessibilityLabel("Plugged — " + state.title + (state.onBattery ? " — Power adapter disconnected" : ""))
            lastState = state
            remove.isHidden = !state.installed
            item.button?.toolTip = "Plugged — " + state.title + (state.onBattery ? " — Power adapter disconnected" : "")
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
                    "This turns on Keep Awake and Open at Login. The helper runs with administrator privileges and keeps your Mac awake even after you quit the menu. To avoid heat buildup and battery drain, turn off Keep Awake before packing your Mac away.",
                    "Install & Enable") else { return }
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

    @objc private func change() {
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
