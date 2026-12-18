#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${script_dir}/../../scripts/lib/common.sh"
source "${script_dir}/lib.sh"

aw_prepare_source recovery "$RECOVERY_REPO" "$RECOVERY_COMMIT" "${RECOVERY_SOURCE:-}"
tamago="${TAMAGO_ROOT:-/opt/tamago-go}/${RECOVERY_TAMAGO_VERSION:-1.22.6}"
[[ -x "${tamago}/bin/go" ]] || die "pinned TamaGo ${RECOVERY_TAMAGO_VERSION:-1.22.6} is unavailable"
GOROOT="$tamago" TAMAGO="${tamago}/bin/go" BUILD="TEESTA-${AW_SOURCE_REVISION:0:12}" \
  make --no-print-directory -C "$AW_SOURCE_DIR" imx
install -m 0644 "${AW_SOURCE_DIR}/armory-ums.imx" "${OUTPUT_DIR}/armory-ums.imx"
digest="$(sha256_file "${OUTPUT_DIR}/armory-ums.imx")"
record_measurement recovery_sha256 SHA256 "$digest" "SHA-256 of unsigned upstream recovery image output"
