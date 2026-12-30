<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="docs/images/banner-dark.png">
    <img src="docs/images/banner-light.png" alt="Nonstop. Close the lid. Keep working." width="100%">
  </picture>
</p>

<p align="center">A menu bar app that keeps your Mac awake, even with the lid closed.</p>

<p align="center">
  <a href="https://github.com/ChoSeongmin1128/nonstop/releases/latest"><img src="https://img.shields.io/github/v/release/ChoSeongmin1128/nonstop?label=release&color=3f7f63" alt="Latest release"></a>
  <img src="https://img.shields.io/badge/macOS-26%2B-4b5563" alt="macOS 26 or later">
  <a href="LICENSE"><img src="https://img.shields.io/badge/license-GPL--3.0-4b5563" alt="GPL-3.0 license"></a>
</p>

<p align="center">English | <a href="README.ko.md">한국어</a></p>

## Install

Requires macOS 26 or later.

```bash
brew install --cask choseongmin1128/tap/nonstop
```

Or download the DMG from [Releases](https://github.com/ChoSeongmin1128/nonstop/releases/latest) and drag Nonstop to Applications. Then open Nonstop. It lives in the menu bar, not in the Dock.

When you first turn Nonstop on, it opens System Settings so you can [allow it in the background](#permissions).

## Features

- Keeps the Mac awake with the lid closed, on battery or power, without an external display
- Turns off after 2 hours, at a time you pick, or when you say so
- Dims the screen when idle without locking the Mac, or keeps the display on
- Turns on by itself when you plug in the power adapter or join a chosen Wi-Fi network
- Turns off when the battery is low (20% by default), and when macOS throttles for heat with the lid closed and no external display. Turns back on when the Mac cools down
- Optionally slows down apps to save battery while the lid is closed with no power adapter or external display. You choose which apps stay at full speed
- Lets scripts and AI agents keep the Mac awake with `nonstopctl`
- Available in English, Korean, Japanese, and Simplified Chinese

Turning on with the power adapter is enabled by default. You can turn it off in Settings.

## Command line

Agents say who they are and when they will be done. They can only turn off what they turned on, and they cannot override the battery and heat limits.

```bash
nonstopctl on --agent my-agent --for 2h --note "Running tests"
nonstopctl on --agent my-agent --until 22:30
nonstopctl status --json
nonstopctl off --agent my-agent
```

`status` also tells whether Nonstop is slowing down apps to save battery (`isSavingBattery` in JSON), so an agent can put off heavy builds. The app that ran `nonstopctl on` is not slowed down until its request ends.

To light up a dimmed screen for a person to look at:

```bash
nonstopctl screen on --agent my-agent --for 10m
nonstopctl screen off --agent my-agent
```

Use a different name for each session. Nonstop must be open. Homebrew links `nonstopctl` for you. If you installed from the DMG, run `/Applications/Nonstop.app/Contents/MacOS/nonstopctl`.

## Permissions

| Permission | When | Why |
|---|---|---|
| Background App Activity | Once, needs an administrator | Runs the helper that changes the system sleep setting |
| Location | Only if you use the Wi-Fi condition | macOS does not reveal the Wi-Fi network name without it |

Nonstop does not ask for Accessibility, Screen Recording, or Full Disk Access.

## How it works

A small helper runs as root and sets `pmset disablesleep` to 1 while Nonstop is on. This is the setting that lets a Mac stay awake with the lid closed and no display attached. The helper sets it back to 0 when Nonstop turns off, quits, or crashes, and it leaves the setting alone if something else had already turned it on.

To save battery, the app moves other apps to the background priority that macOS uses for its own background work, the same as `taskpolicy -b`. It does this only while the lid is closed with no power adapter or external display, and undoes it as soon as that changes. If Nonstop crashes, the helper restores the apps. This is off by default. macOS itself, T3 Code, and common remote access and VPN apps are not slowed down, and you can change the apps in Settings.

To check the sleep setting yourself, look for `SleepDisabled` in the output of `pmset -g`.

## Known limitations

- A closed Mac that stays awake gets warm and uses battery. Do not leave it running in a bag.
- On macOS 26, staying awake with the lid closed, battery limits, and external displays have not been tested yet.
- Running closed without an external display has been tested for 8 hours on a power adapter and for about 40 minutes on battery.
- Dimming has been tested on external displays, not yet on the built-in display. Displays without DDC/CI go black, but their backlight stays as it is.
- Scheduled wake is included, but waking a sleeping Mac has not been confirmed yet.
- How much battery slowing down apps saves has not been measured yet.
- Nonstop cannot prevent a lock you trigger yourself, such as with a hot corner.
- A video that starts after the screen has dimmed does not bring the screen back. Move the mouse or press a key.

## Uninstall

Turn Nonstop off and quit it first.

```bash
brew uninstall --cask nonstop          # keeps settings and history
brew uninstall --zap --cask nonstop    # removes them too
```

If you installed from the DMG, move Nonstop from Applications to the Trash. To remove settings and history as well, delete `~/Library/Application Support/Nonstop` and `/Library/Application Support/Nonstop`.

If the Mac still does not sleep, run `pmset -g | grep SleepDisabled`. If it shows 1 and no other app needs it, run `sudo pmset -a disablesleep 0`.

## Build from source

You need Xcode 27.3 and a Developer ID Application certificate. The app and its helper only talk to code signed by the same team, so an unsigned build cannot keep the Mac awake.

```bash
swift test
Scripts/build-app.sh    # creates .work/build/Nonstop.app
```

See [CONTRIBUTING.md](CONTRIBUTING.md) for translations and pull requests.

## License

[GPL-3.0](LICENSE). Updates are delivered with [Sparkle](https://sparkle-project.org), which has its own license.
