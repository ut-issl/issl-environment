---
name: nixos-release-update
description: >-
  Guide a NixOS release update of the shared ISSL environment:
  review the Renovate pull request that moves `flake.nix` to a new NixOS and Home Manager release,
  and, once its release is published, add the notable version changes to the release notes.
  Use when asked to check a pull request titled `build(deps): update nixos release to <release>`
  or to write the release notes of the release it produced.
  Do not use for other dependency updates or for adding and updating modules.
---

# Update the NixOS Release

Take the shared environment to a new NixOS release in two phases:
review the Renovate pull request before it is merged, then extend the notes of the release it produces.

Renovate opens the pull request once the new release is tagged in Nixpkgs
and has passed the `minimumReleaseAge` of `.github/renovate.json5`.
It edits only the `nixpkgs` and `home-manager` URLs in `flake.nix`,
and `.github/workflows/update-flake-lock.yaml` then commits the re-locked `flake.lock` to the same branch.

Converse in the language the user writes in, but write the release notes in English.
Never merge the pull request, add labels to it, or edit a release without explicit approval:
the user merges, and the release notes reach everyone who uses the shared environment.
Evaluate the Nix expressions below one at a time and never build them;
each evaluation imports the whole package set and takes several hundred MiB.

## 1. Check the pull request

Find the pull request and confirm that its changes are what the update should be:

- `renovate[bot]` opened it from a branch of this repository, and it changes only `flake.nix` and `flake.lock`.
- `flake.nix` changes only the release in the `nixpkgs` and `home-manager` URLs.
  `home.stateVersion` stays unchanged, since it sets the defaults of every home that applies the shared environment.
- A commit by `github-actions[bot]` re-locks `flake.lock`,
  and the lock moves only the `nixpkgs` and `home-manager` entries.
  If that commit is missing, report it rather than re-locking by hand.
- The required checks pass.

Note the head commit that you checked.
Step 2 evaluates that commit; if the pull request moves on in the meantime, check the new head again.

## 2. Compare the installed packages

List the packages of `home.packages` with their versions,
once for the head of the pull request and once for the commit it branched from:

```sh
number=<pull request number>
head=<head commit checked in step 1>
git fetch origin main "pull/${number}/head"
base="$(git merge-base origin/main "${head}")"
out="$(mktemp -d)"
for commit in "${base}" "${head}"; do
  nix eval --impure --json \
    "git+file://$(git rev-parse --show-toplevel)?rev=${commit}#homeConfigurations.common-x86_64-linux.config.home.packages" \
    --apply 'map (p: let d = builtins.parseDrvName (p.name or "unknown"); in { n = p.pname or d.name; v = p.version or d.version; })' \
    > "${out}/${commit}.json"
done
```

`--impure` lets the configuration read `USER` and `HOME`.
Use `common-aarch64-linux` instead on an `aarch64` machine.
If either evaluation fails, stop and report it; compare only two outputs that each hold a non-empty JSON array.

Pair the two lists by name; a name can occur more than once, so compare the set of versions under each name.
Sort every changed package into one of these groups:

- a major or minor change, counting `0.14 → 0.15` as minor;
- a patch-only change;
- a version that is not a release, such as an `unstable` snapshot, or a package without a version.

Also note any package that was added or removed.

## 3. Read the upstream release notes

Read the release notes of the new release:

- Home Manager:
  `docs/release-notes/rl-<release without dot>.md` on the `release-<release>` branch of `nix-community/home-manager`,
  together with the news entries under `modules/misc/news/<year>/` that were added since the previous release.
- Nixpkgs: `doc/release-notes/rl-<release without dot>.section.md` on the `nixos-<release>` branch of `NixOS/nixpkgs`.

Keep only the items that touch what this repository installs or configures,
or what the template repository `ut-issl/personal-nix-config-template` ships.
Search `home-modules/` and the template, on GitHub or in a local clone,
for the option, module, or package that an item names.
Ignore items about options or packages that neither uses.

## 4. Report and wait for the merge

Report to the user:

- the result of step 1;
- the major and minor changes of step 2, with the notable ones (see step 5) first;
- the upstream items of step 3 that need a change in this repository or in the template, or that users have to act on.

Suggest the `update::minor` label for the pull request, then leave the label and the merge to the user.
Merging it with the label publishes a release whose notes GitHub generates from the merged pull requests.

## 5. Extend the release notes

Merging the pull request with the label makes `.github/workflows/bump-version.yaml` publish a release a few minutes later.
Find that release: it is the one whose generated notes list the pull request.
If no release lists it yet, wait rather than taking the latest release, which may still be the previous one.
While waiting, follow the runs of that workflow with `gh run list --workflow bump-version.yaml`,
and report a run that fails, is cancelled, or ends without a release instead of waiting further.

The release ships everything merged since the previous release, which can include changes that step 2 did not compare,
such as a lock refresh merged before the pull request.
Compare the previous and the new release instead.
The previous tag is the one in the `Full Changelog` link at the end of the generated notes.
Set `base` and `head` to the commits of the two tags, stopping if any command fails,
then run only the `out=` line and the `for` loop of step 2:

```sh
git fetch origin --tags
base="$(git rev-parse --verify 'refs/tags/<previous tag>^{commit}')"
head="$(git rev-parse --verify 'refs/tags/<new tag>^{commit}')"
```

Read the body of the release and keep a copy of it:

```sh
gh release view <tag> --json body --jq .body
```

Keep that body unchanged, and insert the following section right after its first line, the comment that names `.github/release.yaml`,
with a blank line before and after the section.
If the body already has this section, revise it instead of adding another.

```markdown
## Highlights

The shared environment now builds on NixOS and Home Manager <new release> instead of <old release>.
Notable version changes of the installed tools:

- <Tool> <old> → <new>
  - <What users have to do, with a link to the upstream guide.>
- <Tool> <old> → <new>

<details>
<summary>Other tools with a major or minor version change</summary>

- <tool> <old> → <new>

</details>
```

- The notable tools are the ones that can break what users build or write with them:
  compilers, build systems, language toolchains, and document processors, such as GCC, CMake, uv, and Typst.
  Linters, formatters, and other development tools go to the `<details>` list even when their major version changes,
  except that a tool made for a notable tool, such as typstyle for Typst, shares the line of that tool.
  List the tools that users have to act on first, then the rest in case-insensitive alphabetical order.
- Add a nested item only to a tool that users have to act on,
  such as a compiler that rejects code its previous version accepted.
  Link only to a page that you have confirmed exists, such as the porting guide of a new GCC.
- List every other major or minor change of this comparison inside `<details>` in case-insensitive alphabetical order,
  without repeating a notable tool.
  Leave out patch-only changes, versions that are not releases, and packages without a version.
- Write the versions as major and minor only, and the tool names as their projects write them (`CMake`, `Ruff`).
  Keep the blank lines around the list inside `<details>`, without which GitHub does not render it as a list.

Write the new body to a file and show it to the user.
Only after the user approves it, read the body again; if it differs from the copy, rebuild the draft and ask again.
Then apply it and confirm that the published body matches the file:

```sh
gh release edit <tag> --notes-file <file>
gh release view <tag> --json body --jq .body
```

Release immutability locks only the tag and the assets, so the notes stay editable after the release is published.
