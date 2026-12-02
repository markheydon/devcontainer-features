# Solo Vault feature

Installs the published [Solo Vault](https://github.com/markheydon/solo-vault) `sv` CLI into the container user's `~/.local/bin` using the official release install scripts.

**Consumer reference:** [solo-vault on the docs site](https://markheydon.github.io/devcontainer-features/features/solo-vault/).

## Testing

```bash
shellcheck src/solo-vault/install.sh
./scripts/test-features.sh solo-vault mcr.microsoft.com/devcontainers/base:ubuntu
```

Feature tests download a finished GitHub Release (about 77 MB on linux-x64 when `version` is `latest`). On `mcr.microsoft.com/devcontainers/base:ubuntu`, CI also runs scenario `install_pinned_version` (semver pin / fixture mode).

The maintainable pin lives in [test/solo-vault/sync-target-version.txt](../../test/solo-vault/sync-target-version.txt). Keep it aligned with `version` in [test/solo-vault/scenarios.json](../../test/solo-vault/scenarios.json) and post-publish job `test-solo-vault-pin` in [test.yml](../../.github/workflows/test.yml). When adding releases, pick a finished semver that remains on GitHub Releases.

Assertions: [test/solo-vault/test.sh](../../test/solo-vault/test.sh) (`latest`) and [test/solo-vault/install_pinned_version.sh](../../test/solo-vault/install_pinned_version.sh) (pinned).