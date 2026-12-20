# Plugged

The installed copy is in Applications. Look for a plug or lightning bolt in the menu bar. Choose Install Power Helper if setup was cancelled. Approve the local macOS administrator prompt.

The lightning bolt means the helper saw AC power and verified the system sleep override. The helper checks every three seconds. Display sleep and screen locking remain independent. Keep the computer ventilated. Check that normal sleep has returned before putting it in a bag.

The checkbox controls the system-wide sleep override. Open at Login controls only the menu app. Quitting the menu leaves the helper running. After reboot, FileVault and apps like Codex may still require an interactive login.

## Removal and recovery

Open the lid first. Choose Uninstall Power Helper from the menu, approve the prompt, then move the app to Trash. Removing only the app leaves the helper installed.

The helper uses the undocumented pmset disablesleep setting. If the helper stops working while the override is active, it can remain set on battery. With the lid open, remove the helper using the menu and check the setting with the following command.

    ioreg -r -n IOPMrootDomain -d1 | grep SleepDisabled

If Plugged left SleepDisabled set to Yes after the helper was stopped, restore normal sleep with the following command.

    sudo pmset -a disablesleep 0

## Build and test

Open `Plugged.xcodeproj` in Xcode, select the Plugged scheme and My Mac, then choose Product → Build. Xcode runs `generate.py` with the system Python 3 to embed `helper.sh` as a launchd property list. The app uses local signing and requires no third-party packages.

For a command-line release build with Xcode selected, run these commands from the repository root.

```sh
sh test.sh
xcodebuild -project Plugged.xcodeproj -scheme Plugged -configuration Release -destination 'platform=macOS' -derivedDataPath build build
```

The tests simulate power and sleep states without touching system settings. The built app is at `build/Build/Products/Release/Plugged.app`. Copy it to Applications before launching so the login item points at a stable path.

The helper runs from `/Library/LaunchDaemons/local.plugged.power.plist` and stores state under `/Library/Application Support/Plugged`. Rebuilding the app leaves an existing helper in place. To update the helper, open the lid, uninstall the old helper via the menu, then launch the new app.
