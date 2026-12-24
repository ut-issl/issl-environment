# Repository Structure

This page explains how this repository is organized for development.

## Overview

This repository defines a shared user environment for ISSL with Nix flakes and Home Manager.

At a high level:

- `flake.nix` defines supported systems and Home Manager outputs.
- `home-modules/` defines the shared environment as composable modules, each holding the configuration files it deploys.
- `pkgs/` defines the packages that the shared environment installs but Nixpkgs does not provide.
- `scripts/` provides imperative entry points for setup and application.
- `tests/` verifies that the resulting environment and deployed files match expectations.
- `docs/` explains usage and maintenance.

## Top-Level Layout

### `flake.nix` and `flake.lock`

- `flake.nix` is the main entry point for the Nix-based configuration.
- It defines:
  - the upstream inputs such as `nixpkgs` and `home-manager`
  - supported systems
  - the shared Home Manager module exported as `homeModules.common`, aliased as `homeModules.default`
  - the overlay exported as `overlays.default`, which adds the packages under `pkgs/`
  - the packages exported as `packages.<system>`: those under `pkgs/`, and `home-manager` aliased as `default`
  - Home Manager configurations such as `common-x86_64-linux` and its Bash-only variant `common-bash-only-x86_64-linux`
  - basic checks built from those configurations
- `flake.lock` pins dependency revisions for reproducibility.

### `home-modules/`

This directory contains the Home Manager modules that define the shared environment.
Each module is a directory holding its Nix expression together with the configuration files it deploys.

- `<name>/<name>.nix` is the module itself, such as `nix/nix.nix`, `git/git.nix`, or `python/python.nix`.
  - `shell/shell.nix` holds what Bash and Zsh share.
    `bash/bash.nix` and `zsh/zsh.nix` hold what belongs to one shell only.
  - `zsh/zsh.nix` deploys the shared Zsh configuration unless the `issl.zsh.enable` option is set to `false`.
- Every other file in the directory is a configuration file that the module deploys, such as `git/gitconfig` or `python/pythonrc.py`,
  or a script that the module builds into a command, such as `nix/nix-memory-limit.sh`.
- `default.nix` is the aggregation point, and the only `default.nix` in this directory tree.
  It imports every module directory automatically.

### `pkgs/`

This directory contains the packages that the shared environment installs but Nixpkgs does not provide,
such as the tools developed in the laboratory.
Each package is a directory named after it, and nothing else sits directly under `pkgs/`.

- `<name>/package.nix` defines how the package is built, including the release asset it fetches for each system.
- `<name>/source.json` holds the GitHub repository, the version, and the hash of the fetched file for each system.
  It is the only file that changes when the package is updated, whether by hand or by Renovate.

`flake.nix` reads the directory with `lib.packagesFromDirectoryRecursive`.
It adds every package to `pkgs` through `overlays.default`, which `homeModules.common` applies,
and exports every package as `packages.<system>.<name>`, so that `nix build .#<name>` builds one on its own.
The `local-packages` check fails once Nixpkgs provides a package of the same name.

### `scripts/`

This directory contains imperative shell entry points.

- `scripts/bootstrap-host.sh` prepares the host for setup: it installs Nix and offers optional login shell registration,
  GitHub SSH access, and Docker Engine setup.
  - The login shell registration points `/etc/passwd` at `~/.local/state/issl/login-shell`,
    the link that `zsh/zsh.nix` deploys and retargets on every switch.
  - `scripts/apply.sh` sources this script and reuses that registration after the switch when Zsh is enabled.
- `scripts/setup.sh` is the script-based setup entry point.
  - It prepares the host for setup through `scripts/bootstrap-host.sh`.
  - It clones this repository into the install location, or updates the clone that is already there.
  - It is designed for users who start from a plain Linux environment.
- `scripts/apply.sh` applies this repository's shared configuration into the current user environment.
  - It writes include blocks or startup hooks into user-controlled files.
  - It places the shared configuration files under the ISSL config directory.
- `scripts/update-package-hashes.sh <name>...` recomputes the hashes in `pkgs/<name>/source.json` from its version.
  - The workflow `.github/workflows/update-package-hashes.yaml` runs it
    on the pull requests in which Renovate updates a version.
  - It also serves a package that is added or updated by hand.

### `tests/`

This directory contains shell-based validation scripts for each area of the environment.

- `lib.sh` provides the shared test helpers, such as assertions, test logging and failure reporting.
  Every `test-*.sh` sources it.
- `run.sh` runs all the test scripts except `test-setup.sh` in order.
- `test-setup.sh` checks how `scripts/setup.sh` clones or updates the repository.
  It runs only in the script-based setup job.
- Every other `test-*.sh` corresponds to the module of the same name, such as:
  - `test-shell.sh` checks the shared shell files and startup file integration.
  - `test-git.sh` checks Git installation and global include behavior.
  - `test-dev.sh` checks installation of the language-agnostic development tools.
  - `test-python.sh` checks tool installation and shared config wiring.
- `pty-driver.py` drives an interactive Python REPL under a PTY for `test-python.sh`.

These tests verify that the expected tools are available
and that the files each module deploys are installed and referenced correctly.
In GitHub Actions they run from two places.
The script-based setup is exercised by the `script-based` job of `.github/workflows/test.yaml`,
which has only this repository as its caller and therefore lives inline.
The config-repository-based setup is exercised by the reusable `.github/workflows/test-config-repository.yaml`,
which applies one flake target of one personal config repository and then runs these tests against the result.
Every axis it is tested over — the OS, the flake target — belongs to the matrix of the calling workflow,
so this repository, the template, and each personal config repository decide their own coverage.

### `docs/`

This directory contains user-facing and developer-facing documentation.
