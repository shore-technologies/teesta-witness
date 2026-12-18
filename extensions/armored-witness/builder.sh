#!/usr/bin/env bash
set -euo pipefail

export DEBIAN_FRONTEND=noninteractive
apt-get update
apt-get install -y --no-install-recommends \
  binutils-arm-none-eabi \
  build-essential \
  ca-certificates \
  curl \
  gcc-arm-none-eabi \
  git \
  make \
  python3 \
  tar \
  u-boot-tools
rm -rf /var/lib/apt/lists/*

install_tamago() {
  local version="$1" checksum="$2" archive_name="tamago-go${1}.linux-amd64.tar.gz"
  local temporary archive extracted install_dir
  temporary="$(mktemp -d)"
  archive="${temporary}/${archive_name}"
  if ! curl --fail --location --retry 3 --silent --show-error \
    "https://github.com/usbarmory/tamago-go/releases/download/tamago-go${version}/${archive_name}" \
    --output "$archive"; then
    rm -rf -- "$temporary"
    return 1
  fi
  if ! printf '%s  %s\n' "$checksum" "$archive" | sha256sum --check --status; then
    printf 'TamaGo %s archive checksum mismatch\n' "$version" >&2
    rm -rf -- "$temporary"
    return 1
  fi
  extracted="${temporary}/root"
  mkdir -p "$extracted"
  if ! tar -xzf "$archive" -C "$extracted"; then
    rm -rf -- "$temporary"
    return 1
  fi
  install_dir="/opt/tamago-go/${version}"
  if ! mkdir -p "$install_dir" || ! cp -a "${extracted}/usr/local/tamago-go/." "$install_dir/" || ! test -x "${install_dir}/bin/go"; then
    rm -rf -- "$temporary"
    return 1
  fi
  rm -rf -- "$temporary"
}

install_tamago 1.25.0 5f7d86746071189d78394b1dd63a0da99d900e306ab9396f53ea07bc747b6ada
install_tamago 1.22.6 5f73d829b74531699652a001c13406e85b7d968c9557f3d59dd44452ea500eec
