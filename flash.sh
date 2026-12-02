#!/usr/bin/env bash
# Build and flash a board, over USB or Wi-Fi (OTA).
#
#   ./flash.sh s3                         # first free USB port
#   ./flash.sh s3 10.0.1.50               # OTA to an IP
#   ./flash.sh s3 toshiba-air-conditioner-bdc3a4.local
#   ./flash.sh s3 /dev/cu.usbmodem1101    # a specific USB port
#   ./flash.sh nodemcu 10.0.1.51 -s friendly_name "Bedroom AC"   # extra args go to esphome
#   ./flash.sh s3 --logs                  # flash, then follow the logs
#
# Boards: s3 | nodemcu
set -euo pipefail

cd "$(dirname "$0")"

usage() {
  sed -n '2,12p' "$0" | sed 's/^# \{0,1\}//'
  exit "${1:-1}"
}

[ $# -ge 1 ] || usage
case "$1" in -h|--help) usage 0 ;; esac

board="$1"; shift
case "$board" in
  s3|nodemcu) ;;
  *) echo "Unknown board '$board' (use s3 or nodemcu)"; exit 1 ;;
esac

config="toshiba-ac-${board}.yaml"
[ -f "$config" ] || { echo "Missing $config"; exit 1; }
[ -f secrets.yaml ] || { echo "Missing secrets.yaml (see README)"; exit 1; }

esphome=".venv/bin/esphome"
if [ ! -x "$esphome" ]; then
  echo "Creating .venv and installing ESPHome..."
  python3 -m venv .venv
  .venv/bin/pip install -q esphome
fi

device=""
if [ $# -ge 1 ] && [[ "$1" != -* ]]; then
  device="$1"; shift
fi

args=(run "$config")
if [ -n "$device" ]; then
  args+=(--device "$device")
else
  shopt -s nullglob
  ports=(/dev/cu.usbmodem* /dev/cu.usbserial* /dev/cu.wchusbserial* /dev/ttyACM* /dev/ttyUSB*)
  shopt -u nullglob
  if [ ${#ports[@]} -eq 0 ]; then
    echo "No USB serial port found. Plug the board in, or pass an IP: ./flash.sh $board 10.0.1.50"
    echo "If it still does not show up: hold BOOT, plug in, release BOOT."
    exit 1
  fi
  echo "Using ${ports[0]}"
  args+=(--device "${ports[0]}")
fi

globals=()
rest=()
while [ $# -gt 0 ]; do
  case "$1" in
    -s|--substitution)
      [ $# -ge 3 ] || { echo "$1 needs a key and a value"; exit 1; }
      globals+=("$1" "$2" "$3"); shift 3 ;;
    *) rest+=("$1"); shift ;;
  esac
done

case " ${rest[*]-} " in
  *" --logs "*) ;;
  *) args+=(--no-logs) ;;
esac
[ ${#rest[@]} -eq 0 ] || args+=("${rest[@]}")

echo "+ $esphome ${globals[*]-} ${args[*]}"
exec "$esphome" ${globals[@]+"${globals[@]}"} "${args[@]}"
