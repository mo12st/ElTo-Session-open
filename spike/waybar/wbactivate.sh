#!/bin/sh
# SPIKE - focus one window through the KDE window management protocol.
printf 'activate %s\n' "$1" | timeout 2 elto-windowlist >/dev/null 2>&1
