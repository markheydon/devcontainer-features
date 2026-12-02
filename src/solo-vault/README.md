# Solo Vault feature

Installs the published [Solo Vault](https://github.com/markheydon/solo-vault) `sv` CLI into the container user's `~/.local/bin` using the official release install scripts.

**Consumer reference:** [solo-vault on the docs site](https://markheydon.github.io/devcontainer-features/features/solo-vault/).

## Testing

```bash
shellcheck src/solo-vault/install.sh
./scripts/test-features.sh solo-vault mcr.microsoft.com/devcontainers/base:ubuntu
```

Feature tests download a finished GitHub Release (about 77 MB on linux-x64 when `version` is `latest`). Pin `version` to a semver in `devcontainer.json` to exercise fixture mode locally without relying on `releases/latest` drift.

Assertions: [test/solo-vault/test.sh](../../test/solo-vault/test.sh).