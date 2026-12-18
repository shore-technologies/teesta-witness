#!/usr/bin/env bash
#
# Checks the family extensions of this repository without Docker or network
# access. The Armored Witness pipeline runs on the host against stand-in
# sources, a stand-in `make` and stand-in TamaGo toolchains, with the shared
# scripts that the teesta binary exports. The teesta CLI then resolves the
# family through --extension with stand-ins for Docker and Packer.
#
# Usage: TEESTA_BIN=/path/to/teesta bash tests/smoke.sh
set -euo pipefail

repo_dir="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
family_dir="${repo_dir}/extensions/armored-witness"
teesta="${TEESTA_BIN:-teesta}"

if ! command -v "$teesta" >/dev/null; then
  printf 'smoke.sh: the teesta binary was not found; set TEESTA_BIN to its path\n' >&2
  exit 2
fi
teesta="$(command -v "$teesta")"
for tool in git python3 sha256sum; do
  command -v "$tool" >/dev/null || { printf 'smoke.sh: %s is required\n' "$tool" >&2; exit 2; }
done

tmp="$(mktemp -d)"
trap 'rm -rf -- "$tmp"' EXIT

checks=0
ok() {
  checks=$((checks + 1))
  printf 'ok %d - %s\n' "$checks" "$1"
}

# expect_failure NAME MESSAGE COMMAND...: the command must fail and print MESSAGE.
expect_failure() {
  local name="$1" message="$2" log="${tmp}/${1}.log"
  shift 2
  if "$@" > "$log" 2>&1; then
    printf 'expected failure: %s\n' "$name" >&2
    exit 1
  fi
  if ! grep -q -F -- "$message" "$log"; then
    printf '%s failed without the message "%s":\n' "$name" "$message" >&2
    cat "$log" >&2
    exit 1
  fi
  ok "$name"
}

# --- target contract --------------------------------------------------------

python3 - "$family_dir" <<'PYEOF'
import pathlib
import re
import sys

family = pathlib.Path(sys.argv[1])
for name in ("builder.pkrvars.hcl", "builder.sh", "pipeline.sh", "lib.sh"):
    assert (family / name).is_file(), f"{name} is missing"
text = (family / "targets/armored-witness.pkrvars.hcl").read_text()
value = lambda name: re.search(rf'^{name}\s*=\s*"([^"]*)"', text, re.M).group(1)
assert value("target") == "armored-witness" and value("family") == "armored-witness"
assert value("payload_kind") == "dir" and value("payload_source") == ""
assert re.search(r'^family\s*=\s*"armored-witness"', (family / "builder.pkrvars.hcl").read_text(), re.M)
for name in ("artifacts", "measurements", "settings"):
    assert re.search(rf"^{name}\s*=", text, re.M), f"the target does not declare {name}"
for name in ("boot", "os", "applet", "recovery"):
    assert re.search(rf'^\s*{name}_commit\s*=\s*"[0-9a-f]{{40}}"', text, re.M), f"{name} is not pinned to a commit"
assert "guest_tool" not in text, "the firmware target packages no guest tool"
# The family carries its own helper: nothing outside it is sourced except the
# shared scripts that teesta mounts next to every family.
for script in family.glob("*.sh"):
    for source in re.findall(r'^\s*source\s+"([^"]+)"', script.read_text(), re.M):
        assert source in (
            "${script_dir}/lib.sh",
            "${script_dir}/../../scripts/lib/common.sh",
            "${script_dir}/../../scripts/lib/package.sh",
        ), f"{script.name} sources {source}"
PYEOF
ok "armored-witness: the target file pins every source and the family is self-contained"

"$teesta" list > "${tmp}/list-built-in.log"
if grep -q 'armored-witness' "${tmp}/list-built-in.log"; then
  printf 'this teesta binary has a built-in armored-witness target; use a release that does not ship it\n' >&2
  exit 1
fi
"$teesta" list --extension "$family_dir" > "${tmp}/list.log"
grep -q -E '^armored-witness +armored-witness$' "${tmp}/list.log"
ok "armored-witness: teesta lists the target only with --extension"

# --- pipeline on the host ---------------------------------------------------

# The build container holds the family at /opt/images/families/<family> next
# to the shared scripts. An exported pipeline has the same layout.
pipeline="${tmp}/pipeline"
"$teesta" eject "$pipeline" > /dev/null
cp -R "$family_dir" "${pipeline}/extensions/armored-witness"

