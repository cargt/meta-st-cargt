# Weston's VNC backend needs authentication from Neat VNC: without TLS or
# nettle, nvnc_enable_auth() fails and Weston won't start the backend.
# - tls (gnutls): VeNCrypt X509Plain, Weston's default (--vnc-tls-cert/key).
# - nettle: RSA-AES and Apple Diffie-Hellman, for viewers without VeNCrypt.
#   The meson option is "auto" with no PACKAGECONFIG, so turn it on here
#   rather than depending on what happens to be in the sysroot.
# - jpeg (libjpeg-turbo): Tight/JPEG encoding, much cheaper than ZRLE on
#   photos and video.
PACKAGECONFIG:append = " tls jpeg"
DEPENDS += "nettle gmp"
EXTRA_OEMESON += "-Dnettle=enabled"
