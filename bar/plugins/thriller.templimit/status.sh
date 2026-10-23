#!/usr/bin/env bash
# Print the current CPU temperature limit state as JSON.
# The root helper publishes /run/cpu-temp-limit/state, so this read needs
# no privileges.
state=/run/cpu-temp-limit/state

if [[ -r $state ]]; then
  out=$(jq -c . "$state" 2>/dev/null || true)
  if [[ -n $out ]]; then
    printf '%s\n' "$out"
    exit 0
  fi
fi

printf '{"target":75,"applied":false,"tjmax":100,"offset":0}\n'
