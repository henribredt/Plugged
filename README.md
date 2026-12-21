![Keep your MacBook awake with the lid closed. The full Plugged menu shows Keep Awake on and Open at Login checked.](docs/plugged.png)

# Plugged

**Plugged keeps your MacBook awake with the lid closed.** Leave a coding agent running and control it from your phone or tablet through its remote app. Builds and local servers keep running too.

## Install

You’ll need macOS 13+, administrator access, and Apple Command Line Tools with the macOS 26 SDK or newer. Install the tools with `xcode-select --install` if needed.

```sh
git clone https://github.com/henribredt/Plugged.git && cd Plugged && sh Build.command --install
```

Already cloned? Run `sh Build.command --install` in the project folder. The [script](Build.command) builds locally without full Xcode or a developer account. If Finder opens instead of Plugged, drag the app into Applications and open it there.

Choose **Install & Enable** to approve the system-wide helper and turn on Keep Awake and Open at Login.

## Before you close the lid

- **Test remote access first.** Plugged controls sleep. Your remote app handles the connection.
- **Unplugging, quitting the menu, or restarting leaves Keep Awake on.** Turn it off before putting your MacBook in a bag to avoid heat and battery drain.
- **To uninstall**, open the lid and choose **Uninstall Power Helper…** before deleting Plugged.

The helper uses an undocumented macOS setting that may change with updates. [How it works and how to restore sleep](HELPER.md) · [MIT license](LICENSE)
