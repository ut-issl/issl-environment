# Contribution Guidelines

## Pre-commit Hooks Setup

This repository recommends using [`prek`](https://prek.j178.dev) (a faster, drop-in alternative to [`pre-commit`](https://pre-commit.com)).

Install the hooks by running:

```sh
uvx prek install
```

If `prek` is already installed:

```sh
prek install
```

If you prefer `pre-commit`:

```sh
uvx pre-commit install
```

The hook types to install are set by `default_install_hook_types` in `.pre-commit-config.yaml`.

## Commit Message Linting

This repository enforces [Conventional Commits](https://www.conventionalcommits.org) in pre-commit hooks and CI,
so your commit messages must follow that format.

This repository uses squash merge by default, and the pull request title is used as the final commit message.
Therefore, your pull request title must also follow Conventional Commits.

You can maintain Conventional Commits manually, but automation tools such as Commitizen or cz-git can help.
Any tool is fine, but this repository uses [`commitizen-tools/commitizen`](https://github.com/commitizen-tools/commitizen) for checks, so it is recommended.

Install Commitizen:

```sh
uv tool install commitizen
```

Use Commitizen instead of `git commit`:

```sh
cz commit
```

For more details, see [Commitizen documentation](https://commitizen-tools.github.io/commitizen/).

## Version Bumping by Labels

This repository is configured to automatically bump versions when a pull request is merged with one of the following labels:

- `update::major`
- `update::minor`
- `update::patch`

For more details, see [`conjikidow/bump-version-action`](https://github.com/conjikidow/bump-version-action).

## NixOS Release Updates

A few days after a new NixOS release is tagged, Renovate opens a pull request that moves `flake.nix` to it.
A workflow then commits the re-locked `flake.lock` to the same branch.

This repository ships a `nixos-release-update` skill for coding agents
that support [Agent Skills](https://agentskills.io) (e.g. Codex or Claude Code).
Invoke it with `$nixos-release-update` in Codex or `/nixos-release-update` in Claude Code.
Before the merge, it reviews how the pull request changes the installed packages.
After the merge, it adds the notable version changes to the notes of the release that the merge publishes.
