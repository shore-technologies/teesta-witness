# Witness on a cloud confidential VM

Target: `cvm` (one UEFI disk image with service profiles for the confidential VMs of AWS, Google Cloud and Azure).

What the payload must be:

- The same static Linux binary for `amd64` as for the `tdx` and `sev-snp` guests (`--payload-kind binary`), or a directory or container image with an executable entrypoint.

How it is built:

```sh
teesta build cvm --payload ./witness --payload-kind binary
```

Limits to plan for:

- No `cvm` image has been registered or run on a cloud service.
- What ties the image to the evidence differs per service, and some services attest only the provider's firmware. TEESTA's [validation status](https://teesta.io/reference/attestation-overview/) lists each service.
- The guest brings up no network. A witness that serves requests needs one.
