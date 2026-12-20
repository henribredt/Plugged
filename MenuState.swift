import Foundation

struct MenuState: Equatable {
    var installed = false
    var enabled = false
    var active = false
    var login = false
    var title = "Install helper"
    var detail = "Enable closed-lid mode."
    var pending = false
    var onBattery = false

    var subtitle: String {
        onBattery && title != "On battery" ? detail + " · On battery" : detail
    }

    private mutating func showPowerState() {
        title = active ? "Keep Awake is on" : "Keep Awake is off"
        detail = active ? "Awake with lid closed" : "Normal sleep enabled"
    }

    static func read(installed: Bool, enabled: Bool, login: Bool, status: String, batterySupported: Bool = true, sleepDisabled: @autoclosure () -> Bool? = nil, age: TimeInterval) -> Self {
        var result = Self(installed: installed, enabled: enabled && installed, login: login)
        guard installed else { return result }
        var fields = status.split(whereSeparator: { $0.isWhitespace })
        if fields.count == 2 && abs(age) <= 12 {
            if fields[1] == "acquire" && sleepDisabled() == true { fields[1] = "active" }
            if fields[1] == "release" && sleepDisabled() == false { fields[1] = "idle" }
        }
        result.onBattery = fields.first == "battery" && abs(age) <= 12
        switch (fields.first, fields.last) {
        case _ where abs(age) > 12:
            result.title = "Helper unavailable"
            result.detail = "Sleep status unconfirmed."
        case (_, "active") where fields.count == 2 && (fields.first == "AC" || result.onBattery):
            // Keep the last confirmed glow while the helper releases its override.
            result.active = true
            result.pending = !enabled
            result.showPowerState()
        case (_, "external"):
            result.title = "Sleep disabled"
            result.detail = "Another setting is active."
        case ("battery", "idle") where enabled && !batterySupported:
            result.title = "On battery"
            result.detail = "Update the power helper for battery support."
        case (_, "idle") where !enabled:
            result.showPowerState()
        case (_, "idle"), (_, "active"), (_, "acquire"), (_, "release"):
            // Older helpers publish "release" for one poll before confirming idle.
            result.active = fields.last == "release"
            result.pending = true
            result.showPowerState()
        default:
            result.title = "Check power helper"
            result.detail = "Sleep status unconfirmed."
        }
        return result
    }
}
