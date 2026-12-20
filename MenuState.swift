import Foundation

struct MenuState: Equatable {
    var installed = false
    var enabled = false
    var active = false
    var login = false
    var title = "Install helper"
    var detail = "Enable closed-lid mode."
    var symbol = "powerplug"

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
            result.active = true
            result.symbol = "bolt.fill"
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
