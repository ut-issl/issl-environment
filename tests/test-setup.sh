#!/usr/bin/env bash
set -Eeuo pipefail

common_dir="${COMMON_DIR:-$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.." && pwd)}"

source "${common_dir}/tests/lib.sh"

work_dir="$(mktemp -d)"
trap 'rm -rf "${work_dir}"' EXIT

remote_dir="${work_dir}/remote"
install_dir="${work_dir}/install"
applied_path="${work_dir}/applied"
output_path="${work_dir}/output"

export HOME="${work_dir}/home"
export GIT_CONFIG_GLOBAL="${common_dir}/home-modules/git/gitconfig"
export GIT_CONFIG_NOSYSTEM=1
export GIT_AUTHOR_NAME='ISSL Test User'
export GIT_AUTHOR_EMAIL='issl-test@example.com'
export GIT_COMMITTER_NAME="${GIT_AUTHOR_NAME}"
export GIT_COMMITTER_EMAIL="${GIT_AUTHOR_EMAIL}"

# Commit an apply.sh that records the given version.
create_commit() {
  local version="$1"

  printf 'echo %s > "%s"\n' "${version}" "${applied_path}" > "${remote_dir}/scripts/apply.sh"
  git -C "${remote_dir}" add scripts/apply.sh
  git -C "${remote_dir}" commit --quiet --message="${version}"
}

create_release() {
  create_commit "$1"
  git -C "${remote_dir}" tag "$1"
}

# Create a remote with two releases, and a setup.sh that runs without Nix or host changes.
prepare_fixtures() {
  mkdir -p "${HOME}" "${work_dir}/bin" "${work_dir}/entry" "${remote_dir}/scripts"
  git init --quiet --initial-branch=main "${remote_dir}"
  create_release v1
  create_release v2

  cp "${common_dir}/scripts/setup.sh" "${work_dir}/entry/setup.sh"
  echo 'bootstrap_host() { :; }' > "${work_dir}/entry/bootstrap-host.sh"

  cat > "${work_dir}/bin/nix" << 'EOF'
#!/usr/bin/env bash
while [[ $1 != '--command' ]]; do
  shift
done
shift
exec "$@"
EOF
  chmod +x "${work_dir}/bin/nix"
}

run_setup() {
  PATH="${work_dir}/bin:${PATH}" \
    INSTALL_DIR="${install_dir}" \
    REPO_URL="file://${remote_dir}" \
    REPO_REF="$1" \
    bash "${work_dir}/entry/setup.sh" > "${output_path}" 2>&1
}

assert_setup_applies() {
  rm -f "${applied_path}"
  run_setup "$1" || {
    cat "${output_path}" >&2
    return 1
  }
  assert_equal "$(cat "${applied_path}" || true)" "$2" || return 1
}

assert_setup_refuses() {
  rm -f "${applied_path}"
  if run_setup v2; then
    echo '  setup unexpectedly succeeded' >&2
    return 1
  fi
  grep -Fq "$1" "${output_path}" || {
    cat "${output_path}" >&2
    return 1
  }
  assert_not_exists "${applied_path}" || return 1
}

test_setup_switches_between_releases() {
  rm -rf "${install_dir}"
  assert_setup_applies v1 v1
  assert_setup_applies v1 v1
  assert_setup_applies v2 v2
  assert_setup_applies v2 v2
  assert_setup_applies v1 v1
}

test_setup_follows_a_branch() {
  rm -rf "${install_dir}"
  assert_setup_applies v1 v1
  create_commit main-1
  assert_setup_applies main main-1
  assert_setup_applies main main-1
  git -C "${remote_dir}" reset --quiet --hard v1
  create_commit main-2
  assert_setup_applies main main-2
  assert_setup_applies main main-2
  assert_setup_applies v2 v2
}

test_setup_updates_a_clone_despite_a_default_remote_name() {
  rm -rf "${install_dir}"
  GIT_CONFIG_COUNT=1 GIT_CONFIG_KEY_0='clone.defaultRemoteName' GIT_CONFIG_VALUE_0='upstream' \
    assert_setup_applies v1 v1
  assert_setup_applies v2 v2
}

test_setup_keeps_ignored_files() {
  rm -rf "${install_dir}"
  assert_setup_applies v1 v1
  echo 'new-file' >> "${install_dir}/.git/info/exclude"
  echo 'local' > "${install_dir}/new-file"

  git -C "${remote_dir}" switch --create=tracks-new-file --quiet v2
  echo 'remote' > "${remote_dir}/new-file"
  git -C "${remote_dir}" add new-file
  git -C "${remote_dir}" commit --quiet --message='track new-file'
  git -C "${remote_dir}" switch --quiet main

  rm -f "${applied_path}"
  if run_setup tracks-new-file; then
    echo '  setup unexpectedly succeeded' >&2
    return 1
  fi
  assert_equal "$(cat "${install_dir}/new-file" || true)" 'local'
  assert_not_exists "${applied_path}"
}

test_setup_keeps_uncommitted_changes() {
  rm -rf "${install_dir}"
  assert_setup_applies v1 v1
  echo 'local' > "${install_dir}/local-file"
  assert_setup_refuses 'It has uncommitted changes.'
  assert_file "${install_dir}/local-file"
}

test_setup_keeps_local_commits() {
  local commit=''

  rm -rf "${install_dir}"
  assert_setup_applies v1 v1
  git -C "${install_dir}" commit --quiet --message='local' --allow-empty
  commit="$(git -C "${install_dir}" rev-parse HEAD)"
  assert_setup_refuses 'It has local commits.'
  assert_equal "$(git -C "${install_dir}" rev-parse HEAD || true)" "${commit}"
}

test_setup_refuses_an_unrelated_destination() {
  rm -rf "${install_dir}"
  mkdir "${install_dir}"
  assert_setup_refuses 'It is not a Git repository.'

  rm -rf "${install_dir}"
  assert_setup_applies v1 v1
  git -C "${install_dir}" remote set-url origin 'https://user:token@example.com/other.git'
  assert_setup_refuses "Its origin is not file://${remote_dir}."
  assert_equal "$(grep -F 'token' "${output_path}" || true)" ''
}

main() {
  prepare_fixtures

  run_test test_setup_switches_between_releases
  run_test test_setup_follows_a_branch
  run_test test_setup_updates_a_clone_despite_a_default_remote_name
  run_test test_setup_keeps_ignored_files
  run_test test_setup_keeps_uncommitted_changes
  run_test test_setup_keeps_local_commits
  run_test test_setup_refuses_an_unrelated_destination
}

main "$@"
