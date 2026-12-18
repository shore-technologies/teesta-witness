# Witness in an Arm CCA realm

Target: `cca-emu` (the Arm CCA stack for QEMU with the payload in a realm).

What the payload must be:

- A static Linux binary for `arm64` (`--payload-kind binary`), or a directory or container image with an executable entrypoint.

How it is built:

```sh
teesta build cca-emu --payload ./witness --payload-kind binary
```

On an `amd64` host the build needs an `arm64` guest tool: pass the `teesta-linux-arm64` release binary with `--guest-tool`.

Limits to plan for:

- `cca-emu` is development tooling. Its realm token is signed with public test keys, so its evidence is not rooted in hardware.
- The realm initial measurement (`RIM`) is recorded as not computed.
- TEESTA appraises a realm token only against a platform key that the verifier supplies, and `RIM` only against a reference that the verifier supplies. Collection in a realm has not been run.
