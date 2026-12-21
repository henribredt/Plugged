![Keep your MacBook awake with the lid closed. The full Plugged menu shows Keep Awake on and Open at Login checked.](docs/plugged.png)

# Plugged

Plugged is a macOS menu bar app for turning a spare MacBook into a remote workstation.

- **No external monitor required.** Your MacBook can finish a build, run tests, or host a server with just the charger connected.
- **One switch for the whole Mac.** Turn Keep Awake on or off for all apps at once. The screen can still lock.
- **Remembers your setting.** Keep Awake stays on after you quit the menu or restart your Mac.

I built Plugged because closing my MacBook put it to sleep and took my coding agent offline. Now I can start a test run, close the lid, and leave my MacBook plugged in at home. If a test fails while I’m out, I can ask [Codex](https://openai.com/index/work-with-codex-from-anywhere/) from my phone to fix it and run the tests again.

## Install

You’ll need macOS 13+, administrator access, and Apple Command Line Tools with the macOS 26 SDK or newer. Install the tools with `xcode-select --install` if needed.

```sh
git clone https://github.com/henribredt/Plugged.git && cd Plugged && sh Build.command --install
```

Already cloned? Run `sh Build.command --install` in the project folder. The [script](Build.command) builds locally without full Xcode or a developer account. If Finder opens instead of Plugged, drag the app into Applications and open it there.

Choose **Install & Enable** to approve the system-wide helper and turn on Keep Awake and Open at Login.

## Before you close the lid

- **Test remote access first.** Plugged controls sleep. Your remote app handles the connection.
- **Unplugging leaves Keep Awake on.** Turn it off before packing your MacBook away to avoid heat and battery drain.
- **To uninstall**, open the lid and choose **Uninstall Power Helper…** before deleting Plugged.

The helper uses an undocumented macOS setting that may change with updates. [How it works and how to restore sleep](HELPER.md) · [MIT license](LICENSE)
