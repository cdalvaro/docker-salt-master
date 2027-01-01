#!/usr/bin/env bash

echo "🧪 Running gitfs tests ..."

# https://stackoverflow.com/a/4774063/3398062
# shellcheck disable=SC2164
SCRIPT_PATH="$(
  cd -- "$(dirname "$0")" >/dev/null 2>&1
  pwd -P
)"

COMMON_FILE="${SCRIPT_PATH}/../lib/common.sh"
# shellcheck source=tests/lib/common.sh
source "${COMMON_FILE}"
trap cleanup EXIT

export GITFS_KEYS_DIR=${GITFS_KEYS_DIR:-tests/gitfs/data/keys/gitfs}

# Git does not keep the permissions that ssh requires for a private key,
# so the keys of the repository are copied with the right ones
if [[ ! -f "${GITFS_KEYS_DIR}/gitfs_ssh" && ! -f "${GITFS_KEYS_DIR}/gitfs_ssh.pub" ]]; then
  echo "==> Copying gitfs keys to ${GITFS_KEYS_DIR} ..."
  mkdir -p "${GITFS_KEYS_DIR}"
  cp "${SCRIPT_PATH}/ssh/gitfs_ed25519" "${GITFS_KEYS_DIR}/gitfs_ssh"
  chmod 600 "${GITFS_KEYS_DIR}/gitfs_ssh"
  cp "${SCRIPT_PATH}/ssh/gitfs_ed25519.pub" "${GITFS_KEYS_DIR}/gitfs_ssh.pub"
  chmod 644 "${GITFS_KEYS_DIR}/gitfs_ssh.pub"
fi

# Check gitfs keys are present
echo "==> Checking gitfs keys are present ..."
if [[ ! -f "${GITFS_KEYS_DIR}/gitfs_ssh" || ! -f "${GITFS_KEYS_DIR}/gitfs_ssh.pub" ]]; then
  error "gitfs keys not found at ${GITFS_KEYS_DIR}"
fi
ok "gitfs keys"

# Run test instance
echo "==> Starting docker-salt-master (${PLATFORM}) with ed25519 ssh key ..."
start_container_and_wait \
  --volume "$(pwd)/tests/gitfs/roots":/home/salt/data/srv:ro \
  --volume "$(pwd)/${GITFS_KEYS_DIR%%/gitfs}":/home/salt/data/keys ||
  error "container started"
ok "container started"

# Check pygit2 is installed
output=$(docker-exec salt-master --versions)

# shellcheck disable=SC2016
CURRENT_VERSION="$(echo -n "${output}" | grep -Ei 'pygit2: ([^\s]+)' | awk '{print $2}')"
EXPECTED_VERSION="1.20.1"
check_equal "${CURRENT_VERSION%%-*}" "${EXPECTED_VERSION%%-*}" "pygit2 version"

# Update repositories
echo "==> Updating gitfs repositories ..."
salt-run cache.clear_git_lock gitfs type=update
UPDATE_REPOS="$(salt-run fileserver.update)"
echo "${UPDATE_REPOS}" | grep -qi true || error "update gitfs"
ok "update gitfs"

# Update git pillar
echo "==> Updating git pillar repositories ..."
salt-run git_pillar.update
ok "update git_pillar"

# Check gitfs files
echo "==> Checking gitfs files ..."
FILE_LIST=$(salt-run fileserver.file_list)
echo "${FILE_LIST}"
[[ "${FILE_LIST}" == *test.txt* ]] || error "gitfs files"
ok "gitfs files"

# Test minion connection
setup_and_start_salt_minion || error "salt-minion started"
ok "salt-minion started"

# Test pillar
echo "==> Checking gitfs pillar docker-salt-master-test:email content from minion ..."
STATE_OUTPUT="$(salt --out=json --static "${TEST_MINION_ID}" state.apply check_pillar || error "Unable to apply state 'check_pillar'")"
echo "${STATE_OUTPUT}"
PILLAR_CHECK_RESULT="$(echo -n "${STATE_OUTPUT}" | jq -rM --arg mID "${TEST_MINION_ID}" '.[$mID] | to_entries[0].value.result')"
check_equal "${PILLAR_CHECK_RESULT}" 'true' "Check gitfs pillar 'docker-salt-master-test:email'"

# Test gitfs deploy
echo "==> Checking gitfs top.sls (state.apply) ..."
salt "${TEST_MINION_ID}" state.apply
[[ -f /tmp/my_file.txt ]] || error "Check gitfs top.sls applied"
ok "Check gitfs top.sls applied"
