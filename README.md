![Keep your MacBook awake with the lid closed. The full Plugged menu shows Keep Awake on and Open at Login checked.](docs/plugged.png)

# Plugged

Plugged is a macOS menu bar app that **keeps your MacBook awake with the lid closed**. No external monitor required. The screen can lock while your apps keep running.

- **Control a coding agent remotely.** Leave your MacBook plugged in at home. From your phone or tablet, use your agent’s remote app to review changes, give feedback, and run tests against the files on your Mac.
- **Let long jobs finish.** Close the lid while a build, video export, or download runs.
- **Host a local service.** Keep a development server or AI model available to other devices on your network.

## Install

### 1. Check requirements

You need macOS 13 or later, administrator access, and Apple’s Command Line Tools with the macOS 26 SDK or newer. You don’t need full Xcode or an Apple developer account.

If you don’t have the tools, run `xcode-select --install` in Terminal and wait for installation to finish.

### 2. Build and open Plugged

Paste this into Terminal. The [build script](Build.command) runs locally and opens Plugged from Applications.

```sh
git clone https://github.com/henribredt/Plugged.git && cd Plugged && sh Build.command --install
```

<details>
<summary>Already cloned the repo, or did Finder open instead?</summary>

- **Already cloned?** Run `sh Build.command --install` from the Plugged folder.
- **Finder opened?** Drag **Plugged.app** into **Applications** and open it there. If you’re replacing an existing copy, choose **Quit Plugged… → Quit Menu** first.

</details>

### 3. Enable Keep Awake

Click **Install & Enable** and approve the macOS administrator prompt. This installs the system-wide power helper and turns on **Keep Awake** and **Open at Login**.

A filled lightning bolt in the menu bar means Keep Awake is active.

## Good to know

- **On battery** — Keep Awake stays on when you unplug your MacBook. A crossed-out plug appears in the Plugged menu. Switch Keep Awake off before packing your MacBook away to avoid heat buildup and battery drain.
- **How it works** — The helper uses an undocumented macOS setting that may change with updates.
- **Uninstall** — Open the lid and choose **Uninstall Power Helper…** before deleting Plugged.

*Works on my machine. Use at your own risk.*

[Power helper and sleep recovery](HELPER.md) · [MIT license](LICENSE)
