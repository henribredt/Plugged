![Turn your MacBook into an always-on AI development server. Keep the lid closed and your agents running. No external monitor required. The menu shows Keep Awake on and Open at Login checked.](docs/plugged.png)

# Plugged

Plugged is a macOS menu bar app that **keeps your MacBook awake with the lid closed**. Your screen can stay locked, and you don’t need an external monitor.

**Keep coding from your phone or tablet.** Start a task with your AI coding agent, turn on Keep Awake and close the lid. Leave your MacBook plugged in and online. If your agent supports remote access, use its mobile app to review changes and run tests on your Mac.

Plugged also lets long builds finish and keeps local development servers available on your network.

## Install

### 1. Check requirements

You need macOS 13 or later, administrator access, and Apple’s Command Line Tools with the macOS 26 SDK or newer. You don’t need full Xcode or an Apple developer account.

If you don’t have the tools, run `xcode-select --install` in Terminal and wait for installation to finish.

### 2. Build and open Plugged

Paste the command into Terminal to build Plugged locally and open it from Applications.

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

## How I use Plugged

I almost sold my old MacBook Air. Now it’s my development server for iOS apps and other projects. I keep my project files there and my personal data off it, so I’m comfortable giving Codex Full Disk Access and letting it control the Mac. Plugged keeps it awake at home with the lid closed.

From my iPhone or iPad, I ask Codex to build the app on my MacBook, run it in Simulator and send me screenshots. When my device is on the same network as the MacBook, I can also have Codex install the build directly on it and try out the changes right away.

My favorite part is polishing the UI on iPad. If a button looks a few pixels off, I mark up a screenshot with Apple Pencil and send it back to Codex. It’s a fun way to get the details right.

## Good to know

- **On battery** — A crossed-out plug icon in the Plugged menu lets you know your MacBook is running on battery. You can leave Keep Awake on or switch it off to save power. Before packing your MacBook away, we recommend turning it off to limit heat buildup.
- **Power helper** — Plugged installs a small helper that runs with administrator privileges and uses an undocumented macOS setting to prevent sleep with the lid closed.
- **Uninstall** — Choose Uninstall Power Helper… before deleting Plugged.

Plugged is open source. If you’d like a quick sanity check before installing, you can ask your AI agent to review the entire codebase and explain what Plugged changes on your Mac.

[How the power helper works](HELPER.md) · [Restore normal sleep](HELPER.md#restore-normal-sleep) · [MIT license](LICENSE)
