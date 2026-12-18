# Witness in an AWS Nitro Enclave

Targets: `nitro` (an EIF for AWS Nitro Enclaves) and `nitro-emu` (the same EIF with an emulator for development, whose evidence is not rooted in hardware).

What the payload must be:

- A container image, a directory with a `Dockerfile`, or a static Linux binary for `amd64`. TEESTA wraps a binary in a scratch image whose `CMD` is the binary followed by `payload_args`.

How it is built:

```sh
teesta build nitro --payload ./witness --payload-kind binary
```

Limits to plan for:

- An enclave has no network interface and no disk. It reaches the parent instance only over vsock, so the witness needs a vsock transport or a proxy on the parent.
- The measurements are `PCR0`, `PCR1` and `PCR2` of the EIF. `PCR8` is zero, because TEESTA does not sign the EIF.
- The attestation document comes from the enclave's NSM device. TEESTA can collect it over vsock and appraise it against the AWS root and `PCR0` to `PCR2`; no enclave run on AWS has confirmed this. A document of `nitro-emu` is unsigned.