fixtures="${tmp}/fixtures"
fake_bin="${tmp}/bin"
mkdir -p "$fixtures" "$fake_bin"
fixture_repo() {
  local name="$1" directory="${fixtures}/$1"
  mkdir -p "$directory"
  git -C "$directory" init -q
  printf '%s fixture source\n' "$name" > "${directory}/source.txt"
  git -C "$directory" add source.txt
  git -C "$directory" -c user.name='smoke fixture' -c user.email='smoke@example.invalid' \
    -c commit.gpgsign=false commit -qm fixture
}
for component in boot os applet recovery; do
  fixture_repo "$component"
done
cat > "${fake_bin}/make" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
directory=""
target=""
while [[ $# -gt 0 ]]; do
  if [[ "$1" == -C ]]; then
    directory="$2"
    shift 2
  else
    case "$1" in
      imx | trusted_os_release | trusted_applet_nosign) target="$1" ;;
    esac
    shift
  fi
done
case "$(basename "$directory"):$target" in
  boot:imx) printf 'fixture bootloader\n' > "${directory}/armored-witness-boot.imx" ;;
  os:trusted_os_release) mkdir -p "${directory}/bin"; printf 'fixture OS\n' > "${directory}/bin/trusted_os.elf" ;;
  applet:trusted_applet_nosign)
    mkdir -p "${directory}/bin"
    printf 'fixture applet %s %s\n' "$FT_LOG_URL" "$FT_BIN_URL" > "${directory}/bin/trusted_applet.elf"
    ;;
  recovery:imx) printf 'fixture recovery\n' > "${directory}/armory-ums.imx" ;;
  *) printf 'unexpected fixture make invocation: %s %s\n' "$directory" "$target" >&2; exit 2 ;;
esac
EOF
chmod +x "${fake_bin}/make"
for version in 1.25.0 1.22.6; do
  mkdir -p "${fixtures}/tamago/${version}/bin"
  printf '#!/bin/sh\nprintf "go version go%s linux/amd64\\n"\n' "$version" > "${fixtures}/tamago/${version}/bin/go"
  chmod +x "${fixtures}/tamago/${version}/bin/go"
done
for key in log os-1 os-2 applet; do
  printf '%s fixture public key\n' "$key" > "${fixtures}/${key}.pub"
done

artifacts=armored-witness-boot.imx,trusted_os.elf,trusted_applet.elf,armory-ums.imx
measurements=boot_sha256,os_sha256,applet_sha256,recovery_sha256
zero_commit=0000000000000000000000000000000000000000

# run_pipeline NAME [VARIABLE=VALUE...]: run the family pipeline into
# ${tmp}/NAME/output; later assignments override the defaults.
run_pipeline() {
  local name="$1"
  shift
  env -u EXTENSIONS_DIR PATH="${fake_bin}:$PATH" \
    TARGET=armored-witness FAMILY=armored-witness OUTPUT_DIR="${tmp}/${name}/output" \
    PIPELINE_TMP="${tmp}/${name}/pipeline-tmp" CACHE_DIR="${tmp}/${name}/cache" \
    ARTIFACT_NAMES="$artifacts" MEASUREMENT_NAMES="$measurements" \
    PAYLOAD_KIND=dir PAYLOAD_SOURCE="${fixtures}/applet" PAYLOAD_REF=fixture-applet \
    HOST_UID="$(id -u)" HOST_GID="$(id -g)" \
    LOG_ORIGIN=fixture.dev LOG_PUBLIC_KEY="${fixtures}/log.pub" \
    FT_LOG_URL=https://fixture.invalid/log/ FT_BIN_URL=https://fixture.invalid/artefacts/ \
    OS_PUBLIC_KEY1="${fixtures}/os-1.pub" OS_PUBLIC_KEY2="${fixtures}/os-2.pub" \
    APPLET_PUBLIC_KEY="${fixtures}/applet.pub" \
    BOOT_REPO=https://fixture.invalid/boot.git BOOT_COMMIT="$zero_commit" BOOT_SOURCE="${fixtures}/boot" \
    OS_REPO=https://fixture.invalid/os.git OS_COMMIT="$zero_commit" OS_SOURCE="${fixtures}/os" \
    APPLET_REPO=https://fixture.invalid/applet.git APPLET_COMMIT="$zero_commit" \
    RECOVERY_REPO=https://fixture.invalid/recovery.git RECOVERY_COMMIT="$zero_commit" \
    RECOVERY_SOURCE="${fixtures}/recovery" TAMAGO_ROOT="${fixtures}/tamago" \
    TAMAGO_VERSION=1.25.0 RECOVERY_TAMAGO_VERSION=1.22.6 \
    "$@" \
    bash "${pipeline}/extensions/armored-witness/pipeline.sh"
}

