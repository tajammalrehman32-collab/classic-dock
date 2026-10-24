#!/usr/bin/env bash
# Install the full macOS-style Omarchy setup (dock, bar, widgets, wiring).
exec "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/setup/install.sh" "$@"
