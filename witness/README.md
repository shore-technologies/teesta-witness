# Witness payload

This directory is the place of a witness for the public witness network: a service that checks transparency-log checkpoints and cosigns them. The goal is one payload that TEESTA packages for every environment it builds for, so that the same witness runs on Trusty, in a Nitro Enclave, and in TDX, SEV-SNP and Arm CCA guests.

There is no payload code here yet. The directories below hold only notes on what each environment needs from the payload.

| Directory | TEESTA target | Payload form |
|---|---|---|
| [`trusty/`](trusty/) | `trusty-qemu`, `trusty-imx95` | A Trusty app in a source checkout. |
| [`nitro/`](nitro/) | `nitro`, `nitro-emu` | A container image, a Docker build context or a static binary. |
| [`tdx/`](tdx/) | `tdx` | A static Linux binary for `amd64`, or a directory or image with an entrypoint. |
| [`sev-snp/`](sev-snp/) | `sev-snp` | The same as `tdx`. |
| [`cca/`](cca/) | `cca-emu` | A static Linux binary for `arm64`, or a directory or image with an entrypoint. |
| [`cvm/`](cvm/) | `cvm` | The same as `tdx`. |

## What every environment needs from the payload

- **One source, several builds.** The Linux guests take the same program built for `amd64` and `arm64`; Trusty takes it as a Trusty app, which is a different build of the same logic.
- **A static binary for the Linux guests.** The guest is an initramfs with busybox and no shared libraries. A `binary` payload is installed as `/payload/run` and started by the generated `/init`; when it exits, the guest powers off.
- **Keys that are created inside the environment.** Where the environment has attestation evidence, the payload binds the hash of its public keys into the report, so that a verifier can tie the keys to the measured image.
- **A record of the build.** Every TEESTA build writes `manifest.json`, `measurements.json`, `SHA256SUMS` and `provenance.json`; `teesta sign` signs them and `teesta verify` checks them.

## Attestation evidence

In a guest that carries the `teesta` guest tool, the payload can run `/teesta/teesta attest evidence --nonce HEX --key-hash HEX`: the first 32 bytes of the report data are the key hash, and the last 32 bytes are the SHA-256 of the nonce followed by the user data. `teesta verify --evidence FILE --nonce HEX --key-hash HEX` then requires that key hash and compares the reported measurements with the signed build. Which environments have evidence, what ties it to the image, and what has run on hardware is in TEESTA's [validation status](https://teesta.io/reference/attestation-overview/); no environment has been validated on hardware yet.
