# WiFi Watch

An ultra-light Linux background watcher that alerts you the instant your WiFi or internet drops — instead of manually running `ping 8.8.8.8`.

## Features

* **Instant WiFi drop detection (`<0.1s`):** Uses the kernel netlink listener `ip monitor link` (~2.8 MB RAM instead of ~15 MB for `nmcli monitor`).
* **Silent outage detection (~2s):** Sends one lightweight ping to `8.8.8.8` every `2` seconds (only tries `1.1.1.1` if the first fails).
* **Smart root-cause diagnosis:** Tells you *where* the drop happened:
  * `WiFi disconnected (no network)`
  * `Router unreachable (<gateway>)`
  * `Internet down (router <gateway> OK)`
* **Clear alerts:** Desktop popup (`notify-send`), sound (`paplay`), and optional voice alert (`spd-say`).
* **Reconnect alert with downtime duration:** e.g. `Back online (down ~10s).`
* **Single-instance lock (`flock`):** Prevents duplicate watchers from running at the same time.
* **Lightweight & battery-friendly:** Measured at `0.0%` CPU and `~8.3 MB` total RAM (`bash` + `ip monitor link`).

## Requirements

* Linux with `ip` (`iproute2`), `ping`, `flock`
* Optional (for alerts): `notify-send` (`libnotify`), `paplay` (`pulseaudio-utils` / PipeWire), `spd-say` (`speech-dispatcher`)

## Quick Start

```bash
chmod +x wifi_watch.sh

# Test popup, sound, and voice alerts
./wifi_watch.sh --test

# Start in the background
setsid -f ./wifi_watch.sh </dev/null >/dev/null 2>&1
```

## Auto-Start on Login

Copy the desktop entry and replace `/path/to/wifi_watch.sh` with the full path to your copy:

```bash
mkdir -p ~/.config/autostart
cp wifi-watch.desktop ~/.config/autostart/wifi-watch.desktop
sed -i "s|/path/to/wifi_watch.sh|$PWD/wifi_watch.sh|" ~/.config/autostart/wifi-watch.desktop
```

## Configuration

Override defaults with environment variables (or edit the top of `wifi_watch.sh`):

| Variable | Default | Description |
|---|---|---|
| `WIFI_WATCH_INTERVAL` | `2` | Seconds between ping checks |
| `WIFI_WATCH_VOICE` | `true` | Enable/disable `spd-say` voice alert |
| `WIFI_WATCH_LOG` | `~/.local/state/wifi_watch.log` | Timestamped outage log file |

## Useful Commands

```bash
# View disconnect/reconnect log
tail -f ~/.local/state/wifi_watch.log

# Check if running
pgrep -af wifi_watch.sh

# Stop the watcher
pkill -fx "bash .*/wifi_watch.sh"

# Disable auto-start
rm ~/.config/autostart/wifi-watch.desktop
```
