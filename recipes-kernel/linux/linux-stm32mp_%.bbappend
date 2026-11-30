# Needed to tell Yocto to search inside this path
FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

KERNEL_CONFIG_FRAGMENTS:append:stm32mp2common = " ${@bb.utils.contains('MACHINE_FEATURES', '00395', '${UNPACKDIR}/fragments/features/${LINUX_VERSION}/cargt_00395_kernel_config_mods.config', '', d)} "
KERNEL_CONFIG_FRAGMENTS:append:stm32mp2common = " ${@bb.utils.contains('MACHINE_FEATURES', '00365', '${UNPACKDIR}/fragments/features/${LINUX_VERSION}/cargt_00365_kernel_config_mods.config', '', d)} "
KERNEL_CONFIG_FRAGMENTS:append:stm32mp2common = " ${@bb.utils.contains('MACHINE_FEATURES', '00393', '${UNPACKDIR}/fragments/features/${LINUX_VERSION}/cargt_00393_kernel_config_mods.config', '', d)} "

# RAUC A/B OTA updates: dm-verity bundle verification + loop/dm/squashfs
# support RAUC itself needs, plus the early-boot watchdog behavior change
# rollback safety relies on. Gated on COMBINED_FEATURES "rauc" (distro
# feature AND the A/B machines' MACHINE_FEATURES), so single-bank boards
# built with the same distro are unaffected.
KERNEL_CONFIG_FRAGMENTS:append = " ${@bb.utils.contains('COMBINED_FEATURES', 'rauc', '${UNPACKDIR}/fragments/features/${LINUX_VERSION}/cargt_rauc_kernel_config_mods.config', '', d)} "

# Hung-task/workqueue-stall detection: not tied to any one board's
# MACHINE_FEATURES or to RAUC - any board with a hardware watchdog armed
# benefits equally, since this closes a real gap where a localized
# in-kernel deadlock (one lock held forever, everything downstream of it
# wedged) is invisible to a watchdog that's still being fed by an
# unaffected systemd main loop. Apply unconditionally.
KERNEL_CONFIG_FRAGMENTS:append = " ${UNPACKDIR}/fragments/features/${LINUX_VERSION}/cargt_watchdog_hardening_kernel_config_mods.config "

# Generic USB Display (GUD) driver, as a module on every machine; only
# cargt-image-dev installs it (kernel-module-gud).
KERNEL_CONFIG_FRAGMENTS:append = " ${UNPACKDIR}/fragments/features/${LINUX_VERSION}/cargt_usb_display_kernel_config_mods.config "

SRC_URI += "file://${LINUX_VERSION}/cargt_00365_kernel_config_mods.config;subdir=fragments/features \
            file://${LINUX_VERSION}/cargt_00395_kernel_config_mods.config;subdir=fragments/features \
            file://${LINUX_VERSION}/cargt_00393_kernel_config_mods.config;subdir=fragments/features \
            file://${LINUX_VERSION}/cargt_rauc_kernel_config_mods.config;subdir=fragments/features \
            file://${LINUX_VERSION}/cargt_watchdog_hardening_kernel_config_mods.config;subdir=fragments/features \
            file://${LINUX_VERSION}/cargt_usb_display_kernel_config_mods.config;subdir=fragments/features \
            "

# 00365 carrier board: display support
SRC_URI += "${@bb.utils.contains('MACHINE_FEATURES', '00365', 'file://${LINUX_VERSION}/0005-Add-support-for-Globaltech-GTG-Panels.patch', '', d)} \
            ${@bb.utils.contains('MACHINE_FEATURES', '00365', 'file://${LINUX_VERSION}/0006-Add-support-for-max25221-for-10in-LVDS-display.patch', '', d)} \
            ${@bb.utils.contains('MACHINE_FEATURES', '00365', 'file://${LINUX_VERSION}/0008-Add-support-for-GLT028240320IS1-display-on-STM32MP2.patch', '', d)} \
            "

# 00365 carrier board: PCIe reset GPIO fix
SRC_URI += "${@bb.utils.contains('MACHINE_FEATURES', '00365', 'file://${LINUX_VERSION}/0009-pcie-stm32-use-cansleep-gpio-api-for-reset.patch', '', d)} \
            "

# RX8111 RTC: 0007 dropped on 6.18, which has the same driver upstream
# (rtc-rx8111.c, compatible "epson,rx8111", CONFIG_RTC_DRV_RX8111).

