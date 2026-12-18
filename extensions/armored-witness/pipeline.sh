#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${script_dir}/../../scripts/lib/common.sh"

require_value TARGET
require_value FAMILY
require_value OUTPUT_DIR
if [[ -z "${PIPELINE_TMP:-}" ]]; then
  PIPELINE_TMP="$(mktemp -d)"
  cleanup() {
    status=$?
    trap - EXIT
    rm -rf -- "$PIPELINE_TMP"
    exit "$status"
  }
  trap cleanup EXIT
fi
export PIPELINE_TMP
# The family builds firmware, not a guest root filesystem: rootfs/ and init.sh
# hooks of add-on extensions are reported as unused.
export GUEST_HOOKS=unused
mkdir -p "$PIPELINE_TMP" "$OUTPUT_DIR"
rm -f -- \
  "${OUTPUT_DIR:?}/armored-witness-boot.imx" \
  "${OUTPUT_DIR:?}/trusted_os.elf" \
  "${OUTPUT_DIR:?}/trusted_applet.elf" \
  "${OUTPUT_DIR:?}/armory-ums.imx" \
  "${OUTPUT_DIR:?}/manifest.json" \
  "${OUTPUT_DIR:?}/measurements.json" \
  "${OUTPUT_DIR:?}/SHA256SUMS"

run_stages "$script_dir" \
  10-sources.sh \
  20-boot.sh \
  30-os.sh \
  40-applet.sh \
  50-recovery.sh \
  60-package.sh
