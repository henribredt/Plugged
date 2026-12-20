# Plugged

Keep a MacBook awake with the lid closed while it’s plugged in. Unplug it and Plugged restores normal sleep behavior.

I built Plugged to use a spare MacBook as a remote Codex machine. Everything worked over Screen Sharing until I closed the session. With the lid down, the Mac went to sleep and Codex went offline. I wanted to close the window and let the work continue, without leaving a monitor attached.

It’s also handy for a home development server, a long Xcode build, or a media library you want to reach from another device. You still need to set up remote access separately. Plugged doesn’t open network ports, sign you in, or restart your apps after a reboot.

> **Install and use at your own risk.** It works on my machine. I tested the original version on an Apple silicon MacBook running macOS 27.3 with the lid closed and Screen Sharing disconnected. The revised 1.1 helper has passed simulated tests. I haven’t repeated that hardware test with 1.1.
>
> Plugged uses `pmset disablesleep`, a **system-wide setting undocumented in the macOS 27.3 manual page**. It can change or stop working after an update. If the helper stops unexpectedly, sleep can stay disabled even on battery. Keep the Mac ventilated and confirm sleep is restored before putting it in a bag.

## What you’ll see

Click Plugged in the menu bar and choose **Stay Awake When Plugged In** to toggle the setting. A checkmark means the rule is enabled. Both checkmarks update immediately and the menu stays open. While the helper applies the change, **Stay Awake When Plugged In** dims and spinners appear beside it and in the menu bar. **Open at Login** stays available. The menu signals the helper immediately after a click. It also checks power every three seconds. Once it confirms the change, the bolt returns and the MacBook glow fades in or out. **Turning off Stay Awake with the lid closed can disconnect your remote session.** The MacBook in the menu lights up and the menu bar bolt fills in when the helper confirms that sleep is disabled on AC power. An outlined bolt means Plugged hasn’t confirmed an active override. Hover over the bolt for details. The display can turn off and the screen can lock independently.

| Menu item | Effect |
| --- | --- |
| Open at Login | Starts the menu app when you sign in. |
| Quit Menu Only | Hides the menu. The background helper keeps running. |
| Uninstall Power Helper | Stops the helper, releases its override and removes the login item. |

## Build and install

You’ll need Xcode 26 or later, Python 3 and an administrator account. The project targets macOS 13 or later and uses local signing. It has no third-party dependencies.

1. Download the [source](https://github.com/henribredt/Plugged/archive/refs/heads/main.zip) or clone this repository. Open `Plugged.xcodeproj` and select **Plugged → My Mac**.
2. Choose **Product → Build**. Find `Plugged.app` under **Products**, reveal it in Finder and copy it to **Applications** before launching. The login item remembers that location.
3. Open Plugged. Review the helper prompt and approve the macOS administrator dialog if you want to proceed. Setup enables both the power rule and Open at Login.
4. With the charger connected, wait for the filled bolt in the menu bar. Test from another device while you’re still near the Mac. Close the lid, disconnect Screen Sharing, wait a minute and reconnect.
5. Open the lid and unplug the charger. Check for **On battery** before relying on it away from home.

For a command-line build, run these from the repository root with Xcode selected.

```sh
sh test.sh
xcodebuild -project Plugged.xcodeproj -scheme Plugged -configuration Release \
  -destination 'platform=macOS' -derivedDataPath build build
```

The app is in `build/Build/Products/Release/`. The tests use simulated power readings and never change the Mac’s sleep settings.

## Why administrator access?

A [small shell script](helper.sh) runs as root under launchd. It waits for a one-byte notification from the menu, with a three-second timeout to catch charger changes and missed notifications. It uses `pmset -a disablesleep 1` on AC and `pmset -a disablesleep 0` to release its override. The menu app itself runs as your user. Review the [helper notes](HELPER.md) for file locations, failure handling and limitations.

## Update, remove or recover

For a menu-only update, choose **Quit Menu Only**, replace Plugged in Applications and reopen it. The existing background helper stays active. Older helpers still poll every three seconds. The updated menu verifies their changes directly with macOS to avoid waiting for a second poll. Immediate notifications require the updated helper.

To remove or replace the helper, **open the lid first.** Restoring sleep can disconnect your remote session. Choose **Uninstall Power Helper** before replacing the app or moving it to the Trash. Deleting the app alone leaves the helper running. For an update, launch the new copy and install its bundled helper.

If the Mac still won’t sleep, check the system setting in Terminal.

```sh
ioreg -r -n IOPMrootDomain -d1 | grep SleepDisabled
```

If it says `Yes`, first stop Plugged’s helper and check for other sleep utilities. If Plugged left the override on, run the following command and check for `No` again.

```sh
sudo pmset -a disablesleep 0
```

## License

[MIT](LICENSE)
