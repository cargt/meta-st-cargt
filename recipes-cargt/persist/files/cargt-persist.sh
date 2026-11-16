#!/bin/sh
# Keep per-device state on userfs (/usr/local) so it survives RAUC slot
# updates: NetworkManager connection keyfiles. Runs once
# per boot before NetworkManager. Never prints keyfile contents.
set -u
P=/usr/local/etc

# NetworkManager: NetworkManager.conf.d points keyfile path here.
NM=$P/NetworkManager/system-connections
install -d -m 0755 $P $P/NetworkManager
install -d -m 0700 $NM
# One-time migration of profiles created in this slot's /etc before the
# keyfile path moved (shipped profiles live in /usr/lib and are skipped).
if [ -d /etc/NetworkManager/system-connections ]; then
    for f in /etc/NetworkManager/system-connections/*; do
        [ -f "$f" ] && [ ! -L "$f" ] || continue
        [ -e "$NM/${f##*/}" ] || cp -p "$f" "$NM/"
    done
fi

exit 0
