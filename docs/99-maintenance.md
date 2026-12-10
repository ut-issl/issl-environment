# Maintenance

This page covers how releases of this repository are published and how the repository moves to a new NixOS release.

## Releases

This repository is configured to automatically bump the version and publish a release
when a pull request is merged with one of the following labels:

- `update::major`
- `update::minor`
- `update::patch`

For more details, see [`conjikidow/bump-version-action`](https://github.com/conjikidow/bump-version-action).

Renovate's pull requests that change only `flake.lock` or the packages under `pkgs/` need none of these labels.
Every Monday (UTC), `.github/workflows/release-lock-refreshes.yaml` requests a patch release
when they have changed the environment since the latest release.
It skips the release while any other unreleased commit touches `flake.nix`, `flake.lock`, `home-modules/`, `pkgs/`, or `scripts/`.

## NixOS Release Updates

A few days after a new NixOS release is tagged, Renovate opens a pull request that moves `flake.nix` to it.
A workflow then commits the re-locked `flake.lock` to the same branch.

This repository ships a `nixos-release-update` skill for coding agents
that support [Agent Skills](https://agentskills.io) (e.g. Codex or Claude Code).
Invoke it with `$nixos-release-update` in Codex or `/nixos-release-update` in Claude Code.
Before the merge, it reviews how the pull request changes the installed packages.
After the merge, it adds the notable version changes to the notes of the release that the merge publishes.
