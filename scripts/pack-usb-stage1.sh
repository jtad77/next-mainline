#!/usr/bin/env bash
# Wrap the first-stage FIT as a signed ChromeOS kernel image.
# This script only writes a file inside the artifact directory; it never writes to a disk device.
set -euo pipefail

ARTIFACT_DIR=${1:?usage: pack-usb-stage1.sh ARTIFACT_DIR [DEVKEYS_DIR] [OUTPUT_FILE]}
KEYS_DIR=${2:-"$HOME/chromeos-devkeys"}
OUTPUT=${3:-"$ARTIFACT_DIR/quigon-kern-a-stage1.bin"}
FIT="$ARTIFACT_DIR/mt8189-quigon-nopcie.itb"
CMDLINE="$ARTIFACT_DIR/cmdline-mt8189-quigon-nopcie.txt"

for f in "$FIT" "$CMDLINE" "$KEYS_DIR/kernel.keyblock" "$KEYS_DIR/kernel_data_key.vbprivk"; do
    [[ -s "$f" ]] || { echo "Missing required file: $f" >&2; exit 1; }
done
command -v futility >/dev/null || { echo "futility not found" >&2; exit 1; }

TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
# crosutils uses a 512-byte dummy bootloader stub for ARM64 boards without a local stub.
dd if=/dev/zero of="$TMP/bootloader.bin" bs=512 count=1 status=none

futility vbutil_kernel --pack "$OUTPUT" \
    --keyblock "$KEYS_DIR/kernel.keyblock" \
    --signprivate "$KEYS_DIR/kernel_data_key.vbprivk" \
    --version 1 \
    --config "$CMDLINE" \
    --bootloader "$TMP/bootloader.bin" \
    --vmlinuz "$FIT" \
    --arch arm64

VERIFY_ARGS=()
if [[ -s "$KEYS_DIR/root_key.vbpubk" ]]; then
    VERIFY_ARGS+=(--signpubkey "$KEYS_DIR/root_key.vbpubk")
fi
futility vbutil_kernel --verify "$OUTPUT" "${VERIFY_ARGS[@]}"

BYTES=$(stat -c %s "$OUTPUT")
KERN_A_BYTES=33554432
if (( BYTES > KERN_A_BYTES )); then
    echo "ERROR: signed kernel image is $BYTES bytes; KERN-A is only $KERN_A_BYTES bytes" >&2
    rm -f "$OUTPUT"
    exit 1
fi

chmod 0600 "$OUTPUT"
sha256sum "$OUTPUT"
echo "Signed ChromeOS kernel image ready: $OUTPUT ($BYTES bytes)"
echo "No block device has been modified."
