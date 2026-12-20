![Plugged keeps your Mac awake with the lid closed. Run an AI coding agent on your Mac and check in from your phone.](docs/plugged.png)

# Plugged

**Plugged is a Mac menu bar app that keeps your MacBook awake when you close the lid.** Normally, closing the lid puts your Mac to sleep. Work running on it pauses, and your Mac can appear offline when you try to connect from another device.

Turn on **Keep Awake** and leave your MacBook on your desk with the lid closed. Your apps can keep working without an external monitor or an open Screen Sharing window.

[Install Plugged](#install) · [How it works](#how-it-works) · [Before you close the lid](#before-you-close-the-lid)

## Work from your phone while your Mac stays home

Imagine you ask an AI coding agent to fix a bug and run the tests. You need to leave before it finishes. With Plugged on, you can close the lid and take just your phone.

If your agent supports remote control, use its mobile app to check the test results, answer a question, or ask it to try another fix. The agent still has your project files and development tools on the Mac.

**Your remote app provides the connection. Plugged keeps the Mac awake.** Set up remote access first and leave your Mac connected to the internet. Plugged works with any agent that runs on your Mac, without a separate integration.

## Other reasons to keep the lid closed

- **Use a spare MacBook as a remote workstation.** End a Screen Sharing session and reconnect later from another computer. This is why I built Plugged. My spare Mac kept falling asleep as soon as I disconnected.
- **Let a long job finish.** Close the lid while Xcode builds an app, a test suite runs, or a video exports.
- **Run a home server.** Leave a local AI model, development server, or media library available to other devices on your network.

## How it works

Click the lightning bolt in the menu bar and turn on **Keep Awake**. A background helper changes the Mac’s sleep setting. The bolt lights up when macOS confirms the change. The display can still turn off and the screen can lock. Switch it off to restore normal sleep.

If you run an agent in a remote terminal over SSH, use a persistent session such as `tmux` so it survives a disconnect. Plugged doesn’t open network ports, sign you in, or restart jobs after a reboot.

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

**Try it before you leave.** Connect the charger, turn on Keep Awake, and start a task on your Mac. Close the lid and disconnect Screen Sharing if you’re using it. After a minute, open your agent’s remote app on your phone and check that the task is progressing. To test access away from home, use mobile data instead of your home Wi-Fi.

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
