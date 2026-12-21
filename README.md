![Keep your MacBook awake with the lid closed. The full Plugged menu shows Keep Awake on and Open at Login checked.](docs/plugged.png)

# Plugged

Plugged is a macOS menu bar app that **keeps your MacBook awake with the lid closed**. No external monitor required. The screen can lock while your apps keep running.

- **Control a coding agent remotely.** Leave your MacBook plugged in at home. From your phone or tablet, use your agent’s remote app to review changes, give feedback, and run tests against the files on your Mac.
- **Let long jobs finish.** Close the lid while a build, video export, or download runs.
- **Host a local service.** Keep a development server or AI model available to other devices on your network.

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
