#!/usr/bin/env bash
# wifi_watch.sh - Ultra-light WiFi & internet watcher for Linux.
# - Instant (<0.1s) WiFi disconnect detection via kernel `ip monitor link` (~2.8 MB RAM).
# - Single lightweight ping every 2s (only falls back to 1.1.1.1 if 8.8.8.8 fails).
# - Alerts via desktop popup (notify-send), sound (paplay), and optional voice (spd-say).

set -u

INTERVAL="${WIFI_WATCH_INTERVAL:-2}"
LOG="${WIFI_WATCH_LOG:-${XDG_STATE_HOME:-$HOME/.local/state}/wifi_watch.log}"
SOUND_DOWN="/usr/share/sounds/freedesktop/stereo/dialog-error.oga"
SOUND_UP="/usr/share/sounds/freedesktop/stereo/complete.oga"
ENABLE_VOICE="${WIFI_WATCH_VOICE:-true}"

export DISPLAY="${DISPLAY:-:0.0}"
export XDG_RUNTIME_DIR="${XDG_RUNTIME_DIR:-/run/user/$(id -u)}"
export DBUS_SESSION_BUS_ADDRESS="${DBUS_SESSION_BUS_ADDRESS:-unix:path=${XDG_RUNTIME_DIR}/bus}"

mkdir -p "$(dirname "$LOG")"

alert() {
  local urgency="$1" icon="$2" title="$3" body="$4" sound="$5" speech="$6"
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] $title - $body" >> "$LOG"
  if command -v notify-send >/dev/null 2>&1; then
    notify-send -a "WiFi Watch" -u "$urgency" -i "$icon" "$title" "$body" >/dev/null 2>&1 || true
  fi
  if command -v paplay >/dev/null 2>&1 && [ -f "$sound" ]; then
    paplay "$sound" >/dev/null 2>&1 &
  fi
  if [ "$ENABLE_VOICE" = true ] && command -v spd-say >/dev/null 2>&1; then
    spd-say "$speech" >/dev/null 2>&1 &
  fi
}

if [ "${1:-}" = "--test" ]; then
  alert normal network-wireless "WiFi Watch Test" "Lighter watcher is working." "$SOUND_UP" "WiFi watch test"
  sleep 1
  exit 0
fi

# Single-instance lock
exec 9>"${XDG_RUNTIME_DIR}/wifi_watch.lock"
flock -n 9 || exit 0

# Instant kernel netlink listener (~2.8 MB RAM vs ~15 MB for nmcli monitor)
exec 3< <(exec ip monitor link 2>/dev/null)
MON_PID=$!

cleanup() {
  kill "$MON_PID" 2>/dev/null || true
  echo "[$(date '+%Y-%m-%d %H:%M:%S')] WiFi watcher stopped." >> "$LOG"
  exit 0
}
trap cleanup SIGINT SIGTERM

diagnose() {
  local gw
  gw="$(ip route show default 2>/dev/null | awk '{print $3; exit}')"
  [ -z "$gw" ] && { echo "WiFi disconnected (no network)"; return; }
  ping -c 1 -W 1 "$gw" >/dev/null 2>&1 || { echo "Router unreachable ($gw)"; return; }
  echo "Internet down (router $gw OK)"
}

echo "[$(date '+%Y-%m-%d %H:%M:%S')] WiFi watcher started (light mode: ip monitor + ${INTERVAL}s single ping)." >> "$LOG"

state="up"
down_at=0

while true; do
  if ping -c 1 -W 1 8.8.8.8 >/dev/null 2>&1 || ping -c 1 -W 1 1.1.1.1 >/dev/null 2>&1; then
    if [ "$state" = "down" ]; then
      alert normal network-wireless "Internet Restored" "Back online (down ~$(( $(date +%s) - down_at ))s)." "$SOUND_UP" "Internet restored"
      state="up"
    fi
  elif [ "$state" = "up" ]; then
    state="down"
    down_at="$(date +%s)"
    alert critical network-offline "Internet Disconnected!" "$(diagnose)" "$SOUND_DOWN" "Internet disconnected"
  fi

  # Sleep up to INTERVAL seconds, or wake instantly on link state change
  read -t "$INTERVAL" -r ev <&3
  rc=$?
  if [ "$rc" -eq 0 ]; then
    case "$ev" in
      *NO-CARRIER*|*"state DOWN"*|*"state UP"*) continue ;;
      *) sleep 0.2 ;;
    esac
  elif [ "$rc" -le 128 ]; then
    sleep "$INTERVAL"
  fi
done
