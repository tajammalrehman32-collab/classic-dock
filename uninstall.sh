#!/usr/bin/env bash
# Remove the setup and restore the files it replaced.
exec "$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)/setup/uninstall.sh" "$@"
