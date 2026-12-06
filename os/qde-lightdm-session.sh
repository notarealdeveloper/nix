#!/usr/bin/env bash
set -eu

if [ -z "${XDG_RUNTIME_DIR:-}" ]; then
    runtime_dir="/run/user/$(id -u)"
    if [ -d "$runtime_dir" ] && [ -O "$runtime_dir" ]; then
        export XDG_RUNTIME_DIR="$runtime_dir"
    fi
fi

if [ -z "${XDG_RUNTIME_DIR:-}" ] || [ ! -d "$XDG_RUNTIME_DIR" ] || [ ! -O "$XDG_RUNTIME_DIR" ]; then
    printf '%s\n' 'QDE: the login session has no usable XDG_RUNTIME_DIR.' >&2
    exit 1
fi

# KWin, the QDE bridge, and their applications share the login's D-Bus session.
if [ -z "${DBUS_SESSION_BUS_ADDRESS:-}" ]; then
    if [ ! -S "$XDG_RUNTIME_DIR/bus" ]; then
        printf '%s\n' 'QDE: the login session has no user D-Bus socket.' >&2
        exit 1
    fi
    export DBUS_SESSION_BUS_ADDRESS="unix:path=$XDG_RUNTIME_DIR/bus"
fi

printf 'QDE: starting %s on VT %s (logind session %s)\n' \
    "${DESKTOP_SESSION:-qde}" "${XDG_VTNR:-unknown}" "${XDG_SESSION_ID:-unknown}" >&2
exec "$(dirname -- "$0")/start" "$@"
