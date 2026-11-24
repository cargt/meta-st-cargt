# Weston's VNC backend needs authentication from Neat VNC: without TLS or
# nettle, nvnc_enable_auth() fails and Weston won't start the backend.
# - tls (gnutls): VeNCrypt X509Plain, Weston's default (--vnc-tls-cert/key).
#   It is the only security type offered.
# - nettle off: it would add RSA-AES with a fresh, unauthenticated server
#   key on every connection, and Apple Diffie-Hellman, which noVNC only does
#   over HTTPS anyway. The meson option is "auto" with no PACKAGECONFIG, so
#   turn it off here rather than depend on what is in the sysroot.
# - jpeg (libjpeg-turbo): Tight/JPEG encoding, much cheaper than ZRLE on
#   photos and video.
PACKAGECONFIG:append = " tls jpeg"
EXTRA_OEMESON += "-Dnettle=disabled"