run_pipeline first > "${tmp}/first.log" 2>&1 || { cat "${tmp}/first.log" >&2; exit 1; }
output="${tmp}/first/output"
(cd "$output" && sha256sum -c SHA256SUMS > /dev/null)
python3 - "$output" "$artifacts" "$measurements" <<'PYEOF'
import hashlib
import json
import pathlib
import re
import sys

output = pathlib.Path(sys.argv[1])
artifacts = sys.argv[2].split(",")
declared = sys.argv[3].split(",")

manifest = json.loads((output / "manifest.json").read_text())
assert manifest["target"] == "armored-witness" and manifest["family"] == "armored-witness", manifest
assert [item["name"] for item in manifest["artifacts"]] == artifacts, manifest["artifacts"]
digests = {}
for item in manifest["artifacts"]:
    data = (output / item["name"]).read_bytes()
    digests[item["name"]] = hashlib.sha256(data).hexdigest()
    assert item["sha256"] == digests[item["name"]] and item["size"] == len(data), item
inputs = {item["name"]: item for item in manifest["inputs"]}
for name in ("boot-source", "os-source", "applet-source", "recovery-source", "payload",
             "tamago-toolchain", "tamago-recovery-toolchain"):
    assert re.fullmatch(r"sha256:[0-9a-f]{64}", inputs[name]["digest"]), inputs.get(name)
for name in ("boot-source", "os-source", "applet-source", "recovery-source"):
    assert re.fullmatch(r"local:[0-9a-f]{40}", inputs[name]["reference"]), inputs[name]
assert manifest["tools"]["tamago"] == "1.25.0" and manifest["tools"]["tamago-recovery"] == "1.22.6", manifest["tools"]
assert manifest["measurements"] == "measurements.json"

measurements = json.loads((output / "measurements.json").read_text())
assert measurements["target"] == "armored-witness" and measurements["family"] == "armored-witness"
assert sorted(measurements["measurements"]) == sorted(declared), measurements
for name, artifact in zip(declared, artifacts):
    entry = measurements["measurements"][name]
    assert entry["status"] == "computed" and entry["value"] == digests[artifact], (name, entry)
PYEOF
ok "armored-witness: the pipeline builds four artifacts and records sources, toolchains and digests"