# stm32-usart break_ctl pm_runtime race fix: not tied to any one board's
# MACHINE_FEATURES - it's a generic driver correctness fix (async
# pm_runtime_get() racing an immediate register write) that can affect any
# STM32MP2 board with a UART-attached device that issues an out-of-band
# break control (observed via btnxpuart's power-save workqueue on 00395),
# so apply it unconditionally rather than gating it.
#
# On its own this does NOT prevent the external abort it was written
# against - this port's pm_runtime callbacks never touch the actual
# peripheral clock (a separate .pm/uart_close() path does that), so
# pm_runtime_resume_and_get() here can succeed while the clock is still
# off. See 0012 for the real fix (in btnxpuart itself), found after the
# abort recurred - twice, on two different boards - with this patch
# already applied. Kept anyway: it's a real, harmless correctness
# improvement for a related (if largely dormant) async-resume-vs-
# system-suspend edge case.
SRC_URI += "file://${LINUX_VERSION}/0010-serial-stm32-fix-break_ctl-pm_runtime-race.patch"

# tcpci_irq() reported IRQ_NONE for alerts it had cleared but that weren't
# in alert_mask, so a PD host could get the TCPC line disabled ("irq N:
# nobody cared"). Count every cleared alert as handled, and bound the 6.18
# ALERT re-read loop. Replaces the scarthgap fix (widening alert_mask),
# which on 6.18 left the handler looping on a latched FAULT/V_ALARM and
# starved I2C0 - see the patch.
SRC_URI += "file://${LINUX_VERSION}/0011-usb-typec-tcpci-count-cleared-alerts-as-handled.patch"

# btnxpuart_close() doesn't stop its own power-save timer/workqueue
# before tearing down the serdev port, letting a concurrent
# ps_work_func() call serdev_device_break_ctl() on a port that's
# already had its UART clock gated by close - the actual root cause of
# the stm32-usart external abort 0010 (above) was written against but
# doesn't prevent. Generic driver bug (mainline has the same gap as of
# this writing), not tied to any one board - see the patch for the full
# race and why it wedges the whole system, not just Bluetooth.
SRC_URI += "file://${LINUX_VERSION}/0012-bluetooth-btnxpuart-stop-ps-timer-work-before-close.patch"

# 0013 (stm32_usart_shutdown() pm_runtime race) dropped on 6.18: ST's driver
# already calls the blocking pm_runtime_get_sync() there.

# The 5.5" GLT0557201280IS1 panel (added by 0005) ran at 43.8 Hz from a
# 50 MHz pixel clock; this raises it to 60 Hz on the same timing. Applies
# on top of 0005, so it goes with the 00365 carrier like 0005 does.
SRC_URI += "${@bb.utils.contains('MACHINE_FEATURES', '00365', 'file://${LINUX_VERSION}/0014-drm-panel-ili9881c-run-GLT0557201280IS1-at-60-Hz.patch', '', d)}"

# stm32-csi had no monochrome media bus codes, so a mono sensor (VD56G3)
# got the default format, the receiver filtered the wrong CSI-2 data type
# and no frames reached the DCMIPP. Generic driver gap, not tied to one
# board: apply unconditionally.
SRC_URI += "file://${LINUX_VERSION}/0015-media-stm32-csi-accept-monochrome-media-bus-codes.patch"

# An LPUART has no receiver timeout, so with RX DMA stm32-usart hands
# partly filled buffers to the tty only from rx_dma_timer, which ST set
# to 1000 ms (still so in v6.18-stm32mp-r1). On 00395 the IW61x Bluetooth
# UART is LPUART1 with RX DMA, so every HCI event arrived up to 1 s late
# and bringing the adapter up took ~25 s. Poll every 10 ms instead.
# Generic driver fix for any LPUART with RX DMA, so apply it
# unconditionally - see the patch. Numbered 0016 to match scarthgap.
SRC_URI += "file://${LINUX_VERSION}/0016-serial-stm32-flush-LPUART-RX-DMA-every-10-ms.patch"

SRC_URI:class-devupstream += " file://${LINUX_VERSION}/cargt_00395_kernel_config_mods.config;subdir=fragments/features \
                               file://${LINUX_VERSION}/cargt_00365_kernel_config_mods.config;subdir=fragments/features \
                               file://${LINUX_VERSION}/cargt_00393_kernel_config_mods.config;subdir=fragments/features \
                               file://${LINUX_VERSION}/cargt_rauc_kernel_config_mods.config;subdir=fragments/features \
                               file://${LINUX_VERSION}/cargt_usb_display_kernel_config_mods.config;subdir=fragments/features \
                               "
