# TEESTA Witness

Witness images that are built with [TEESTA](https://github.com/shore-technologies/teesta), the build pipeline for trusted execution environment images. This repository holds no build tooling of its own: it holds family extensions and payloads that the `teesta` CLI builds.

| Path | Content | State |
|---|---|---|
| [`extensions/armored-witness/`](extensions/armored-witness/) | A TEESTA family extension that builds the Armored Witness firmware from pinned upstream sources. | Builds unsigned development firmware. |
| [`witness/`](witness/) | The place of a witness payload that targets every environment TEESTA builds for. | Structure only; there is no payload code yet. |

## Prerequisites

- The `teesta` binary, from a [TEESTA release](https://github.com/shore-technologies/teesta/releases) or built from source. TEESTA does not ship the `armored-witness` target; it comes from this repository.
- Docker with a running daemon for image builds. The CLI downloads its pinned Packer on first use.
- Network access while the builder image is built and while pinned sources are fetched.

## Build the Armored Witness firmware

Pass the family directory with `--extension`. The target then appears next to the built-in ones:

```sh
teesta list --extension ./extensions/armored-witness

teesta build armored-witness \
  --extension ./extensions/armored-witness \
  --mount log_public_key=./keys/log.pub \
  --mount os_public_key1=./keys/os-1.pub \
  --mount os_public_key2=./keys/os-2.pub \
  --mount applet_public_key=./keys/applet.pub \
  --setting log_origin=example.dev/firmware \
  --setting ft_log_url=https://example.dev/firmware/log/ \
  --setting ft_bin_url=https://example.dev/firmware/artefacts/
```

The output directory `output/armored-witness/` holds the bootloader, the trusted OS, the applet and the recovery image with TEESTA's record of the build: `manifest.json`, `measurements.json`, `SHA256SUMS` and `provenance.json`. `teesta sign` and `teesta verify` work on it as on any other TEESTA output.

The output is unsigned development firmware, and the upstream project is sunsetting. Read the [family notes](extensions/armored-witness/README.md) before you build it.

## Checks

```sh
make smoke TEESTA=/path/to/teesta
make lint
```

`make smoke` needs `git` and `python3`, and neither Docker nor network access. It runs the Armored Witness pipeline on the host against stand-in sources and toolchains, with the shared scripts that the `teesta` binary exports, and then runs `teesta list` and `teesta build` with the extension against stand-ins for Docker and Packer. It does not build real firmware.

## License

MIT; see [`LICENSE`](LICENSE). The firmware sources that the Armored Witness family fetches have their own licenses.