run_pipeline second > "${tmp}/second.log" 2>&1 || { cat "${tmp}/second.log" >&2; exit 1; }
for name in ${artifacts//,/ } measurements.json; do
  cmp -s "${output}/${name}" "${tmp}/second/output/${name}" || { printf '%s differs between two builds\n' "$name" >&2; exit 1; }
done
run_pipeline other-urls FT_LOG_URL=https://other.invalid/log/ > "${tmp}/other-urls.log" 2>&1 || { cat "${tmp}/other-urls.log" >&2; exit 1; }
if cmp -s "${output}/trusted_applet.elf" "${tmp}/other-urls/output/trusted_applet.elf"; then
  printf 'the firmware update URL did not reach the applet build\n' >&2
  exit 1
fi
ok "armored-witness: the same inputs give the same artifacts, and the update URLs reach the applet build"

addon="${tmp}/addon"
mkdir -p "${addon}/rootfs"
printf 'unused\n' > "${addon}/rootfs/file"
run_pipeline addon EXTENSIONS_DIR="$addon" > "${tmp}/addon.log" 2>&1 || { cat "${tmp}/addon.log" >&2; exit 1; }
grep -q 'family armored-witness does not use rootfs/ or init.sh hooks' "${tmp}/addon.log"
ok "armored-witness: guest hooks of an add-on extension are reported as unused"

expect_failure armored-witness-missing-key 'LOG_PUBLIC_KEY must point to a mounted public verification key file' \
  run_pipeline missing-key LOG_PUBLIC_KEY="${fixtures}/missing.pub"
expect_failure armored-witness-missing-log-origin 'required environment variable LOG_ORIGIN is not set' \
  run_pipeline missing-log-origin LOG_ORIGIN=
expect_failure armored-witness-missing-update-url 'required environment variable FT_BIN_URL is not set' \
  run_pipeline missing-update-url FT_BIN_URL=
expect_failure armored-witness-other-toolchain 'supports pinned TamaGo 1.25.0 only' \
  run_pipeline other-toolchain TAMAGO_VERSION=1.26.0
expect_failure armored-witness-short-commit 'source commit must be a full 40-character SHA-1' \
  run_pipeline short-commit BOOT_SOURCE= BOOT_COMMIT=3fceeb2

# --- teesta build with stand-ins for Docker and Packer ----------------------

# Docker reports a daemon and an existing builder image. Packer records its
# arguments and, for `build`, delivers the output of the pipeline run above
# into the output directory that teesta chose, where teesta adds provenance.
cli_bin="${tmp}/cli-bin"
packer_log="${tmp}/packer.log"
mkdir -p "$cli_bin" "${tmp}/project"
printf '#!/bin/sh\nif [ "$1" = info ]; then echo 29.0.0; exit 0; fi\necho sha256:present\n' > "${cli_bin}/docker"
cat > "${cli_bin}/packer" <<'EOF'
#!/usr/bin/env bash
set -euo pipefail
if [[ "$1" == version ]]; then
  printf 'Packer v1.99.0\n'
  exit 0
fi
printf '%s\n' "$*" >> "$SMOKE_PACKER_LOG"
[[ "$1" == build ]] || exit 0
output_dir=""
previous=""
for argument in "$@"; do
  if [[ "$previous" == -var && "$argument" == output_dir=* ]]; then
    output_dir="${argument#output_dir=}"
  fi
  previous="$argument"
done
[[ -n "$output_dir" ]] || { printf 'the build has no output_dir\n' >&2; exit 1; }
mkdir -p "${output_dir}/armored-witness"
cp "$SMOKE_PIPELINE_OUTPUT"/* "${output_dir}/armored-witness/"
EOF
chmod +x "${cli_bin}/docker" "${cli_bin}/packer"
(
  cd "${tmp}/project"
  PATH="${cli_bin}:$PATH" SMOKE_PACKER_LOG="$packer_log" SMOKE_PIPELINE_OUTPUT="$output" \
    "$teesta" build armored-witness --extension "$family_dir" \
    --packer "${cli_bin}/packer" --builder-image fixture:latest --tools-dir "${tmp}/tools" \
    --mount "log_public_key=${fixtures}/log.pub" \
    --mount "os_public_key1=${fixtures}/os-1.pub" \
    --mount "os_public_key2=${fixtures}/os-2.pub" \
    --mount "applet_public_key=${fixtures}/applet.pub" \
    --setting log_origin=fixture.dev \
    --setting ft_log_url=https://fixture.invalid/log/ \
    --setting ft_bin_url=https://fixture.invalid/artefacts/ > "${tmp}/build.log" 2>&1
) || { cat "${tmp}/build.log" >&2; exit 1; }
build_command="$(grep '^build ' "$packer_log")"
for expected in \
  "-var-file=${family_dir}/targets/armored-witness.pkrvars.hcl" \
  "family_dir=${family_dir}" \
  "builder_image=fixture:latest" \
  '"log_origin" = "fixture.dev"' \
  "\"log_public_key\" = \"${fixtures}/log.pub\""; do
  if [[ "$build_command" != *"$expected"* ]]; then
    printf 'the Packer build command does not contain %s:\n%s\n' "$expected" "$build_command" >&2
    exit 1
  fi
done
if [[ "$build_command" == *guest_tool_path* ]]; then
  printf 'the firmware build received a guest tool:\n%s\n' "$build_command" >&2
  exit 1
fi
built="${tmp}/project/output/armored-witness"
(cd "$built" && sha256sum -c SHA256SUMS > /dev/null)
python3 - "$built" <<'PYEOF'
import json
import pathlib
import sys

output = pathlib.Path(sys.argv[1])
statement = json.loads((output / "provenance.json").read_text())
subjects = {item["name"] for item in statement["subject"]}
for name in ("armored-witness-boot.imx", "trusted_os.elf", "trusted_applet.elf", "armory-ums.imx",
             "manifest.json", "measurements.json"):
    assert name in subjects, (name, subjects)
PYEOF
ok "armored-witness: teesta build resolves the family, its target, mounts and settings, and writes provenance"

expect_failure armored-witness-guest-tool 'target armored-witness packages no guest tool' \
  env PATH="${cli_bin}:$PATH" SMOKE_PACKER_LOG="$packer_log" SMOKE_PIPELINE_OUTPUT="$output" \
  "$teesta" build armored-witness --extension "$family_dir" --guest-tool "$teesta" \
  --packer "${cli_bin}/packer" --builder-image fixture:latest --tools-dir "${tmp}/tools" --output "${tmp}/guest-tool-output"

# --- witness structure ------------------------------------------------------

for environment in trusty nitro tdx sev-snp cca cvm; do
  [[ -s "${repo_dir}/witness/${environment}/README.md" ]] ||
    { printf 'witness/%s/README.md is missing\n' "$environment" >&2; exit 1; }
done
[[ -s "${repo_dir}/witness/README.md" ]]
ok "witness: every environment has its place in the structure"

printf 'witness smoke test passed: %d checks\n' "$checks"
