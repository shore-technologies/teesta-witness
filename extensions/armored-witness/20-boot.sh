#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${script_dir}/../../scripts/lib/common.sh"
source "${script_dir}/lib.sh"

aw_prepare_source boot "$BOOT_REPO" "$BOOT_COMMIT" "${BOOT_SOURCE:-}"
tamago="${TAMAGO_ROOT:-/opt/tamago-go}/${TAMAGO_VERSION:-1.25.0}"
[[ -x "${tamago}/bin/go" ]] || die "pinned TamaGo ${TAMAGO_VERSION:-1.25.0} is unavailable"
GOROOT="$tamago" TAMAGO="${tamago}/bin/go" GIT_SEMVER_TAG="teesta-${AW_SOURCE_REVISION:0:12}" \
  make --no-print-directory -C "$AW_SOURCE_DIR" imx
install -m 0644 "${AW_SOURCE_DIR}/armored-witness-boot.imx" "${OUTPUT_DIR}/armored-witness-boot.imx"
digest="$(sha256_file "${OUTPUT_DIR}/armored-witness-boot.imx")"
record_measurement boot_sha256 SHA256 "$digest" "SHA-256 of unsigned upstream bootloader output"
