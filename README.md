<p align="center"><b>English</b> · <a href="README.pt-BR.md">Português (Brasil)</a></p>

<p align="center">
  <img src="docs/banner.png" width="100%" alt="BarStats: CPU, GPU, memory and network always in view in the macOS menu bar">
</p>

<p align="center">
  <img src="https://img.shields.io/badge/macOS-14%2B-111?logo=apple&logoColor=white" alt="macOS 14 or newer">
  <img src="https://img.shields.io/badge/Swift-6-F05138?logo=swift&logoColor=white" alt="Swift 6">
  <img src="https://img.shields.io/badge/AppKit-native-0A84FF" alt="Native AppKit">
  <img src="https://img.shields.io/badge/Apple_Silicon-arm64-555" alt="Apple Silicon">
  <a href="https://github.com/mandriaza/BarStats/releases/latest"><img src="https://img.shields.io/github/v/release/mandriaza/BarStats?label=version&color=34C759" alt="Latest version"></a>
</p>

<p align="center">
  <b>See what your Mac is doing right away, without opening Activity Monitor.</b><br>
  CPU and GPU usage, memory pressure and network speed right in the menu bar, as text or as tiny gauges with a needle.
  Light, native, in English and Portuguese, and with no Dock icon.
</p>

> The screenshots and the banner below still show the Portuguese interface; English captures are coming.

---

## Features

### Everything in the menu bar

- **CPU**: total usage, averaged over all cores.
- **GPU**: graphics card utilization, read from the system without an administrator password.
- **PRESS**: memory pressure, in the same colors as Activity Monitor: green (normal), yellow (warning) and red (critical).
- **Network**: download and upload per second (`↓1.2M ↑340K`), adding Wi-Fi and Ethernet.
- Updates every 1, 2 (default), 5 or 10 seconds. Numbers reserve a fixed width, so the bar never changes size or pushes other icons around.

<p align="center"><img src="docs/screenshots/barra-texto.png" width="657" alt="Menu bar in the Text style, on dark and light backgrounds"></p>

### Gauge style

- Each indicator becomes a tiny gauge with a needle, drawn like the app icon.
- Vector drawing: sharp on any display, in light or dark mode.
- The needle glides to the new value and the number counts along (14, 15, 16...). Both animations can be turned off.

<p align="center"><img src="docs/screenshots/barra-medidor.png" width="725" alt="Menu bar in the Gauge style, on dark and light backgrounds"></p>

### Your way

Choose what shows up and how. From top to bottom:

1. No labels: numbers only.
2. Monochrome gauge, with the pressure arc in the level's color (here, warning).
3. Gauges only, with no numbers or network, and compact spacing.
4. Critical pressure in red.

<p align="center"><img src="docs/screenshots/barra-variacoes.png" width="725" alt="Menu bar variations: no labels, monochrome gauge, gauges only and critical pressure"></p>

### Menu with the details

- **Header**: at the top, four compact blocks for CPU, GPU, memory and network, each with a small ring and a large number. The ring turns green, yellow or red by load (memory uses the pressure level, with the GB used below); network shows download and upload, or **Idle** when nothing moves. It follows light and dark mode, and VoiceOver reads all the values.
- Below it: disk (read and write per second, with free space), battery (percentage, state, time remaining, health and cycles) and temperatures (chip, SSD and battery). The battery and temperature lines are hidden on a Mac that does not have them.
- **CPU per core**: a **Cores** line with the load of each core. **E** is efficiency and **P** is performance (Apple silicon).
- **Local IP**: a line such as `Local IP: 192.168.0.29 (Wi-Fi)`, with the IPv4 address or, if there is none, the global IPv6. It is read locally, with no internet: BarStats never looks up your public IP.
- **Bluetooth**: the battery of connected keyboards, mice and trackpads that expose it to macOS through IOKit, without asking for Bluetooth permission. The line disappears when there is none. Limitation: devices that only expose the battery over GATT (some Logitech keyboards) and perhaps AirPods do not show up; Magic Mouse and Magic Keyboard have not been checked yet.
- Shortcuts to **History**, the app lists, the settings, **Open at Login**, **About BarStats** and **Quit** (⌘Q).
- **Open BarStats…** (⌘O) opens the app window, with a sidebar of panels (overview, CPU, GPU, memory, network, disk, battery, temperatures, apps, history, settings). While it is open BarStats shows in the Dock; closing it goes back to menu bar only. *The window is being built: the panels get their content in the next versions.*

