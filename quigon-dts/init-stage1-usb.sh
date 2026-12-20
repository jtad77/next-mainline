#!/bin/sh
# USB-safe Quigon stage-1 initramfs.
# Deliberately does not mount, read, or write any block device.
# Logs with the QM: prefix go to the kernel log and should be retained by pstore/ramoops.

export PATH=/sbin:/bin:/usr/sbin:/usr/bin

mount -t proc proc /proc 2>/dev/null || true
mount -t sysfs sysfs /sys 2>/dev/null || true
mount -t devtmpfs devtmpfs /dev 2>/dev/null || true

mkdir -p /dev/pts /run /tmp /sys/kernel/debug /sys/fs/pstore
mount -t devpts devpts /dev/pts 2>/dev/null || true
mount -t debugfs debugfs /sys/kernel/debug 2>/dev/null || true
mount -t pstore pstore /sys/fs/pstore 2>/dev/null || true

k() {
    printf 'QM: %s\n' "$*" > /dev/kmsg 2>/dev/null || true
}

k "USB stage1 init reached: $(uname -r)"
k "cmdline: $(cat /proc/cmdline 2>/dev/null)"
k "model: $(tr -d '\000' < /proc/device-tree/model 2>/dev/null)"
k "cpus: online=$(cat /sys/devices/system/cpu/online 2>/dev/null) possible=$(cat /sys/devices/system/cpu/possible 2>/dev/null)"
k "memory: $(grep -E 'MemTotal|MemAvailable' /proc/meminfo 2>/dev/null | tr '\n' ';')"
k "deferred: $(tr '\n' ';' < /sys/kernel/debug/devices_deferred 2>/dev/null | cut -c1-900)"
k "regulators: $(cat /sys/class/regulator/regulator*/name 2>/dev/null | tr '\n' ' ' | cut -c1-700)"
k "gpu dmesg: $(dmesg 2>/dev/null | grep -i -E 'panfrost|mali|13000000.gpu|mfgcfg|devfreq' | tail -12 | tr '\n' ';' | cut -c1-1200)"
k "gpu nodes: $(ls -l /dev/dri 2>&1 | tr '\n' ';' | cut -c1-500)"
k "gpu devfreq: $(for d in /sys/class/devfreq/*gpu*; do [ -d "$d" ] || continue; printf '%s cur=%s available=%s; ' "${d##*/}" "$(cat "$d/cur_freq" 2>/dev/null)" "$(cat "$d/available_frequencies" 2>/dev/null)"; done)"
k "display dmesg: $(dmesg 2>/dev/null | grep -i -E 'mediatek-drm|mtk-dp|mtk_dp|edp|dvo|mmsys|disp|panel|backlight|fbcon|drm' | grep -v -i panfrost | tail -14 | tr '\n' ';' | cut -c1-1200)"
k "display connectors: $(for c in /sys/class/drm/card*-*; do [ -r "$c/status" ] || continue; printf '%s=%s enabled=%s modes=[%s]; ' "${c##*/}" "$(cat "$c/status" 2>/dev/null)" "$(cat "$c/enabled" 2>/dev/null)" "$(tr '\n' ' ' < "$c/modes" 2>/dev/null)"; done)"
k "clock summary: $(grep -E ' mfg_bg3d | mfg_sel_mfgpll | mm_disp_ovl0_4l | mm_disp_rdma0 | edp_sel ' /sys/kernel/debug/clk/clk_summary 2>/dev/null | tr -s ' ' | tr '\n' ';' | cut -c1-1000)"
k "power domains: $(grep -E 'mfg|disp|mm-infra|edp' /sys/kernel/debug/pm_genpd/pm_genpd_summary 2>/dev/null | tr -s ' ' | tr '\n' ';' | cut -c1-1000)"
k "watchdog: $(dmesg 2>/dev/null | grep -i -E 'mtk-wdt|watchdog' | tail -8 | tr '\n' ';' | cut -c1-900)"
k "PCI devices visible (no module is loaded by this init): $(ls /sys/bus/pci/devices 2>/dev/null | tr '\n' ' ')"
k "stage1 complete; no block devices mounted; rebooting in 10 seconds"
sleep 10
sync
reboot -f
sleep 3
echo b > /proc/sysrq-trigger 2>/dev/null || true
sleep 30
