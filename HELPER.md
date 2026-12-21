# How the power helper works

The helper uses `pmset -a disablesleep 1` to prevent sleep and `pmset -a disablesleep 0` to allow it again. The `disablesleep` option is undocumented and its behavior may change with macOS updates.

## What happens when you use Plugged

- **Install & Enable** installs a system service with administrator approval, enables Keep Awake and turns on Open at Login.
- **Keep Awake** works on battery and external power. Unplugging leaves the setting unchanged. The menu app listens for macOS power-source changes even when the menu is closed. On battery, the active bolt turns orange and the menu shows a crossed-out plug.
- **Quit Menu** closes the menu app and leaves the setting unchanged. **Quit All** turns Keep Awake off and waits for the helper to confirm it has released its override. The helper stays installed.
- **After a restart**, macOS starts the helper, which reads the saved setting. Open at Login controls only whether the menu app launches when you sign in.
- **Uninstall** — Choose Uninstall Power Helper… before deleting Plugged. Removal stops the service, restores sleep if Plugged owns the override, and removes the helper files and login item. Restoring sleep can disconnect a remote session.

## What runs with privileges

Both [Build.command](Build.command) and the Xcode project run [generate.py](generate.py) to package the checked-in shell source inside a launchd property list. The Base64 data is a transport encoding. You can inspect the complete script in [helper.sh](helper.sh).

The [menu app](main.swift) requests macOS authorization for installation and removal. It never asks for a password in its own UI. Installation creates a root-owned state directory, validates the plist, then registers the system job. A rejected bootstrap removes the staged files so a retry can succeed. An abrupt interruption can still require manual cleanup.

| Location | Purpose |
| --- | --- |
| `/Library/LaunchDaemons/local.plugged.power.plist` | System job containing the script. It runs independently of the menu and restarts under launchd. |
| `/Library/Application Support/Plugged/` | Root-owned directory with mode 0755. The helper checks its owner and permissions before starting. |
| `enabled` in that directory | Mode 0600, owned by the installing user. The helper reads at most two bytes. Only the single byte `1` enables the rule. |
| `wake` in that directory | Mode 0600 named pipe owned by the installing user. A byte wakes the helper to reread the setting. The byte carries no command or setting. |
| `owned` and `status` in that directory | Root-managed recovery marker and latest power state. Neither contains a password, account name or activity history. |
| `~/Library/LaunchAgents/local.plugged.menu.plist` | Optional per-user login item containing the local app path. |

The helper uses macOS’s /bin/bash for a timed read. It checks power on notification or after three seconds, including when the menu is closed. Older helpers without the pipe may respond more slowly and may require an update to work on battery.

The helper uses a fixed system search path and fixed commands. It never executes the contents of the user’s toggle file. Other programs running as that user can also change the toggle. This is a machine-wide rule intended for a single-user Mac.

## Failure behavior and limits

- Plugged checks the current override before acquiring it. If it was already on without Plugged’s marker, the helper reports an external setting and leaves it alone.
- The marker is written before requesting the override. Plugged checks the result with `ioreg` and keeps the marker until it verifies sleep is allowed again. A failed reset is retried on subsequent polls.
- Unknown power readings or a malformed toggle trigger a release attempt. A stale status is shown as unverified. If the job cannot run, a persisted override may require [manual recovery](#restore-normal-sleep).
- macOS provides one shared setting. The marker cannot distinguish changes made by other utilities while Plugged is active. Avoid running multiple tools that control this setting.
- If macOS cannot report the current power source, the app falls back to the helper’s last fresh reading. Plugged cannot wake a Mac that has already gone to sleep or unlock FileVault after a restart.

## Validation

Run `sh test.sh` to exercise the helper’s control loop with simulated inputs, including restarts and notification through the named pipe. Cases include charger changes, repeated polls, existing external overrides, unsuccessful writes, missing or malformed flags and unknown readings. The test stops before the production service entry point.

The Xcode release build and simulated checks pass. Both toggle directions were previously checked on battery with the lid open. Closed-lid battery use, a full reboot and removal still need hardware testing.

## Restore normal sleep

After removing the helper, check the system setting in Terminal.

```sh
ioreg -r -n IOPMrootDomain -d1 | grep SleepDisabled
```

If it says `Yes`, check whether another utility is managing sleep. If Plugged left the override enabled, restore normal sleep and verify that the check above returns `No`.

```sh
sudo pmset -a disablesleep 0
```

## Development

For the full Icon Composer asset, open `Plugged.xcodeproj` in Xcode 26 or later. With Xcode selected, `sh package.sh` creates a locally signed, unnotarized disk image in `build/` for the current architecture. To update the helper, uninstall the old helper before replacing Plugged and launching the new copy.