<p align="center"><img src="docs/screenshots/cabecalho.png" width="446" alt="Menu header with CPU, GPU, memory and network rings, in light and dark mode"></p>

<p align="center"><img src="docs/screenshots/menu.png" width="845" alt="BarStats menu open, showing CPU, GPU, memory, pressure and network details"></p>

### Top apps

- **Top Apps by Memory**, **by CPU**, **by Network**, **by Disk** and **by Energy Use**: the top 5 (or 10, in Settings › Apps per List), with an app's helper processes added to the app (Chrome's helpers, for example, count as Chrome). Processes without an app get a readable name: a binary named after its version shows its folder (`claude`), and system services show their owner (`MTLCompilerService (Metal)`).
- Network shows each app's download and upload per second (`↓ 4 KB/s  ↑ 96 KB/s`) and hides anything under 100 B/s. It comes from `nettop`, which ships with macOS and needs no administrator password; the list appears about 2 seconds after the menu opens. Programs that start and stop within one reading interval (like a quick `curl`) may not show up.
- Disk shows each app's **activity**, reads and writes per second (`↓ 8 KB/s  ↑ 189 MB/s`), like the Disk tab of Activity Monitor; it is not the space an app takes up. It hides anything under 1 KB/s. A program that starts and stops between two readings may not show up. Free space appears on the **Disk** line at the top of the menu.
- Energy shows each app's **CPU** power in watts (`5.5 W`), from the energy macOS accounts per process (`ri_energy_nj`); it excludes the display, the GPU and the rest of the Mac, so it compares apps rather than measuring total consumption. It hides anything under 0.05 W.
- Memory is the same as the "Memory" column in Activity Monitor.
- The app lists only measure while the menu is open, so they cost nothing the rest of the time.
- Click an app to open a submenu: **Quit** (quits it normally), **Force Quit…** (asks for confirmation and warns that unsaved work is lost), **Show in Finder** and **Open Activity Monitor**. The app is found by its `.app` path, never by name or bare pid.
- The first three actions only exist for `.app` apps, never for BarStats, Finder, the Dock or the login window. Loose processes only get **Open Activity Monitor**.

<table align="center">
  <tr>
    <td><img src="docs/screenshots/apps-memoria.png" width="332" alt="List of the apps using the most memory"></td>
    <td><img src="docs/screenshots/apps-cpu.png" width="332" alt="List of the apps using the most CPU"></td>
    <td><img src="docs/screenshots/apps-rede.png" width="332" alt="List of the apps using the most network, with each one's download and upload"></td>
  </tr>
</table>

### History

- BarStats samples CPU, GPU, memory, network, disk and chip temperature **every 10 seconds, even with the menu closed**, and keeps up to 30 days on your Mac, in `~/Library/Application Support/BarStats/history.json` (about 1 MB). Older data has less detail: 10 seconds for the last 6 hours, 1-minute averages up to 48 hours and 10-minute averages up to 30 days.
- Open **History** in the menu for plain-language summaries of the last 24 hours (high CPU from one time to another and the app behind it, critical memory pressure, temperature peaks) and charts of CPU, memory, network download, disk writes and chip temperature.
- Nothing leaves the Mac. Turn off **Keep History** in Settings to stop recording and delete the file, or use **Clear History…** to erase it.
- Limits: the charts always cover a fixed 24 hours. The most active app is only recorded while the app lists are being measured (menu open), and the summary uses 80% as the threshold for critical memory pressure.

### The window

Besides the menu bar, BarStats has an optional window (**Open BarStats…**, ⌘O). It only exists while it is open: closing it returns the app to menu bar only, with nothing running for it.

