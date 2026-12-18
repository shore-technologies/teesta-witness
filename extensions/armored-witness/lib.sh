#!/usr/bin/env bash

aw_source_digest() {
  (
    cd "$1" || exit 1
    find . -path './.git' -prune -o -type f -print0 |
      LC_ALL=C sort -z |
      xargs -0 -r sha256sum |
      sha256sum |
      cut -d' ' -f1
  )
}

aw_prepare_source() {
  local name="$1" repo="$2" commit="$3" override="$4"
  local cache_root source_dir destination ready temporary actual_commit
  [[ "$name" =~ ^[a-z][a-z0-9-]*$ ]] || die "invalid Armored Witness component name: ${name}"
  cache_root="${CACHE_DIR:-${PIPELINE_TMP}/cache}/armored-witness"
  destination="${PIPELINE_TMP}/workspaces/${name}"
  ready="${PIPELINE_TMP}/workspaces/${name}.ready"
  if [[ -n "$override" ]]; then
    [[ -d "$override" ]] || die "local ${name} source is not a directory: ${override}"
    source_dir="$override"
    if [[ ! -f "$ready" ]]; then
      [[ ! -e "$destination" ]] || die "incomplete local ${name} source copy already exists"
      mkdir -p "$destination"
      cp -a "${source_dir}/." "$destination/"
      chown -R "$(id -u):$(id -g)" "$destination"
      : > "$ready"
    fi
  else
    [[ "$commit" =~ ^[0-9a-f]{40}$ ]] || die "${name} source commit must be a full 40-character SHA-1"
    source_dir="${cache_root}/${name}-${commit}"
    if [[ ! -d "${source_dir}/.git" ]]; then
      [[ ! -e "$source_dir" ]] || die "cached ${name} source is not a Git checkout: ${source_dir}"
      mkdir -p "$cache_root"
      temporary="$(mktemp -d "${cache_root}/.${name}-XXXXXX")"
      if ! {
        git init --quiet "$temporary" &&
          git -C "$temporary" fetch --quiet --depth=1 "$repo" "$commit" &&
          git -C "$temporary" checkout --quiet --detach FETCH_HEAD
      }; then
        rm -rf -- "$temporary"
        die "could not fetch pinned ${name} source ${repo}@${commit}"
      fi
      if ! mv -T "$temporary" "$source_dir"; then
        rm -rf -- "$temporary"
        [[ -d "${source_dir}/.git" ]] || die "could not install cached ${name} source"
      fi
    fi
    actual_commit="$(git -C "$source_dir" rev-parse HEAD)"
    [[ "$actual_commit" == "$commit" ]] || die "cached ${name} source is at ${actual_commit}, expected ${commit}"
    if [[ ! -f "$ready" ]]; then
      [[ ! -e "$destination" ]] || die "incomplete ${name} worktree already exists"
      mkdir -p "$destination"
      cp -a "${source_dir}/." "$destination/"
      : > "$ready"
    fi
  fi

  AW_SOURCE_DIR="$destination"
  AW_SOURCE_REVISION="$(git -C "$destination" rev-parse HEAD 2>/dev/null)" ||
    die "${name} source must be a Git checkout so its revision can be recorded"
  AW_SOURCE_DIGEST="$(aw_source_digest "$destination")"
  if [[ -n "$override" ]]; then
    AW_SOURCE_REFERENCE="local:${AW_SOURCE_REVISION}"
  else
    AW_SOURCE_REFERENCE="${repo}@${AW_SOURCE_REVISION}"
  fi
}
