# lava-discord-provider

Nix packaging of [Lucky3028/terraform-provider-discord](https://github.com/Lucky3028/terraform-provider-discord) so magma (and the fleet's `lava-operator`) can consume it as a Terraform provider.

## What this ships

- `packages.x86_64-linux.terraform-provider-discord` — the binary at `$out/bin/terraform-provider-discord`, extracted from the pinned upstream release.
- `packages.x86_64-linux.dockerImage-amd64` — a thin OCI image whose entrypoint copies that binary to `/plugins/terraform-provider-discord`. It's the initContainer form the `lava-operator` chart consumes: shared `emptyDir` volume, one `cp`, done.

## Published image

`ghcr.io/pleme-io/lava-discord-provider:v2.7.0` (also `:latest`) — public.

## Why this shape

The `lava-operator` pod's main container is Rust-only; it has no shell, no unzip, no way to fetch a binary at startup. An initContainer that owns the "get the binary into a shared volume" step keeps the main image clean and the provisioning declarative: bump the tag here, roll the operator, no image rebuild of the operator itself.

## Version

Tracks Lucky3028 releases. `v2.7.0` is the current pin. To bump:

1. `nix-prefetch-url --unpack <asset-url>` for the new `linux_amd64.zip`
2. Update `version` and `sha256` in `flake.nix`
3. `nix build .#dockerImage-amd64 && docker load < result`
4. `docker tag lava-discord-provider:vNEW ghcr.io/pleme-io/lava-discord-provider:vNEW && docker push ...`
