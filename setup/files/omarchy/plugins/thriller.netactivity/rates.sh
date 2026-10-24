#!/usr/bin/env bash
# Emit cumulative rx/tx byte counters for the default-route interface.
iface=$(awk '$2 == "00000000" { print $1; exit }' /proc/net/route)
if [[ -n $iface && -r /sys/class/net/$iface/statistics/rx_bytes && -r /sys/class/net/$iface/statistics/tx_bytes ]]; then
  read -r rx <"/sys/class/net/$iface/statistics/rx_bytes"
  read -r tx <"/sys/class/net/$iface/statistics/tx_bytes"
  printf '{"rx":%s,"tx":%s,"interface":"%s"}\n' "$rx" "$tx" "$iface"
else
  printf '{"rx":-1,"tx":-1,"interface":""}\n'
fi
