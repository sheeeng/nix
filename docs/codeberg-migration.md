# Codeberg Migration

This document describes how to move the `nix`, `nix-secrets`, and
`nix-secrets-example` repositories from GitHub to Codeberg. The `.forgejo/workflows` directory contains the
Forgejo Actions workflows.

## Prerequisites

- Create the `sheeeng/nix`, `sheeeng/nix-secrets`, and
  `sheeeng/nix-secrets-example` repositories on Codeberg.
- Make `nix-secrets` private.
- Match the GitHub visibility of `nix-secrets-example`.
- Prepare a Linux host that runs Nix with flakes enabled.

## Enable Actions

Codeberg disables Actions on new repositories. Open the `nix` repository
settings. Go to Units, then Overview, and enable Actions.

## Register the Runner

1. Open the Codeberg repository settings. Go to Actions, then Runners.
2. Create a registration token.
3. Install `forgejo-runner` from nixpkgs on the host.
4. Register the runner with the `nixos:host` label.
5. Add Node.js, Bash, Git, and OpenSSH to the `PATH` of the runner
   service. The `actions/checkout` action needs Node.js, and the shell
   steps need Bash and OpenSSH.
6. Run `forgejo-runner` as a service on the host.

The `nixos:host` label runs jobs on the host directly. Docker is not necessary.
Keep the SOPS age key out of the runner. Workflows do not need it.

The runner user has one home directory for all jobs. Use a disposable,
isolated runner for pull requests from untrusted contributors. Workflows
write the deploy key to `RUNNER_TEMP` and remove it when the job ends.

## Add Secrets

Add these secrets in the repository settings.

| Name | Purpose |
| --- | --- |
| `NIX_SECRETS_DEPLOY_KEY` | Private SSH key with read access to `nix-secrets`. |
| `RENOVATE_GITHUB_TOKEN` | Read only GitHub token that prevents API rate limits. |
| `RENOVATE_TOKEN` | Codeberg access token that Renovate uses. |

Add the matching public key as a read only deploy key on `nix-secrets`.
If `nix-secrets-example` is private, add the key there as well.

Workflows pin the Codeberg ED25519 host key to the fingerprint in the
[Codeberg SSH Fingerprint Document][codeberg-ssh-fingerprint]. Update the
workflows if Codeberg rotates its host key.

## Move the Repositories

1. Push each repository to its new Codeberg remote. Push to an empty
   repository only.
2. Change the `nix-secrets` and `nix-secrets-example` inputs in `flake.nix`
   to `git+ssh://git@codeberg.org/sheeeng/<name>.git?ref=main&shallow=1`.
3. Run `nix flake lock` to refresh `flake.lock`.
4. Run `nix flake check`.
5. Dispatch the Run Renovate workflow once to verify the token.

## Workflow Coverage

| GitHub Workflow | Codeberg Status |
| --- | --- |
| Check Nix Flake | Migrated. |
| Run Pre-Commit via Nix | Migrated as Run Pre-Commit. |
| Validate Renovate Configuration | Migrated. |
| Update Flake Lock | Replaced by Renovate lock file maintenance. |
| Check Nix Evaluation | Not migrated. |
| Format with Treefmt | Not migrated. |
| Review Dependency | Not migrated. GitHub specific. |
| Show Nix Information | Not migrated. |
| Update Nix Fetchgit Dependencies | Not migrated. |
| Update Terraform Binary Version | Not migrated. |

## References

- [Forgejo Actions User Guide][forgejo-actions]
- [Codeberg Self-Hosted Actions][codeberg-actions]
- [Renovate Forgejo Platform][renovate-forgejo]

[codeberg-actions]: https://docs.codeberg.org/ci/actions/
[codeberg-ssh-fingerprint]: https://docs.codeberg.org/security/ssh-fingerprint/
[forgejo-actions]: https://forgejo.org/docs/latest/user/actions/
[renovate-forgejo]: https://docs.renovatebot.com/modules/platform/forgejo/
