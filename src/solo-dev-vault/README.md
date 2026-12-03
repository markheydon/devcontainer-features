# Solo Dev Vault feature

Installs the published [Solo Dev Vault](https://github.com/markheydon/solo-dev-vault) `sv` CLI into the container user's `~/.local/bin` using the official release install scripts. **`sv run` needs Azure CLI (`az`)**, which this install script does **not** add—consumers use the [azure-cli](https://github.com/devcontainers/features/tree/main/src/azure-cli) feature or another approved install path.

The legacy GHCR id `solo-vault` still publishes alongside `solo-dev-vault` for backward compatibility.

**Consumer reference:** [Solo Dev Vault on the docs site](https://markheydon.github.io/devcontainer-features/features/solo-dev-vault/).

## What gets installed

| Component | Location |
|-----------|----------|
| **`sv`** | `~/.local/bin/sv` (container user, typically `vscode`) |
| **Install receipt** | `~/.local/share/solo-dev-vault/install-receipt.txt` |
| **Uninstall script copy** | `~/.local/share/solo-dev-vault/uninstall-sv.sh` |
| **PATH** | `/etc/profile.d/solo-dev-vault.sh` and a marked block in the user's `.bashrc` / `.profile` |
| **Prerequisites report** | `/usr/local/share/solo-dev-vault/prerequisites.txt` |

`apt`: `ca-certificates`, `curl`, `python3-minimal` (release metadata and install scripts only).

## Testing

```bash
shellcheck src/solo-dev-vault/install.sh
./scripts/test-features.sh solo-dev-vault mcr.microsoft.com/devcontainers/base:ubuntu
```

Feature tests download a finished GitHub Release (about 77 MB on linux-x64 when `version` is `latest`). On `mcr.microsoft.com/devcontainers/base:ubuntu`, CI also runs scenario `install_pinned_version` (semver pin / fixture mode).

The maintainable pin lives in [test/solo-dev-vault/sync-target-version.txt](../../test/solo-dev-vault/sync-target-version.txt). Keep it aligned with `version` in [test/solo-dev-vault/scenarios.json](../../test/solo-dev-vault/scenarios.json) and post-publish job `test-solo-dev-vault-pin` in [test.yml](../../.github/workflows/test.yml). When adding releases, pick a finished semver that remains on GitHub Releases.

Post-publish smoke also runs `test-solo-dev-vault-legacy-id` against `ghcr.io/.../solo-vault:latest` so the `legacyIds` alias stays installable.

Assertions: [test/solo-dev-vault/test.sh](../../test/solo-dev-vault/test.sh) (`latest`) and [test/solo-dev-vault/install_pinned_version.sh](../../test/solo-dev-vault/install_pinned_version.sh) (pinned).