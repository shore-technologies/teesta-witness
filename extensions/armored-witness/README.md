# Armored Witness family

A TEESTA family extension that builds the four firmware components of the [Armored Witness](https://github.com/transparency-dev/armored-witness): the bootloader, the trusted OS, the applet and the USB armory recovery image. The build uses the upstream Makefiles and pinned TamaGo toolchains.

> **Upstream sunset notice.** The upstream Armored Witness repositories state that they are sunsetting and will be archived in early 2027, and they advise against new deployments. The output of this family is unsigned development firmware. The build creates no firmware manifests, signs no firmware and publishes no entries to any transparency log. Use the supported release and verification process of the upstream project for any device deployment.

## Layout

| File | Purpose |
|---|---|
| `builder.pkrvars.hcl`, `builder.sh` | The builder image `tee-builder-armored-witness`: ARM cross tools and the two pinned TamaGo toolchains, each checked against its SHA-256. |
| `pipeline.sh`, `10-sources.sh` to `60-package.sh` | The stages: fetch or copy the sources, build each component, package the output. |
| `lib.sh` | The helper of the stages that prepares a source tree and computes its digest. |
| `targets/armored-witness.pkrvars.hcl` | The target: artifacts, measurements, pinned commits and settings. |

The stages use TEESTA's shared scripts (`scripts/lib/common.sh` and `scripts/lib/package.sh`), which the `teesta` CLI mounts next to every family in the build container.

## What is pinned

- The bootloader, the trusted OS and the applet are pinned to commits of the `transparency-dev` repositories in the target file.
- The recovery image is pinned to a commit of `usbarmory/armory-ums`.
- TamaGo 1.25.0 builds the bootloader, the trusted OS and the applet; TamaGo 1.22.6 builds the recovery image.

With the same inputs and keys, repeated builds produce identical artifacts.

## Required inputs

A build requires caller-provided **public** verifier key files, which are mounted, and the settings that the applet uses to find firmware updates. The keys, the log origin and the update URLs are embedded in the firmware.

| Input | Kind | Required |
|---|---|---|
| `log_public_key` | Mount of a public key file | Yes |
| `os_public_key1` | Mount of a public key file | Yes |
| `os_public_key2` | Mount of a public key file | Yes |
| `applet_public_key` | Mount of a public key file | Yes |
| `log_origin` | Setting | Yes |
| `ft_log_url` | Setting | Yes |
| `ft_bin_url` | Setting | Yes |
| `rest_distributor_base_url` | Setting | No; the default is `https://api.transparency.dev` |
| `bastion_addr` | Setting | No |

```sh
teesta build armored-witness \
  --extension /path/to/teesta-witness/extensions/armored-witness \
  --mount log_public_key=./keys/log.pub \
  --mount os_public_key1=./keys/os-1.pub \
  --mount os_public_key2=./keys/os-2.pub \
  --mount applet_public_key=./keys/applet.pub \
  --setting log_origin=example.dev/firmware \
  --setting ft_log_url=https://example.dev/firmware/log/ \
  --setting ft_bin_url=https://example.dev/firmware/artefacts/
```

The first build creates the builder image; `teesta builder armored-witness --extension DIR` creates it explicitly. Fetched sources are kept in the Docker volume `tee-armored-witness-source`, so repeat builds reuse them.

## Local source checkouts

Without `--payload`, the applet is built from the pinned upstream commit. To build from local checkouts instead of the pinned sources, pass these overrides:

| Option | Source |
|---|---|
| `--payload PATH` | The applet checkout. |
| `--mount boot_source=PATH` | The bootloader checkout. |
| `--mount os_source=PATH` | The trusted OS checkout. |
| `--mount recovery_source=PATH` | The recovery image checkout. |

Each checkout must be a Git checkout. Its revision and the digest of its source tree are recorded in `manifest.json`, also for local overrides.

## Output

| Artifact | Measurement | Content |
|---|---|---|
| `armored-witness-boot.imx` | `boot_sha256` | The bootloader. |
| `trusted_os.elf` | `os_sha256` | The trusted OS. |
| `trusted_applet.elf` | `applet_sha256` | The applet. |
| `armory-ums.imx` | `recovery_sha256` | The recovery image. |

Each measurement is the SHA-256 of an unsigned build output. The family packages no guest tool and uses no `rootfs/` or `init.sh` hooks of add-on extensions; the build log says so when an add-on has them.
