import Cocoa

let folder = "/Library/Application Support/Plugged"
let daemon = "/Library/LaunchDaemons/local.plugged.power.plist"
let manager = FileManager.default
let flag = folder + "/enabled"
let login = NSHomeDirectory() + "/Library/LaunchAgents/local.plugged.menu.plist"

class MenuApp: NSObject, NSApplicationDelegate, NSMenuDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    private let glow = NSImageView()
    private var menuOpen = false
    private var lastState: MenuState?
    private let toggle = NSMenuItem(title: "", action: #selector(change), keyEquivalent: "")
    private let menu = NSMenu(title: "Plugged")
    private let startup = NSMenuItem(title: "Open at Login", action: #selector(changeLoginSetting), keyEquivalent: "")
    private let remove = NSMenuItem(title: "Uninstall Power Helper…", action: #selector(uninstall), keyEquivalent: "")
    var installed: Bool { manager.fileExists(atPath: daemon) }
    var enabled: Bool { (try? String(contentsOfFile: flag, encoding: .utf8)) == "1" }

    func applicationDidFinishLaunching(_ note: Notification) {
        menu.delegate = self
        let artwork = NSMenuItem()
        let canvas = NSView(frame: NSRect(x: 0, y: 0, width: 180, height: 94))
        canvas.autoresizingMask = [.width]
        let laptop = NSImageView()
        laptop.image = NSImage(named: "Inactive")
        glow.image = NSImage(named: "Awake")
        glow.wantsLayer = true
        for image in [laptop, glow] {
            image.frame = NSRect(x: 10, y: -33, width: 160, height: 160)
            image.autoresizingMask = [.minXMargin, .maxXMargin]
            image.imageScaling = .scaleProportionallyUpOrDown
            image.setAccessibilityElement(false)
            canvas.addSubview(image)
        }
        artwork.view = canvas
        menu.addItem(artwork)
        toggle.target = self
        menu.addItem(toggle)
        startup.target = self
        remove.target = self
        menu.addItem(startup)
        menu.addItem(.separator())
        menu.addItem(remove)
        menu.addItem(withTitle: "Quit Menu Only", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q").target = NSApp
        item.menu = menu
        refresh()
        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in self?.refresh() }
        RunLoop.main.add(timer, forMode: .common)
        if !installed { install() }
        if CommandLine.arguments.contains("--show-menu") {
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) { self.item.button?.performClick(nil) }
        }
    }

    func menuWillOpen(_ menu: NSMenu) {
        menuOpen = true
        refresh()
    }

    func menuDidClose(_ menu: NSMenu) {
        menuOpen = false
        glow.layer?.removeAnimation(forKey: "pulse")
    }

    private func updateGlow(active: Bool) {
        glow.isHidden = !active
        guard let layer = glow.layer else { return }
        guard active && menuOpen && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else {
            layer.removeAnimation(forKey: "pulse")
            return
        }
        guard layer.animation(forKey: "pulse") == nil else { return }
        let pulse = CABasicAnimation(keyPath: "opacity")
        pulse.fromValue = 1
        pulse.toValue = 0.72
        pulse.duration = 2.5
        pulse.autoreverses = true
        pulse.repeatCount = .infinity
        pulse.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
        layer.add(pulse, forKey: "pulse")
    }

    func refresh() {
        let path = folder + "/status"
        let stamp = (try? manager.attributesOfItem(atPath: path)[.modificationDate] as? Date) ?? .distantPast
        let state = MenuState.read(installed: installed, enabled: enabled,
                                   login: manager.fileExists(atPath: login),
                                   status: (try? String(contentsOfFile: path, encoding: .utf8)) ?? "",
                                   age: -stamp.timeIntervalSinceNow)
        updateGlow(active: state.active)
        if lastState != state || item.button?.image == nil {
            lastState = state
            toggle.title = state.installed ? "Stay Awake When Plugged In" : "Install Power Helper…"
            toggle.state = state.enabled ? .on : .off
            toggle.toolTip = state.title + " — " + state.detail
            startup.state = state.login ? .on : .off
            remove.isHidden = !state.installed
            item.button?.image = NSImage(systemSymbolName: state.symbol, accessibilityDescription: "Plugged")
            item.button?.toolTip = "Plugged — " + state.title
        }
    }

    func alert(_ title:String,_ detail:String, _ confirm:String? = nil) -> Bool {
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
                    "A background service will run as root and use the undocumented pmset disablesleep setting while plugged in. It stays active after you quit the menu. If it stops unexpectedly, sleep may stay disabled on battery. Setup also enables Open at Login.",
                    "Install") else { return }
        let script = """
        set -eu
        export PATH=/usr/bin:/bin:/usr/sbin:/sbin
        umask 022
        [ ! -e \(daemon) ] && [ ! -L \(daemon) ] || exit 1
        mkdir -m 755 '\(folder)'
        cd '\(folder)'
        trap 'rm -f enabled job.plist; rmdir "$PWD"' EXIT
        echo '\(payload)' | base64 -D > job.plist
        plutil -lint job.plist
        printf 1 > enabled
        chmod 600 enabled
        chown \(getuid()) enabled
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
    @objc func change() {
        guard installed else { install(); return }
        do { try (enabled ? "0":"1").write(toFile:flag,atomically:false,encoding:.utf8) }
        catch { _ = alert("Couldn’t change sleep mode",error.localizedDescription) }
        refresh()
        restoreMenu()
    }

    @objc private func changeLoginSetting() {
        loginToggle()
        restoreMenu()
    }

    // Standard menu items finish tracking on selection. Wait until AppKit
    // returns to the main run loop before presenting the updated checkmarks.
    private func restoreMenu() {
        DispatchQueue.main.async { [weak self] in
            guard let self, !self.menuOpen else { return }
            self.item.button?.performClick(nil)
        }
    }

    private func loginToggle() {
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
        rm -f owned enabled status status.new \(daemon)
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
