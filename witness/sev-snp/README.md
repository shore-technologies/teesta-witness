# Witness in an AMD SEV-SNP guest

Target: `sev-snp` (kernel, initramfs, firmware and launch parameters for an SEV-SNP guest).

What the payload must be:

- A static Linux binary for `amd64` (`--payload-kind binary`), or a directory or container image with an executable entrypoint.

How it is built:

```sh
teesta build sev-snp --payload ./witness --payload-kind binary
```

What TEESTA provides here:

- The expected `LAUNCH_DIGEST` of the image, with the firmware (`firmware.fd`) and the launch parameters (`launch.json`) it was computed for.
- The `teesta` guest tool at `/teesta/teesta` and the kernel modules of the SEV-SNP guest device. The payload can bind its own key into a report:

  ```sh
  /teesta/teesta attest evidence --nonce "$NONCE" --key-hash "$KEY_HASH" --out /tmp/evidence.json
  ```

- Verification outside the guest: `teesta verify <dir> --evidence FILE --nonce HEX --key-hash HEX`.

Limits to plan for:

- The launch digest has not been compared with a report from SEV-SNP hardware.
- The guest is an initramfs. Network and storage are whatever the host attaches; nothing persists across boots.
