<p align="center">
  <img src="Recursos/Pulso.png" width="128" alt="Pulso icon">
</p>

<h1 align="center">Pulso</h1>

<p align="center">A tiny menu bar monitor for Apple Silicon Macs: CPU temperature, CPU and RAM usage, and a colored battery icon.<br>
Plus one handy extra: quit apps when you click the red X.</p>

<p align="center">
  <a href="https://pulsoapp.pages.dev">Website</a> · <a href="../../releases/latest">Download</a> · <a href="https://ko-fi.com/vitorsb">Buy me a coffee ☕</a>
</p>

<p align="center">
  <img src="docs/panel.png" width="320" alt="Pulso panel">
</p>

## Features

- **Menu bar readout:** CPU temperature, CPU usage and RAM usage in small labeled blocks, plus a battery icon that shows the percentage and changes color (green above 50%, yellow from 21% to 50%, red at 20% and below).
- **Panel:** temperature cards for the CPU and battery, usage bars, memory pressure (Normal, Warning, Critical), free disk space for your Mac's drive and any external drives (the bar turns orange above 80% full and red above 90%), battery state, cycle count and health, and system uptime.
- **Game Mode timer:** when macOS turns on Game Mode (the rocket in the menu bar), an orange **GAME** block shows how long you've been playing. It turns red with a ⚠️ when the CPU reaches 85 °C or 90% usage. The panel shows the timer and, after you quit the game, how long your last session lasted.
- **Quit apps with the red X:** when you close an app's last window, Pulso quits the app, like on Windows. Finder is never quit, and an app that is asking "Save changes?" stays open. It also works with apps that draw their own window buttons, like Steam. This option is off by default, lives in Settings (the gear) and needs Accessibility permission.
- **Choose what you see:** the gear in the panel opens Settings, with a switch for each item in the menu bar (Game Mode timer, CPU temperature, CPU usage, RAM usage, battery) and each panel section. Your choices are remembered.
- **Smooth opening:** the menu bar panel fades in and drops down slightly, like other Mac menus.
- **Resizable panel window:** drag the bottom edge to make it shorter and scroll the rest with the trackpad.
- **Open at login.**

Pulso doesn't record your screen, doesn't touch your audio, and doesn't connect to the internet.

## Requirements

- A Mac with Apple Silicon (M1 or later). The temperature sensors it reads only exist on Apple Silicon.
- macOS 13 Ventura or later.

## Install

1. Download `Pulso.dmg` from the [latest release](../../releases/latest) and open it.
2. Drag Pulso to the Applications folder.
3. Pulso isn't signed with a paid Apple Developer ID, so macOS blocks it the first time. Open it once, click **Done**, then go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway** next to Pulso. The installer window shows these steps too.

To use **Quit apps with the red X**, open Settings (the gear in the panel), turn it on, click **Grant Accessibility access…** and turn Pulso on in the list.

## Build from source

You only need Apple's Command Line Tools (`xcode-select --install`). No Xcode project.

```bash
git clone https://github.com/vitorsb21/pulso.git
cd pulso
./build.sh
open Pulso.app
```

To make the installer (`Pulso.dmg`, with the drag-to-Applications window), run `./empacotar.sh`.

If a code signing certificate named `Pulso Local Signing` is in your keychain, `build.sh` signs with it, so macOS keeps the Accessibility permission between builds. Otherwise it signs ad-hoc.

The app icon is drawn in code: `swiftc Ferramentas/gerar-icone.swift -o /tmp/gerar && /tmp/gerar chip Recursos/Pulso.png`.

## How it works

- Temperatures come from the Apple Silicon sensor hub (IOHIDEventSystem). That's a private macOS API, which is why Pulso can't be on the Mac App Store.
- CPU usage comes from `host_processor_info`, memory from `host_statistics64` (the same formula as Activity Monitor), the battery from IOKit power sources, and free disk space from the same "available" number Finder shows.
- Game Mode is detected through the system notification `com.apple.system.game_mode_status_changed` (not an official Apple API).
- "Quit with the red X" watches for clicks on window close buttons through the Accessibility API, then quits the app if it has no windows left.

## Support

Pulso is free. If it makes your day a little easier, you can [buy me a coffee on Ko-fi](https://ko-fi.com/vitorsb) ☕

## License

Copyright © 2026 Vitor Baltazar.

Pulso is free software, released under the [GNU General Public License v3.0](LICENSE) starting with version 1.8. You can use, study, share and change it, but any copy or modified version you distribute must also be released under the GPL-3.0, with its source code. Versions 1.0 to 1.7 were released under the MIT License.
