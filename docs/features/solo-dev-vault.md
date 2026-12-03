# Solo Dev Vault

Installs the published **`sv`** CLI from [Solo Dev Vault](https://github.com/markheydon/solo-dev-vault) GitHub Releases into the container user's `~/.local/bin`. Use **`sv run`** with a committed `solo-vault.json` manifest so secret values reach a child process only (not the shell).

This feature installs **`sv` only**. It follows the [official Linux install contract](https://github.com/markheydon/solo-dev-vault/blob/main/docs/how-to/install-sv.md): checksum-verified release assets, user-local binary, and a post-install note when runtime prerequisites are missing.

## Azure CLI (`az`) — not included

**`sv --version`** works after this feature installs. **`sv run`** (the usual Key Vault workflow) needs the Azure CLI command **`az`** on `PATH` and a successful **`az login`** in the **running** container.

This feature **does not** install `az`, the .NET SDK, Azure credentials, or sign you in to Azure. Add the official [azure-cli](https://github.com/devcontainers/features/tree/main/src/azure-cli) dev container feature (or another supported way to install the Azure CLI) when you need Key Vault access. Metadata lists `azure-cli` under `installsAfter` for **ordering only** when both features appear in your `features` block—it does **not** pull Azure CLI in automatically.

**GHCR:** `ghcr.io/markheydon/devcontainer-features/solo-dev-vault:1`

## What gets installed

| Component | Location |
|-----------|----------|
| **`sv`** | `~/.local/bin/sv` (container user, typically `vscode`) |
| **Install receipt** | `~/.local/share/solo-dev-vault/install-receipt.txt` |
| **Uninstall script copy** | `~/.local/share/solo-dev-vault/uninstall-sv.sh` |
| **PATH** | `/etc/profile.d/solo-dev-vault.sh` and a marked block in the user's `.bashrc` / `.profile` |
| **Prerequisites report** | `/usr/local/share/solo-dev-vault/prerequisites.txt` (also printed at install time) |

`apt`: `ca-certificates`, `curl`, `python3-minimal` (release metadata and scripts only). **Not installed:** Azure CLI (`az`), .NET SDK, or Azure sign-in.

`apt` packages exist only to download and run the official release install scripts—they are not a substitute for `az`.

## Options

| Option | Default | Description |
|--------|---------|-------------|
| `version` | `latest` | Finished GitHub release to install. Use `latest` for the current finished release, or a semver such as `1.0.1` to pin that tag. Previews and drafts are rejected. |

Pinned semver uses the same official install scripts with `SV_INSTALL_FIXTURE` so the chosen tag's assets are used instead of `releases/latest`.

## Example `devcontainer.json`

**Microsoft dev container base (recommended):** images such as `mcr.microsoft.com/devcontainers/base:ubuntu` already include [common-utils](https://github.com/devcontainers/features/tree/main/src/common-utils); do not list it again.

```json
{
  "image": "mcr.microsoft.com/devcontainers/base:ubuntu",
  "features": {
    "ghcr.io/markheydon/devcontainer-features/solo-dev-vault:1": {
      "version": "latest"
    }
  }
}
```

**Legacy id** (still updated via `legacyIds` when published from this repository):

```json
"ghcr.io/markheydon/devcontainer-features/solo-vault:1": {}
```

Migrate to `solo-dev-vault` when convenient. See [Legacy feature ids](../guides/legacy-feature-ids.md).

Pin `version` to a finished semver (for example `"1.0.1"`) when you need reproducible image builds instead of `latest`.

This snippet installs and verifies `sv` only. For `sv run`, use the **With Azure CLI** example below (or add `ghcr.io/devcontainers/features/azure-cli:1` yourself).

**Plain or minimal base:** when your image does not already provide common-utils, add it so `installsAfter` ordering is explicit:

```json
{
  "image": "ubuntu:24.04",
  "features": {
    "ghcr.io/devcontainers/features/common-utils:2": {},
    "ghcr.io/markheydon/devcontainer-features/solo-dev-vault:1": {}
  }
}
```

**With Azure CLI** (for `sv run` and Key Vault reads), on a Microsoft .NET dev container image:

```json
{
  "image": "mcr.microsoft.com/devcontainers/dotnet:10.0",
  "features": {
    "ghcr.io/devcontainers/features/azure-cli:1": {},
    "ghcr.io/markheydon/devcontainer-features/solo-dev-vault:1": {
      "version": "latest"
    }
  }
}
```

Without the Azure CLI feature, install still succeeds; the prerequisites report records `az=missing` and points at `ghcr.io/devcontainers/features/azure-cli:1`.

## Prerequisites report

After `sv` installs, the feature writes and prints a short report:

- **`az=missing`:** add the official Azure CLI feature (or another approved install path) before `sv run`.
- **`az=present`:** run **`az login`** in the running container when you need to read secrets. The feature does not sign in at image build time.

This matches Solo Dev Vault's product boundary: install success does not require Azure CLI, but `sv run` does.

## Container environment

The CLI lives under the container user's home, not `/usr/local/bin`. Feature metadata cannot set `containerEnv` paths that depend on that home directory—the devcontainers spec does not expand `_REMOTE_USER_HOME` in `devcontainer-feature.json` ([devcontainers/cli#391](https://github.com/devcontainers/cli/issues/391)).

Login and interactive bash shells pick up `~/.local/bin` from `/etc/profile.d/solo-dev-vault.sh` and the user's shell snippets.

For **VS Code tasks** or other processes that do not run a login shell, add `remoteEnv`:

```json
"remoteEnv": {
  "PATH": "${containerEnv:HOME}/.local/bin:${containerEnv:PATH}"
}
```

## Workflow in the dev container

1. Rebuild or create the container with this feature (and Azure CLI if you use Key Vault).
2. Open a **new terminal** (or use `remoteEnv` as above) and run `sv --version`.
3. Add `solo-vault.json` to your project (see [Solo Dev Vault repository manifest](https://github.com/markheydon/solo-dev-vault/blob/main/docs/reference/repository-manifest.md)).
4. Run `az login`, then `sv run <your command>` from the directory that contains the manifest.

Official install and removal steps for hosts and containers: [Install sv](https://github.com/markheydon/solo-dev-vault/blob/main/docs/how-to/install-sv.md).

## Dependencies

Metadata sets `installsAfter` [common-utils](https://github.com/devcontainers/features/tree/main/src/common-utils) and [azure-cli](https://github.com/devcontainers/features/tree/main/src/azure-cli). Both are **soft** dependencies: the Dev Containers CLI orders them when they appear in your `features` block; if you omit them, `solo-dev-vault` still installs—and **azure-cli is never installed unless you list it**.

List `ghcr.io/devcontainers/features/azure-cli:1` when you want `sv run` against Key Vault. On Microsoft dev container bases, omit common-utils. See [Common-utils dependency](../guides/common-utils.md).

## Legacy id

`ghcr.io/markheydon/devcontainer-features/solo-vault:1` remains an alias for this feature. See [Legacy feature ids](../guides/legacy-feature-ids.md).

## Caveats

- **`sv run` requires `az`**, which this feature does not install. Expect install to succeed while the prerequisites report shows `az=missing` until you add Azure CLI.
- Intended for **Debian-family** images with `apt`, `curl`, and a non-root dev user with a writable home (typical Microsoft dev container images). The install script uses `_REMOTE_USER` when set, otherwise `vscode`, then `node`.
- Release binaries are published for **linux x64 and arm64** only; other CPU architectures fail at install time.
- Image build downloads the chosen GitHub release assets (on the order of tens of megabytes for `latest`). Allow time and network on first build.
- The CLI lives under the container user's home; persist that home volume if you expect upgrades across rebuilds without reinstalling `sv`.

## Common-utils

On Microsoft dev container bases, omit common-utils. On plain Ubuntu images, add `ghcr.io/devcontainers/features/common-utils:2` before solo-dev-vault. See [Common-utils dependency](../guides/common-utils.md).

## Source and contributing

- [Source on GitHub](https://github.com/markheydon/devcontainer-features/tree/main/src/solo-dev-vault)
- [Solo Dev Vault product docs](https://markheydon.me.uk/solo-dev-vault/)
- [Report an issue](https://github.com/markheydon/devcontainer-features/issues)
- [Contributing](../contributing.md)