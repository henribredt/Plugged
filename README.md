![Close your MacBook. Keep agents running. Plugged’s menu shows Keep Awake switched on.](docs/plugged.png)

# Plugged

Start a coding agent on your MacBook, disconnect from Screen Sharing, and come back to a running machine. **Plugged keeps macOS awake with the lid closed**, even without an external display.

I built it after my spare MacBook went to sleep every time I ended a remote session. Plugged works at the system level, so it needs no agent integrations. It also works for long builds, local models, and development servers.

[Install](#install) · [How it works](#how-it-works) · [Remove Plugged](#remove-plugged) · [MIT license](LICENSE)

## How it works

Turn on **Keep Awake** in the menu bar. A small background helper changes the Mac’s sleep setting. The lightning bolt lights up when macOS confirms the change. The display can still turn off and the screen can lock.

Plugged keeps the computer awake. Your agent still needs to run independently of the connection you close. For a terminal agent over SSH, use a persistent session such as `tmux`. Set up remote access separately. Plugged doesn’t open network ports or restart jobs after a reboot.

## Before you close the lid

- **Stay ventilated.** Unplugging shows an orange crossed-out plug and leaves Keep Awake on. The battery can drain and the Mac can get warm. Turn Keep Awake off before putting it in a bag.
- **Know what stays on.** The helper remembers the setting across restarts. **Quit Menu** leaves it unchanged. **Quit All** turns it off. **Open at Login** controls only the menu.
- **Review the helper.** Setup requests administrator approval for a system-wide service. It uses the undocumented `pmset disablesleep` option, which may change with macOS updates. If the helper fails, sleep can stay disabled. [Inspect the helper](helper.sh) or [read the recovery instructions](#restore-normal-sleep).

I tested the original version on an Apple silicon MacBook with the lid closed and Screen Sharing disconnected. I tested battery operation with the lid open. Try your own setup before relying on it remotely.

## Install

You’ll need macOS 13 or later, administrator access, and Apple Command Line Tools with the macOS 26 SDK or newer. No full Xcode installation or Apple developer account is required.

1. [Download the source ZIP](https://github.com/henribredt/Plugged/archive/refs/heads/main.zip) and unzip it.
2. Open Terminal in the extracted folder. If you haven’t installed the tools, run `xcode-select --install` and let the installation finish.
3. Review [the build script](Build.command), then run the following command.

```sh
sh Build.command
```

4. Finder highlights **Plugged.app**. Drag it into **Applications** and open it there.
5. Choose **Install & Enable** and approve the macOS prompt. This turns on Keep Awake and Open at Login. You can change either in the menu.

The app is built and signed locally on your Mac. It isn’t notarized. If macOS blocks a downloaded copy, review [Apple’s guidance](https://support.apple.com/en-us/102445).

**Test before leaving home.** With the charger connected and the bolt lit, close the lid, disconnect Screen Sharing, wait a minute, then reconnect from another device. Confirm that your job made progress.

## Remove Plugged

Open the lid first so you don’t lose remote access. Choose **Uninstall Power Helper…** in the menu, then move Plugged to the Trash. Deleting the app alone leaves the helper running.

### Restore normal sleep

After removing the helper, check the system setting in Terminal.

```sh
ioreg -r -n IOPMrootDomain -d1 | grep SleepDisabled
```

If it says `Yes`, check whether another utility is managing sleep. If Plugged left the override enabled, restore normal sleep and verify that the check above returns `No`.

```sh
sudo pmset -a disablesleep 0
```

## Development

Run `sh test.sh` to simulate power changes and restarts without changing your Mac’s settings. See [HELPER.md](HELPER.md) for the service design and limitations.

For the full Icon Composer asset, open `Plugged.xcodeproj` in Xcode 26 or later. With Xcode selected, `sh package.sh` creates a locally signed, unnotarized disk image in `build/` for the current architecture. To update the helper, open the lid and uninstall the old helper before replacing Plugged and launching the new copy.
