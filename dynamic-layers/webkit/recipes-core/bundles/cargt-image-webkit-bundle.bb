SUMMARY = "RAUC update bundle with cargt-image-webkit as the rootfs"

# The machine's own bundle, with the WebKit image in place of cargt-image-dev.
include recipes-core/bundles/update-st-bundle-${MACHINE}.bb

COMPATIBLE_MACHINE = "^(stm32mp25-cargt-00395-01-00365|stm32mp25-cargt-00395-02-00365)$"

RAUC_SLOT_rootfs = "cargt-image-webkit"
RAUC_SLOT_rootfs[file] = "cargt-image-webkit-${DISTRO}-${MACHINE}.rootfs.ext4"

# The included recipe's keys are next to it, not here
RAUC_KEY_FILE = "${@bb.utils.which(d.getVar('BBPATH'), 'recipes-core/bundles/files/development-1.key.pem')}"
RAUC_CERT_FILE = "${@bb.utils.which(d.getVar('BBPATH'), 'recipes-core/bundles/files/development-1.cert.pem')}"
