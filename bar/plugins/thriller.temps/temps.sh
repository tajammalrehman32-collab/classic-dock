#!/usr/bin/env bash
# Print CPU and GPU temperatures as JSON: {"cpu":<int>,"gpu":<int>}
# -1 means "not available" and the widget leaves that reading out.

cpu=-1
gpu=-1

read_temp() { # <tempN_input file>; prints whole degrees C
  [[ -r $1 ]] || return 1
  local raw
  read -r raw <"$1" || return 1
  [[ $raw =~ ^-?[0-9]+$ ]] || return 1
  printf '%d\n' "$((raw / 1000))"
}

# Preferred path: hwmon, which is cheap and does not wake anything.
for hw in /sys/class/hwmon/hwmon*; do
  [[ -r $hw/name ]] || continue
  read -r name <"$hw/name"

  if ((cpu < 0)); then
    case $name in
    coretemp | k10temp | zenpower | cpu_thermal | soc_thermal)
      # temp1 is the package/Tctl reading on these drivers.
      value=$(read_temp "$hw/temp1_input") && cpu=$value
      ;;
    esac
  fi

  if ((gpu < 0)); then
    case $name in
    amdgpu | radeon | nouveau | nvidia | xe)
      value=$(read_temp "$hw/temp1_input") && gpu=$value
      ;;
    esac
  fi
done

# Fallback for CPU drivers whose hwmon name is not in the list above.
if ((cpu < 0)) && command -v sensors >/dev/null 2>&1 && command -v jq >/dev/null 2>&1; then
  value=$(sensors -j 2>/dev/null | jq -r '
    [to_entries[].value | to_entries[]
     | select(.key | test("package id|tctl|tdie|cpu"; "i"))
     | .value.temp1_input] | first // empty' 2>/dev/null || true)
  if [[ $value =~ ^[0-9]+([.][0-9]+)?$ ]]; then
    cpu=${value%.*}
  fi
fi

# NVIDIA's proprietary driver usually exposes no hwmon node; ask it directly.
# Skip the query while the card is runtime-suspended, so polling every few
# seconds does not keep an idle laptop GPU awake.
gpu_awake=1
for dev in /sys/bus/pci/devices/*; do
  [[ -r $dev/vendor ]] || continue
  read -r vendor <"$dev/vendor"
  [[ $vendor == 0x10de ]] || continue
  if [[ -r $dev/power/runtime_status ]]; then
    read -r status <"$dev/power/runtime_status"
    [[ $status == suspended ]] && gpu_awake=0
  fi
  break
done

if ((gpu < 0 && gpu_awake)); then
  smi=$(command -v nvidia-smi || true)
  if [[ -n $smi ]]; then
    value=$(timeout 2 "$smi" --query-gpu=temperature.gpu --format=csv,noheader,nounits 2>/dev/null |
      head -n 1 | tr -cd '0-9' || true)
    [[ -n $value ]] && gpu=$value
  fi
fi

printf '{"cpu":%d,"gpu":%d}\n' "$cpu" "$gpu"
