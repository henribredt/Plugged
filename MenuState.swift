import Foundation

struct MenuState: Equatable {
    var installed = false
    var enabled = false
    var active = false
    var login = false
    var title = "Install helper"
    var detail = "Enable closed-lid mode."
    var pending = false

    static func read(installed: Bool, enabled: Bool, login: Bool, status: String, sleepDisabled: @autoclosure () -> Bool? = nil, age: TimeInterval) -> Self {
        var result = Self(installed: installed, enabled: enabled && installed, login: login)
        guard installed else { return result }
        var fields = status.split(whereSeparator: { $0.isWhitespace })
        if fields.count == 2 && abs(age) <= 12 {
            if fields[1] == "acquire" && sleepDisabled() == true { fields[1] = "active" }
            if fields[1] == "release" && sleepDisabled() == false { fields[1] = "idle" }
        }
        switch (fields.first, fields.last) {
        case _ where abs(age) > 12:
            result.title = "Helper unavailable"
            result.detail = "Sleep status unconfirmed."
        case ("AC", "active") where fields.count == 2:
            // Keep the last confirmed glow while the helper releases its override.
            result.active = true
            result.pending = !enabled
            result.title = enabled ? "Keep Awake is on" : "Turning off…"
            result.detail = enabled ? "Stays awake with the lid closed." : "Checking sleep settings."
        case (_, "external"):
            result.title = "Sleep disabled"
            result.detail = "Another setting is active."
        case ("battery", "idle") where enabled:
            result.title = "On battery"
            result.detail = "Resumes when plugged in."
        case (_, "idle") where !enabled:
            result.title = "Keep Awake is off"
            result.detail = "Your Mac can sleep normally."
        case (_, "idle"), (_, "active"), (_, "acquire"), (_, "release"):
            // Older helpers publish "release" for one poll before confirming idle.
            result.active = fields.last == "release"
            result.pending = true
            result.title = enabled ? "Turning on…" : "Turning off…"
            result.detail = "Checking sleep settings."
        default:
            result.title = "Check power helper"
            result.detail = "Sleep status unconfirmed."
        }
        return result
    }
}