- **Overview:** big rings for CPU, GPU, memory and network, plus cards for disk, battery and temperature; click a card to open its panel.
- **Hardware panels:** CPU (live chart, efficiency and performance cores in different colors), GPU, Memory (pressure, composition, swap), Network (speeds, local addresses), Disk (space and activity), Battery (state, health, cycles), Temperatures and Bluetooth. Hover any chart to read exact values.
- **Apps:** full lists by CPU, memory, network, disk or energy, with search and the same actions as the menu (Quit, Force Quit with confirmation, Show in Finder). BarStats, Finder, Dock and the login window can never be quit.
- **History:** 1 hour to 30 days, with battery charge and power, bigger charts with a hover tooltip, and the plain-language summary.
- **App details:** click any app in **Apps** for live charts (CPU, memory, disk, energy, network) and what it has open now: processes, threads, open files, ports and connections.
- **System:** model, chip, cores, macOS, uptime, thermal pressure, swap, displays, and the login items and background services.
- **Network:** Wi-Fi signal, noise, channel and standard (the network name asks for Location Services), interfaces, connections by app and an optional ping (off by default; the only feature that touches the network).
- **Disk and power:** every volume, SMART health, charger, voltage, current and battery flow.
- **Export:** History to CSV or JSON.
- **Shortcuts:** a "Measure the Mac" action for the Shortcuts app and Spotlight returns CPU, GPU, memory, network and disk in one sentence.
- **App history and alerts:** 30 days of energy, CPU and disk per app in History, GPU per app, crashes and diagnostics, and an optional alert for one app using a lot of CPU.
- **Settings** (⌘,): every option in one place; the menu keeps only the quick choices.

<p align="center"><img src="docs/screenshots/janela-visao-geral.png" width="760" alt="BarStats window, Overview panel, in light and dark mode"></p>

<p align="center"><img src="docs/screenshots/janela-cpu-apps.png" width="760" alt="BarStats window, CPU and Apps panels"></p>

<p align="center"><img src="docs/screenshots/janela-historico-ajustes.png" width="760" alt="BarStats window, History and Settings panels"></p>

<p align="center"><img src="docs/screenshots/janela-sistema-rede.png" width="760" alt="BarStats window, System and Network panels, in light and dark mode"></p>

<p align="center"><img src="docs/screenshots/janela-disco.png" width="760" alt="BarStats window, Disk panel with free space, read/write activity and volumes, in light and dark mode"></p>

<p align="center"><img src="docs/screenshots/janela-bateria.png" width="760" alt="BarStats window, Battery panel with charge, health and power details, in light and dark mode"></p>

### Performance

Measured on an Apple M4 (macOS 27.3), two 60-second runs side by side, each app with its default settings and no window open: BarStats uses about **0.6% CPU, 5–6 wake-ups/s and 14 MB**; Stats 3.1.4 uses about **3% CPU, 21–29 wake-ups/s and 37 MB**. Stats turns on more menu bar modules out of the box, so this compares the two as they ship. Details in [docs/desempenho.md](docs/desempenho.md).

### Settings

The full list is in the window (**All Settings…**, ⌘,); the menu itself only keeps the quick choices (what to show in the bar and the style). Everything takes effect right away:

- Show or hide CPU, GPU, pressure and network (at least one always stays on).
- **Show chip temperature** puts `TEMP 45°` in the menu bar (off by default; see below).
- Color the pressure, show labels, style (Text or Gauge), number on the gauge, colored gauge.
- Animate the needle and animate numbers. With **Reduce motion** on (System Settings › Accessibility › Display), values change without animation.
- VoiceOver reads the menu bar item as a sentence ("CPU 22%, GPU 56%, memory pressure 31%…"), including in gauge style, and each history chart with its now and max values.
- Update interval, spacing (normal or compact) and apps per list (5 or 10).
- **Keep History** (on by default): turning it off stops recording and deletes the file. **Clear History…** erases it.

<p align="center"><img src="docs/screenshots/configuracoes.png" width="344" alt="Settings submenu"></p>

### Alerts

In the window, under **Settings › Alerts**, there are four macOS notifications, all off by default:

