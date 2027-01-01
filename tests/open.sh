#!/bin/bash
# open.sh ARGUMENT...: starts VLC on a Mac the way the Finder does, and waits for it. That way
# it gets its settings from macOS and not from this terminal. For VLC_COMMAND, see run.sh.
log=$(mktemp); open -n -W --stderr "$log" -a "${VLC_APP:-/Applications/VLC.app}" --args "$@"; cat "$log" >&2; rm "$log"
