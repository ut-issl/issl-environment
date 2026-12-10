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