- **Notify when memory pressure is critical:** notifies when pressure turns critical and repeats at most every 10 minutes while it stays that way; swinging between warning and critical does not cause repeated alerts.
- **High CPU for several minutes:** choose 70%, 80% or 90% for 5 minutes, or 90% for 10 minutes (average over all cores). The count only resets if usage stays below the limit for more than 30 seconds or the Mac sleeps; after notifying, it repeats at most every 30 minutes.
- **Hot chip:** notifies when the hottest chip sensor stays at 85 °C or 90 °C for 3 minutes, or at 95 °C for 1 minute. macOS starts slowing the chip down near 100 °C. It reads the sensors every 10 seconds and repeats at most every 30 minutes.
- **Low free disk space:** notifies when less than 5, 10, 20 or 50 GB is left (Finder's "available"), checked once a minute, and repeats at most every 6 hours.
- **Test notification** checks right away that notifications are allowed.
- There is no "unusual network" alert: it would need to measure every app's traffic all the time, and the app lists only measure with the menu open.

> The screenshots use demo data.

### Temperatures

- The menu shows the chip temperature (average of a sample of the chip's sensors, plus the hottest one), the SSD and the battery. It reads them when the menu opens and, with history on, every 10 seconds.
- They come from the sensor interface of the Apple silicon chip, which Apple does not document. Sensor names change between chips and may change with macOS, so on a Mac where nothing is found the lines simply disappear.
- It is **read-only**: BarStats never controls the fans or writes to the hardware.
- A reading takes about 5 ms (it reads 8 sensors out of the ~47 the Mac exposes, because each one costs 1 to 2 ms). With `TEMP` in the bar, the alert or the history on, it reads every 10 seconds, which is about 0.05% of one core.

### Command line

`BarStats.app/Contents/MacOS/BarStats --json` prints a stable JSON with the version, CPU, cores, GPU, RAM, pressure, network, disk, battery and temperatures. It does not open a window. With `--json --apps` it also includes the top 10 apps for CPU, memory, network, disk and energy. Missing values come out as `null`.

```sh
~/Applications/BarStats.app/Contents/MacOS/BarStats --json | jq .cpu
```

## Privacy

- Everything is read locally, from macOS's own counters. The app does not access the internet or send anything.
- The app list only reads names and usage of your own user's processes, and only with the menu open.
- The history is stored only on your Mac, in `~/Library/Application Support/BarStats/history.json`, and is never sent anywhere. It records the most active app only while the app lists are being measured. To erase it, turn off **Keep History** in Settings (this also deletes the file) or use **Clear History…**.
- No special permission is needed. Notifications are only requested if you turn on one of the alerts.

## Performance

BarStats was measured in every configuration (average CPU, wakeups per second and memory) and optimized in version 1.5.1.
Summary on an Apple silicon Mac:

| Configuration | CPU | Memory |
|---|---|---|
| Text, no animation, 10 s | 0.10% | ~14 MB |
| Text, no animation, 2 s | 0.43% | ~14 MB |
| Gauge, everything animated, 2 s | 2 to 3% (was 10.9% in 1.5.0) | ~14 MB |

- The first time the menu opens, memory rises by about 12 MB and stays there: it is a fixed macOS cost for drawing menus.
- One CPU, GPU, memory and network reading costs about 0.1 ms; a temperature reading, about 5 ms; the app list, 0.75 ms; and the per-app network reading (`nettop`), about 15 ms off the main thread, only with the menu open.
- Animation runs at 12 frames per second, is short, and only happens when the value changes visibly.
- To spend the least: Text style, no animations and a longer interval.

History (v2.0.0), measured on Apple silicon with 7 days of synthetic data:

- Adding a sample costs 0.3 µs; building the 24-hour series for the charts, 0.1 ms.
- Writing the file costs about 16 ms at most, every 5 minutes (about 0.005% of CPU in total).
- About 1.1 MB of extra memory. There is no new timer, and the charts are only drawn when the History submenu opens.

Full tables, method, and what was tested and discarded are in [docs/desempenho.md](docs/desempenho.md) (in Portuguese).

## Installation

<img src="docs/icon.png" width="96" align="right" alt="BarStats icon">

1. Download the `.zip` from the [latest release](https://github.com/mandriaza/BarStats/releases/latest) and unzip it.
2. Drag **BarStats.app** to the Applications folder (or `~/Applications`).
3. The app is for Macs with an **Apple silicon chip** and **macOS 14 or newer**.
4. Because it is not notarized by Apple, macOS blocks the first launch. Try to open it once, then go to
   **System Settings › Privacy & Security** and click **Open Anyway**.
5. On first run BarStats turns on **Open at Login**; untick it in the menu if you do not want that.

To change the position in the menu bar, hold **⌘ (Command)** and drag BarStats.

### Uninstall

In the app's menu, untick **Open at Login** and click **Quit**. Then delete the app, the backup LaunchAgent (if it exists) and the history:

```sh
pkill -x BarStats || true
rm -rf ~/Applications/BarStats.app   # or /Applications/BarStats.app
rm -f ~/Library/LaunchAgents/br.local.barstats.plist
rm -rf "$HOME/Library/Application Support/BarStats"   # history
```

## Build from source

You only need the **Command Line Tools** (`xcode-select --install`), no Xcode.

```sh
./install.sh   # builds, copies to ~/Applications/BarStats.app and opens it
./build.sh     # build only: produces build/app.noindex/BarStats.app (ad-hoc signed)
```

To regenerate the icon and banner, and to measure performance:

```sh
cat Tools/IconArt.swift Tools/make-icon.swift | swift - --preview docs/icon.png   # Resources/AppIcon.icns + preview
cat Tools/IconArt.swift Tools/make-banner.swift | swift -                         # docs/banner.png
Tools/medir.sh                                                                    # CPU and memory per scenario
Tools/test-menu.sh                                                                # menu content, in both languages, without opening any window
```

## Languages

The interface follows the macOS language: English and Brazilian Portuguese so far. Texts live in `Resources/<language>.lproj/Localizable.strings`, and the key is the English text. To add a language, copy `Resources/en.lproj` to a new `<language>.lproj`, translate the values, add the language to `CFBundleLocalizations` in `Resources/Info.plist`, and run `Tools/check-strings.py`, which checks that every text is present and that the placeholders (`%d`, `%@`) match.

## How it works

Plain Swift with AppKit, no dependencies. The menu bar item is an `NSStatusItem` with text and images drawn on the fly; the app runs as an accessory (`LSUIElement`), with no Dock icon.

```
Sources/
├── App.swift           menu bar item, menu, settings, animation and login item
├── AppActions.swift    quit and force quit apps safely
├── Metrics.swift       CPU, GPU, memory, pressure, network, disk and battery readings
├── TopApps.swift       usage per app (processes added to their source .app)
├── Gauge.swift         drawing of the tiny gauge
├── History.swift       samples every 10 s and the 7-day history file
├── HistoryChart.swift  charts of the history
├── Settings.swift      options stored in UserDefaults
├── AlertPolicy.swift   alert rules (pressure, sustained CPU, free space)
├── Notifier.swift      macOS notifications
├── Sensors.swift       chip, SSD and battery temperatures (read-only)
├── Addresses.swift     local IP addresses
├── Bluetooth.swift     Bluetooth batteries
├── CLI.swift           the --json mode
└── Localization.swift  L("...") text lookup
Resources/*.lproj       translated texts
Tools/                  icon and banner generators, measuring script, texts check, menu test
```

Where the numbers come from:

- **CPU**: ticks of all cores (`host_processor_info`) between two readings.
- **GPU**: `Device Utilization %` from the `IOAccelerator` statistics (the highest one, if there is more than one GPU).
- **Memory used**: like Activity Monitor, app memory + wired + compressed (`host_statistics64`).
- **Pressure**: `100 − kern.memorystatus_level`; the color follows `kern.memorystatus_vm_pressure_level`.
- **Battery**: percentage, state and time remaining come from `IOPowerSources`; health (current maximum capacity over the original, the same number as System Settings), cycles and watts come from `AppleSmartBattery`. On a Mac without a battery the lines disappear.
- **Bluetooth**: battery levels that the devices expose to macOS through IOKit; no Bluetooth permission is needed.
- **Energy per app**: `ri_energy_nj` from `proc_pid_rusage` (v6), in nanojoules; the difference between two readings divided by the time gives watts.
- **Disk**: bytes read and written from `IOBlockStorageDriver` (IOKit), summing the disks; per app, `ri_diskio_bytesread` and `ri_diskio_byteswritten` from `proc_pid_rusage`. Free space is `volumeAvailableCapacityForImportantUsage`, the same "available" as Finder.
- **Temperatures**: `Product` and temperature events of the HID sensor services (usage page `0xff00`, usage 5); `tdie` sensors for the chip, `NAND` for the SSD and `gas gauge battery` for the battery. Values outside 0 to 130 °C are discarded.
- **Network**: bytes received and sent on the physical `en*` interfaces, without loopback or VPN, so the same traffic is not counted twice.
- **Login item**: `SMAppService.mainApp` (System Settings › General › Login Items); if registration fails, a LaunchAgent at `~/Library/LaunchAgents/br.local.barstats.plist`.
- **History**: the overall readings, sampled every 10 seconds and saved to `history.json` at most every 5 minutes; older periods are kept as averages in coarser steps.

## Roadmap

- [ ] Animate the needle with Core Animation, so the app does not need to wake up on every frame (experiment started, see [docs/desempenho.md](docs/desempenho.md)).
