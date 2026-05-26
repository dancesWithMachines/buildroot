#!/bin/sh
#
# mdboot post-image script - Orange Pi Zero 2W
#
# Assembles a 16 MiB SPI-NOR flash image:
#
#   0x000000  u-boot-sunxi-with-spl.bin   SPL + U-Boot proper
#   0x0F0000  (U-Boot environment area)   CONFIG_ENV_OFFSET, 64 KiB, left blank
#   0x100000  mdboot.itb                  FIT: kernel + DTB + initramfs
#
# The FIT image stores the offset, size and compression of every component,
# so U-Boot's bootm can locate and decompress each one correctly - no manual
# padding/offset guessing required.

set -e

BINARIES_DIR="${1:-${BINARIES_DIR}}"
BOARD_DIR="$(cd "$(dirname "$0")" && pwd)"
HOST_DIR="${HOST_DIR:-$(dirname "${BINARIES_DIR}")/host}"
MKIMAGE="${HOST_DIR}/bin/mkimage"

# mkimage shells out to dtc to compile the .its - ensure the buildroot
# host dtc is reachable on PATH.
export PATH="${HOST_DIR}/bin:${PATH}"

FLASH_SIZE=$((16 * 1024 * 1024))   # 16 MiB SPI NOR
FIT_OFFSET=$((0x100000))           # FIT starts at 1 MiB (after U-Boot + env)

ITB="${BINARIES_DIR}/mdboot.itb"
FLASH_IMG="${BINARIES_DIR}/spi-flash.bin"

# mkimage compiles the .its with dtc, which resolves /incbin/ paths relative
# to the .its file's own directory. Copy it next to the binaries so Image.gz,
# the DTB and rootfs.cpio.gz are picked up.
cp -f "${BOARD_DIR}/kernel.its" "${BINARIES_DIR}/kernel.its"

echo "mdboot: building FIT image (mdboot.itb)..."
( cd "${BINARIES_DIR}" && "${MKIMAGE}" -f kernel.its mdboot.itb )

FIT_SIZE=$(stat -c %s "${ITB}")
echo "mdboot: FIT image is ${FIT_SIZE} bytes"

if [ $((FIT_OFFSET + FIT_SIZE)) -gt "${FLASH_SIZE}" ]; then
	echo "mdboot: ERROR - FIT (${FIT_SIZE} B) overflows 16 MiB SPI flash" >&2
	exit 1
fi

echo "mdboot: assembling 16 MiB SPI flash image..."
dd if=/dev/zero of="${FLASH_IMG}" bs=1M count=16 status=none
dd if="${BINARIES_DIR}/u-boot-sunxi-with-spl.bin" of="${FLASH_IMG}" \
	bs=4k conv=notrunc status=none
dd if="${ITB}" of="${FLASH_IMG}" bs=4k seek=256 conv=notrunc status=none

echo "mdboot: SPI flash image ready:"
ls -lh "${FLASH_IMG}" "${ITB}"
