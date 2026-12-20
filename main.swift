import Cocoa

let folder = "/Library/Application Support/Plugged"
let daemon = "/Library/LaunchDaemons/local.plugged.power.plist"
let manager = FileManager.default
let flag = folder + "/enabled"
let login = NSHomeDirectory() + "/Library/LaunchAgents/local.plugged.menu.plist"

class MenuApp: NSObject, NSApplicationDelegate {
    let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
    let menu = NSMenu()
    let status = NSMenuItem()
    let toggle = NSMenuItem()
    let startup = NSMenuItem()
    let remove = NSMenuItem()
    var installed: Bool { manager.fileExists(atPath: daemon) }
    var enabled: Bool { (try? String(contentsOfFile: flag, encoding: .utf8)) == "1" }
    func applicationDidFinishLaunching(_ note: Notification) {
        menu.autoenablesItems = false
        status.isEnabled = false
        menu.addItem(status)
        menu.addItem(.separator())
        for (row, title, action) in [(toggle,"Stay awake on power",#selector(change)),(startup,"Open at Login",#selector(loginToggle)),(remove,"Uninstall Power Helper…",#selector(uninstall))] {
            row.title = title
            row.target = self
            row.action = action
            menu.addItem(row)
        }
        menu.addItem(.separator())
        menu.addItem(withTitle:"Quit Menu Only",action:#selector(NSApplication.terminate(_:)),keyEquivalent:"q")
        item.menu = menu
        refresh()
        Timer.scheduledTimer(withTimeInterval: 2, repeats: true) { [weak self] _ in self?.refresh() }
        if !installed { install() }
    }
    func refresh() {
        let path = folder + "/status"
        let stamp = (try? manager.attributesOfItem(atPath:path)[.modificationDate] as? Date) ?? .distantPast
        let fields = (try? String(contentsOfFile:path,encoding:.utf8))?.split(whereSeparator: {$0.isWhitespace}) ?? []
        let state = fields.last ?? ""
        var symbol = "powerplug"
        let message: String
        if !installed { message = "Power helper required" }
        else if abs(stamp.timeIntervalSinceNow) > 12 { message = "Waiting for power helper…" }
        else if state == "active" { message = "Awake on power · Lid can close"; symbol = "bolt.fill" }
        else if state == "external" { message = "Another setting prevents sleep" }
        else if state == "error" || state == "unknown" { message = "Couldn’t verify sleep setting"; symbol = "exclamationmark.triangle" }
        else if state != "idle" { message = "Updating sleep setting…" }
        else if !enabled { message = "Off · Normal sleep rules" }
        else if fields.first == "battery" { message = "On battery · Normal sleep rules"; symbol = "battery.50" }
        else { message = "Checking power…" }
        status.title = message
        item.button?.image = NSImage(systemSymbolName:symbol,accessibilityDescription:"Plugged")
        item.button?.toolTip = "Plugged — " + message
        toggle.title = installed ? "Stay Awake When Plugged In" : "Install Power Helper…"
        toggle.state = enabled ? .on : .off
        startup.state = manager.fileExists(atPath:login) ? .on : .off
        remove.isHidden = !installed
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
        if enabled && !alert("Allow normal sleep?", "If the lid is closed, this Mac may sleep and disconnect remote access.", "Allow Sleep") { return }
        do { try (enabled ? "0":"1").write(toFile:flag,atomically:false,encoding:.utf8) }
        catch { _ = alert("Couldn’t change sleep mode",error.localizedDescription) }
        refresh()
    }
    @objc func loginToggle() {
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
