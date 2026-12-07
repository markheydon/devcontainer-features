# Cursor CLI

Installs the [official Cursor CLI](https://cursor.com/cli) into the container user's `~/.local/bin` via [cursor.com/install](https://cursor.com/install), then runs `cursor-agent update --channel cursor` so image rebuilds stay on the Cursor channel instead of the Grok Build unified CLI.

**Consumer reference:** [docs site — Cursor CLI](https://markheydon.github.io/devcontainer-features/features/cursor-cli/)

## Local test

```bash
shellcheck src/cursor-cli/install.sh
./scripts/test-features.sh cursor-cli mcr.microsoft.com/devcontainers/base:ubuntu
```

The installer URL is not checksum-pinned; CI needs outbound access to `cursor.com` and `downloads.cursor.com`.