FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

# 0005 (STM32MP255 cases in get_eth_nb()) dropped on v2026.04, which has them.

SRC_URI += "file://0002-Autosave-env-when-defaults-are-set.patch \
            file://0003-Add-MMC-boot-configuration-commands-in-fb_mmc_boot_ops.patch \
            file://0004-Read-OTP-MAC-addresses-independently-so-partial-pro.patch \
            file://0006-stm32mpu-update-env-to-support-boot-A-B.patch \
            file://0007-enable-bootcount-env-for-ab-rollback-safety.patch \
            file://0008-reset-distro_bootpart-around-scan_dev_for_boot_part.patch \
            file://0009-stm32mp2-derive-fdtfile-from-a-cargt-per-panel-compatible.patch \
            file://0010-stm32mp25-default-env-boots-the-bank-TF-A-booted.patch \
            "

# Per-machine fdtfile default: MACHINE-keyed (not MACHINE_FEATURES-keyed, which
# can't tell 00395-01-00365 and 00395-02-00365 apart since they share the same
# "00395 00365" features) so each board gets its own correctly-named
# devicetree instead of fdtfile being left unset.
SRC_URI:append:stm32mp25-cargt-00395-01-00365 = " file://stm32mp25-cargt-00395-01-00365/0001-Add-fdtfile-definition-for-cargt-00395-01-00365.patch"
SRC_URI:append:stm32mp25-cargt-00395-02-00365 = " file://stm32mp25-cargt-00395-02-00365/0001-Add-fdtfile-definition-for-cargt-00395-02-00365.patch"

# Keyed autoboot: type "stop" within the boot delay to stop at the U-Boot
# prompt, so console noise can't stop the boot. The 00393 carrier boards carry
# their own stop string in their layer, so this one stays off them.
SRC_URI += "file://fragment-cargt-autoboot.cfg"
SRC_URI:remove:stm32mp25-cargt-00395-00393 = "file://fragment-cargt-autoboot.cfg"
SRC_URI:remove:stm32mp25-cargt-00395-01-00393 = "file://fragment-cargt-autoboot.cfg"
SRC_URI:remove:stm32mp25-cargt-00395-02-00393 = "file://fragment-cargt-autoboot.cfg"
