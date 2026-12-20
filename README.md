# Plugged

**Close your MacBook. Keep it running.**

Plugged is a small, open-source macOS menu bar app for running a MacBook with the lid closed and no external display. Leave a local AI agent working, disconnect from Screen Sharing, and come back to the same machine later.

![Plugged menus showing Keep Awake disabled (left) and enabled (right).](docs/plugged.png)

## Why I built it

I use a spare MacBook as a remote Codex machine. With the lid closed, everything worked until I disconnected Screen Sharing. The Mac went to sleep and Codex went offline.

I wanted to close the Screen Sharing window and let the work continue. Plugged gives me one switch for that. The display can turn off, the Mac can lock, and the power helper remembers my choice across restarts.

## When it’s useful

- **AI agents** — Let Codex or Claude Code keep working in a local checkout while you’re away.
- **Remote development** — Reconnect over SSH or Screen Sharing without leaving a monitor attached.
- **Builds and home servers** — Run Xcode tests, a self-hosted CI runner, or a media server on a spare MacBook.

If you only need the display to turn off while the lid stays open, try **System Settings → Battery → Options → Prevent automatic sleeping on power adapter when the display is off** first. Closing the lid can still put the Mac to sleep.

Plugged handles sleep only. You’ll need to configure remote access separately. Plugged doesn’t open network ports, sign you in, or restart your agents after a reboot.

> **Install and use at your own risk.** It works on my machine. I tested the original version on an Apple silicon MacBook running macOS 27.3 with the lid closed and Screen Sharing disconnected. I verified the updated helper on battery with the lid open. I haven’t repeated the closed-lid test on battery.
>
> Plugged uses `pmset disablesleep`, a **system-wide setting undocumented in the macOS 27.3 manual page**. It can change or stop working after an update. The battery can drain while the lid is closed. If the helper stops unexpectedly, sleep can stay disabled. Keep the Mac ventilated and confirm sleep is restored before putting it in a bag.

## What you’ll see

Click the power switch below the MacBook or drag it right to keep the Mac awake. Drag it left to allow normal sleep. When macOS confirms the change, the menu bar bolt fills or empties and the MacBook glow fades in or out. The display can turn off and the screen can lock independently.

An orange crossed-out plug appears in the upper-right corner of the menu when you unplug. **Unplugging does not restore normal sleep.** Turn Keep Awake off before packing your Mac away. If the lid is closed, turning it off can disconnect your remote session.

| Menu item | Effect |
| --- | --- |
| Open at Login | Opens the menu when you sign in and asks the helper to recheck the saved setting. |
| Quit Plugged… (⌘Q) | Choose **Quit Menu** to leave Keep Awake unchanged, **Quit All** to turn it off and quit, or **Cancel** to stay in the app. The helper stays installed and Open at Login is unchanged. |
| Uninstall Power Helper | Stops the helper, releases its override and removes the login item. |

After a restart, the system helper reads the last saved Keep Awake setting, even if Open at Login is off. If you left it on, it resumes on battery or external power. Turning it off or choosing **Quit All** saves the off state.

## Build and install

You’ll need Xcode 26 or later, Python 3 and an administrator account. The project targets macOS 13 or later and uses local signing. It has no third-party dependencies.

1. Download the [source](https://github.com/henribredt/Plugged/archive/refs/heads/main.zip) or clone this repository. Open `Plugged.xcodeproj` and select **Plugged → My Mac**.
2. Choose **Product → Build**. Find `Plugged.app` under **Products**, reveal it in Finder and copy it to **Applications** before launching. The login item remembers that location.
3. Open Plugged. Review the helper prompt and approve the macOS administrator dialog if you want to proceed. Setup enables both the power rule and Open at Login.
4. Wait for the filled bolt in the menu bar. Test from another device while you’re still near the Mac. Close the lid, disconnect Screen Sharing, wait a minute and reconnect.
5. Open the lid and unplug the charger. Check for the orange crossed-out plug and a filled bolt. Turn Keep Awake off to restore normal sleep.

For a command-line build, run these from the repository root with Xcode selected.

```sh
sh test.sh
xcodebuild -project Plugged.xcodeproj -scheme Plugged -configuration Release \
  -destination 'platform=macOS' -derivedDataPath build build
```

The app is in `build/Build/Products/Release/`. The tests use simulated power readings and never change the Mac’s sleep settings.

## Why administrator access?

A [small shell script](helper.sh) runs as root under launchd. It waits for a one-byte notification from the menu, with a three-second timeout to catch charger changes and missed notifications. It uses `pmset -a disablesleep 1` on battery or AC and `pmset -a disablesleep 0` to release its override. The menu app itself runs as your user. Review the [helper notes](HELPER.md) for file locations, failure handling and limitations.

## Update, remove or recover

For a menu-only update, choose **Quit Plugged…** and then **Quit Menu**, replace Plugged in Applications and reopen it. The existing background helper stays active. Older helpers still poll every three seconds. The updated menu verifies their changes directly with macOS to avoid waiting for a second poll. Battery support and immediate notifications require the updated helper.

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
