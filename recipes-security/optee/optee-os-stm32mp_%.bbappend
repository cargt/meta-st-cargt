FILESEXTRAPATHS:prepend := "${THISDIR}/${PN}:"

# 0002-0004 (PMIC switch-off on system off, STGEN suspend ordering) were
# dropped on OP-TEE 4.8.0: stpmic2_pm() now switches the PMIC off itself when
# the PMIC node has "system-power-controller" (set in our OP-TEE DTs), and
# stm32_stgen_pm_suspend() no longer stops the counter before reading the RTC.
SRC_URI += "file://0005-stm32-rtc-align-shadow-register-timeout-with-other-.patch \
            file://0006-stm32-rtc-return-error-instead-of-panic-on-shadow-t.patch \
            file://0007-stm32-stgen-dont-panic-on-suspend-time-rtc-read-fai.patch \
            file://0008-stm32-stgen-dont-panic-on-resume-time-rtc-read-fail.patch \
            "

