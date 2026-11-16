#!/bin/sh
# Keep per-device state on userfs (/usr/local) so it survives RAUC slot
# updates: NetworkManager connection keyfiles and SSH host keys. Runs once
# per boot before NetworkManager and sshd. Never prints keyfile contents.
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

# SSH host keys: sshd_config.d lists these first, so the device keeps one
# identity across slots. Seed from this slot's keys, or generate.
S=$P/ssh
install -d -m 0755 $S
if ! ls $S/ssh_host_*_key >/dev/null 2>&1; then
    if ls /etc/ssh/ssh_host_*_key >/dev/null 2>&1; then
        for k in /etc/ssh/ssh_host_*_key; do
            cp -p "$k" "$S/"; [ -f "$k.pub" ] && cp -p "$k.pub" "$S/"
        done
    else
        ssh-keygen -q -t ecdsa -N '' -f $S/ssh_host_ecdsa_key
        ssh-keygen -q -t ed25519 -N '' -f $S/ssh_host_ed25519_key
    fi
    chmod 0600 $S/ssh_host_*_key
fi
exit 0
