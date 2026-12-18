# Witness in an Intel TDX guest

Target: `tdx` (kernel, initramfs and a unified kernel image for a TDX guest).

What the payload must be:

- A static Linux binary for `amd64` (`--payload-kind binary`), or a directory or container image with an executable entrypoint.

How it is built:

```sh
teesta build tdx --payload ./witness --payload-kind binary
```

Limits to plan for:

- The expected measurements are `MRTD`, `RTMR1` and `RTMR2` for a QEMU direct boot with the builder's firmware. `RTMR0` depends on the host and is recorded as not computed.
- Every image carries the `teesta` guest tool at `/teesta/teesta`. The payload can bind its own key into a TD quote with `/teesta/teesta attest evidence --nonce HEX --key-hash HEX`, and `teesta verify --evidence` compares `MRTD`, `RTMR1` and `RTMR2` with the signed build. This has run under emulation only, not in a TD.
- The guest is an initramfs. Network and storage are whatever the host attaches; nothing persists across boots.
