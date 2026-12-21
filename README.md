![Keep your MacBook awake with the lid closed. The full Plugged menu shows Keep Awake on and Open at Login checked.](docs/plugged.png)

## How I build apps from my phone

I leave my MacBook plugged in on my desk at home, connected to Wi-Fi and running Codex. Before I head out, I turn on **Keep Awake** in Plugged and close the lid.

On the go, I open [Codex in the ChatGPT mobile app](https://openai.com/index/work-with-codex-from-anywhere/) and pick up the same conversation. I can ask Codex to change a screen, review a screenshot on my phone, and ask for another tweak. The code, builds, and tests stay on my MacBook.

Plugged also works with other coding agents, long-running builds, and home servers.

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
