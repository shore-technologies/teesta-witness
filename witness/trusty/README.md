# Witness on Trusty

Targets: `trusty-qemu` (the app is built into the Trusty kernel image for QEMU) and `trusty-imx95` (a loadable, signed app for the i.MX 95).

What the payload must be:

- A source checkout with the app in `trusty/app/<name>/` and its `rules.mk`. Crates of the checkout go under `crates/`, vendored crates under `trusty/vendor/`.
- Built by Trusty's own toolchain. A Linux binary cannot run here, so the witness logic needs a build as a Trusty app.

How it is built:

```sh
teesta build trusty-qemu --payload /path/to/checkout --setting trusty_app_name=<name>
```

Settings name the app and its crates: `trusty_app_name` (required), `trusty_first_party_crates`, `trusty_vendor_crates`, `trusty_build_env`, and `trusty_extra_crate` with its repository, ref and subdirectory.

Limits to plan for:

- TEESTA records the SHA-256 of the built images as measurements. It collects no runtime attestation evidence for Trusty.
- `trusty-imx95` signs with NXP's public development key, which is not suitable for production.
- A Trusty app has no network stack of its own; it talks to the normal world through Trusty IPC.
