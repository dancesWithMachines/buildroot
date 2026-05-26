#
# SPDX-License-Identifier: GPL-2.0
#
# mdboot: build an Armbian image whose root lives on a Linux software-RAID (md)
# array, ready to be kexec'd into from the mdboot SPI-flash bootstrapper.
#
# Enable with: ENABLE_EXTENSIONS="mdboot"
#
# Pieces:
#   1. Kernel MD/RAID support. The stock sun50iw9 (Allwinner H6/H616/H618)
#      kernel ships only CONFIG_MD=y -- just the RAID-and-LVM *menu* toggle.
#      CONFIG_BLK_DEV_MD and the RAID personalities are OFF, so the kernel
#      cannot create /dev/md* at all. Without this nothing can assemble the array.
#   2. mdadm + busybox in the rootfs. mdadm ships /sbin/mdadm, the initramfs
#      hook, and the 63-/64-md-raid-*.rules udev rules that do config-less
#      incremental assembly. busybox gives the initramfs a complete userland;
#      the stock minimal build omits it and the mdadm boot scripts die on `rm`.
#   3. A clean, config-less mdadm.conf so assembly is driven purely by the md
#      metadata on the drives, not by a pinned ARRAY entry.
#   4. fastfetch, because why not.
#
# NOTE on kexec: this image is kexec'd into via the non-legacy kexec_file_load
# path (Image format). That path ignores `--dtb=` and reuses the *running*
# (mdboot) kernel's FDT, so the SDIO/WiFi-enabling DT nodes must live in
# mdboot's own DTB, not be passed here.

# --- 1. rootfs packages -------------------------------------------------------
# extension_prepare_config runs during the config phase, before package
# aggregation, so these land in the (cached) rootfs package list.
function extension_prepare_config__mdboot_rootfs_packages() {
	display_alert "Extension: ${EXTENSION}: adding rootfs packages" "mdadm busybox fastfetch" "info"
	add_packages_to_rootfs mdadm busybox fastfetch
}

# --- 2. kernel MD/RAID support ------------------------------------------------
# custom_kernel_config feeds the opts_* arrays; the build applies them to
# .config (via scripts/config) and folds them into the kernel cache hash.
# Append unconditionally and do NOT touch .config here: this hook also runs
# during artifact version calculation, when no .config is present.
# Built-in (=y) on purpose: no module to load in the initramfs, so
# `mdadm --incremental` works the instant udev sees the first RAID member.
function custom_kernel_config__mdboot_enable_md_raid() {
	display_alert "Extension: ${EXTENSION}: enabling MD/RAID in kernel" "BLK_DEV_MD + personalities" "info"
	opts_y+=(
		"BLK_DEV_MD"  # md core / RAID support
		"MD_RAID0"    # RAID0 (striping) - what this image's root sits on
		"MD_RAID1"    # the rest: cheap, keeps the kernel usable for other levels
		"MD_RAID10"
		"MD_RAID456"
	)
}

# --- 3. config-less assembly --------------------------------------------------
# pre_customize_image runs on ${SDCARD} before update-initramfs. The mdadm
# package's postinst auto-generates /etc/mdadm/mdadm.conf by scanning whatever
# md arrays are visible *in the build environment* -- which baked a stray
# RAID1_ARRAY entry from the Armbian build host into the initramfs. Replace it
# so arrays are assembled incrementally by udev (64-md-raid-assembly.rules)
# straight from on-disk metadata, with nothing pinned by config.
function pre_customize_image__mdboot_configless_mdadm() {
	display_alert "Extension: ${EXTENSION}: writing config-less mdadm.conf" "udev incremental" "info"
	mkdir -p "${SDCARD}/etc/mdadm"
	printf '%s\n' \
		'# Managed by the mdboot build extension.' \
		'# No ARRAY lines on purpose: arrays are assembled incrementally by udev' \
		'# (/usr/lib/udev/rules.d/64-md-raid-assembly.rules) from on-disk md' \
		'# metadata. HOMEHOST <ignore> = treat every array as local, so an array' \
		'# created on another host still assembles cleanly.' \
		'HOMEHOST <ignore>' \
		> "${SDCARD}/etc/mdadm/mdadm.conf"
}
