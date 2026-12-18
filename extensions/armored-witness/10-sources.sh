#!/usr/bin/env bash
set -euo pipefail

script_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
source "${script_dir}/../../scripts/lib/common.sh"
source "${script_dir}/lib.sh"

for name in LOG_PUBLIC_KEY OS_PUBLIC_KEY1 OS_PUBLIC_KEY2 APPLET_PUBLIC_KEY; do
  require_value "$name"
  [[ -f "${!name}" ]] || die "${name} must point to a mounted public verification key file"
done
require_value LOG_ORIGIN
require_value FT_LOG_URL
require_value FT_BIN_URL
[[ "${TAMAGO_VERSION:-1.25.0}" == 1.25.0 ]] || die "this builder image supports pinned TamaGo 1.25.0 only"
[[ "${RECOVERY_TAMAGO_VERSION:-1.22.6}" == 1.22.6 ]] || die "this builder image supports pinned recovery TamaGo 1.22.6 only"
for name in BOOT_REPO BOOT_COMMIT OS_REPO OS_COMMIT APPLET_REPO APPLET_COMMIT RECOVERY_REPO RECOVERY_COMMIT; do
  require_value "$name"
done

prepare_and_record() {
  local name="$1" repo="$2" commit="$3" override="$4"
  aw_prepare_source "$name" "$repo" "$commit" "$override"
  record_input "${name}-source" git "$AW_SOURCE_REFERENCE" "sha256:${AW_SOURCE_DIGEST}"
}

prepare_and_record boot "$BOOT_REPO" "$BOOT_COMMIT" "${BOOT_SOURCE:-}"
prepare_and_record os "$OS_REPO" "$OS_COMMIT" "${OS_SOURCE:-}"
prepare_and_record applet "$APPLET_REPO" "$APPLET_COMMIT" "${PAYLOAD_SOURCE:-}"
record_input payload directory "${PAYLOAD_REF:-upstream-applet}" "sha256:${AW_SOURCE_DIGEST}"
prepare_and_record recovery "$RECOVERY_REPO" "$RECOVERY_COMMIT" "${RECOVERY_SOURCE:-}"
record_tool tamago "${TAMAGO_VERSION:-1.25.0}"
record_tool tamago-recovery "${RECOVERY_TAMAGO_VERSION:-1.22.6}"
record_input tamago-toolchain archive "tamago-go${TAMAGO_VERSION:-1.25.0}.linux-amd64.tar.gz" \
  sha256:5f7d86746071189d78394b1dd63a0da99d900e306ab9396f53ea07bc747b6ada
record_input tamago-recovery-toolchain archive "tamago-go${RECOVERY_TAMAGO_VERSION:-1.22.6}.linux-amd64.tar.gz" \
  sha256:5f73d829b74531699652a001c13406e85b7d968c9557f3d59dd44452ea500eec
