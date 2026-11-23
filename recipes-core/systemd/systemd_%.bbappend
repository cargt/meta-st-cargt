# The machine-specific half (CAN .network files, the networkd preset, the
# wait-online condition, NetworkManager's matching config). systemd itself
# stays identical for every board sharing the cortexa35 feed. On systemd 255
# networkd is part of the main package and only presets enable it, so
# cargt-network-config's 00- preset alone decides whether it runs.
RRECOMMENDS:${PN}:append:class-target = " cargt-network-config"
