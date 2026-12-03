# Agent Instructions

Repository-specific operating rules for AI coding agents.

## Core Context

Read before non-trivial changes:

- `GOALS.md`
- `CONVENTIONS.md`
- `CONTRIBUTING.md`

Optional: `adr/` only when present and an architectural decision is in scope (use the ADR skill).

## Language

UK English in documentation, comments, and user-facing text.

## Tech Stack

- Bash install scripts (`install.sh`) per [Dev Container Features](https://containers.dev/implementors/features/).
- Feature metadata in `devcontainer-feature.json` under `src/<feature-id>/`.
- CI: `devcontainers/action` (validate and publish), ShellCheck, pre-publish feature tests via [scripts/test-features.sh](scripts/test-features.sh) ([feature-test.yml](.github/workflows/feature-test.yml)), post-publish smoke test via `@devcontainers/cli`.

## Skills

Project skills live in `.agents/skills/`.

| Skill | Use when |
|---|---|
| `code-review` | Reviewing install scripts, metadata, or CI-related changes before merge |
| `goals-review` | Drift check against GOALS.md and feature inventory |
| `create-architectural-decision-record` | Creating an ADR (only when user asks or policy needs recording) |
| `project-documentation` | Diátaxis-aligned, project-aware docs (README, `docs/`, placement) |

## Task Routing

- **Features** (`src/**/install.sh`, `src/**/devcontainer-feature.json`): `CONVENTIONS.md`.
- **Documentation** (`**/*.md` except `adr/`): documentation skills.
- **ADRs** (`adr/*.md`): ADR skill only.

## Not Allowed Without Explicit Instruction

- Change GHCR publish namespace, OCI layout, or `features-namespace` in [.github/workflows/publish.yml](.github/workflows/publish.yml).
- Add unpinned remote downloads (`curl | bash`) without checksums or version pins.
- Weaken `set -e` or idempotency patterns on install scripts.
- Modify CI/CD behaviour.
- Commit secrets or API keys.
- Bypass commit signing or git hooks (for example `--no-gpg-sign`, `--no-verify`) when creating commits for this repository.

## Git commits

This repository requires **signed commits** on the default branch (GitHub ruleset: `required_signatures`). Commits merged to `main` must carry a valid OpenPGP (or SSH) signature that GitHub accepts.

When creating commits locally:

- Use normal `git commit` with signing enabled (`commit.gpgsign` / your usual signing setup). Do not pass `--no-gpg-sign` to work around a missing or misconfigured key.
- Do not skip hooks with `--no-verify` unless the user explicitly asks for that exception.
- If signing fails in the environment, stop and report the error; do not disable signing in git config or commit flags to proceed.

## Pull Request Workflow

Follow [CONTRIBUTING.md](CONTRIBUTING.md).

Before opening a PR (local checks mirror CI where possible):

```bash
shellcheck src/**/install.sh
# Optional when Docker is available — full matrix: ./scripts/test-features.sh
# devcontainer features test -f <feature-id> -i mcr.microsoft.com/devcontainers/base:ubuntu .
```

See [.devcontainer/README.md](.devcontainer/README.md) for maintainer tooling (ShellCheck, Dev Container CLI, host Docker, [scripts/test-features.sh](scripts/test-features.sh)).

On every PR and push to `main`, GitHub Actions runs ShellCheck ([lint.yml](.github/workflows/lint.yml)), feature validation ([validate.yml](.github/workflows/validate.yml)), and [scripts/test-features.sh](scripts/test-features.sh) per job in [feature-test.yml](.github/workflows/feature-test.yml). After merge, features publish and the post-publish smoke test workflow runs ([test.yml](.github/workflows/test.yml)).

When install behaviour changes:

- Bump the feature `version` in `devcontainer-feature.json`.
- Extend assertions in `test/<feature-id>/test.sh` and keep post-publish smoke jobs in [test.yml](.github/workflows/test.yml) in sync.
- For **spec-kit** postCreate sync, keep [test/spec-kit/sync-target-version.txt](test/spec-kit/sync-target-version.txt) valid for downgrade sync tests (documented in [src/spec-kit/README.md](src/spec-kit/README.md#testing)).
- For **aspire-cli** postCreate sync, keep [test/aspire-cli/sync-target-version.txt](test/aspire-cli/sync-target-version.txt) valid for version sync tests (documented in [src/aspire-cli/README.md](src/aspire-cli/README.md#testing)).
- For **solo-dev-vault** pinned install, keep [test/solo-dev-vault/sync-target-version.txt](test/solo-dev-vault/sync-target-version.txt) aligned with [test/solo-dev-vault/scenarios.json](test/solo-dev-vault/scenarios.json) and `test-solo-dev-vault-pin` in [test.yml](.github/workflows/test.yml) (documented in [src/solo-dev-vault/README.md](src/solo-dev-vault/README.md#testing)).

All agent-authored pull requests require human review before merge.
