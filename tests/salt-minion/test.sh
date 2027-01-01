#!/usr/bin/env bash
# shellcheck disable=SC2016

echo "🧪 Running salt-minion tests ..."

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

# It starts with "minions", like the directories with the keys accepted by the master
export SALT_MINION_ID=minions.test.builtin
KEYS_DIR="${SCRIPT_PATH}/keys"
SECRETS_DIR="${SCRIPT_PATH}/secrets"

# Run test instance
echo "==> Starting docker-salt-master (${PLATFORM}) with salt-minion enabled ..."
start_container_and_wait \
  --env SALT_MINION_ENABLED=True \
  --env SALT_MINION_ID || error "container started"
ok "container started"

# Test salt-minion is running inside the container
echo "==> Test salt-minion is running inside the container ..."
docker-exec bash -c 'test -n "$(ps aux | grep salt-minion | grep -v grep)"' || error "salt-minion is not running inside the container"
ok "salt-minion is running inside the container"

wait_for_minion "${SALT_MINION_ID}" || error "salt-minion ready"
ok "salt-minion ready"

# Where the container has IPv6, a minion whose master is "localhost" starts with ::1, where the master does not listen.
# Salt logs the switch from ::1 to 127.0.0.1 at INFO after its authentication attempts time out.
echo "==> Test salt-minion connects to the address where the master listens ..."
MINION_LOG="$(docker-exec cat /home/salt/data/logs/salt/minion)" || error "unable to read the salt-minion log"
[[ ${MINION_LOG} == *"Minion is ready to receive requests!"* ]] || error "missing salt-minion startup log"
[[ ${MINION_LOG} != *"Master ip address changed"* ]] || error "salt-minion changed its master address"
ok "salt-minion connects to the master at its first address"

# Test salt-minion version
echo "==> Test salt-minion version with test.version ..."
TEST_VERSION_OUTPUT="$(salt --out=json "${SALT_MINION_ID}" test.version || error "salt-minion test.version")"
MINION_VERSION="$(echo -n "${TEST_VERSION_OUTPUT}" | jq -rM --arg mID "${SALT_MINION_ID}" '.[$mID]')"
check_salt_version "${MINION_VERSION}" "${SALT_VERSION}" "salt-minion version"

# Stop container
echo "==> Stopping previous container ..."
cleanup || error "Unable to stop previour container"

# Test salt-minion test.ping with master signed keys
echo "==> Starting docker-salt-master (${PLATFORM}) with salt-minion enabled and master signed keys ..."
mkdir -p "${KEYS_DIR}"
# Lowercase, as Docker Compose passes an unquoted `True`. It needs new keys: with the ones from a previous run,
# the minion already trusts the master and does not verify its signature.
start_container_and_wait \
  --env SALT_MINION_ENABLED=True \
  --env SALT_MINION_ID \
  --env SALT_MASTER_SIGN_PUBKEY=true \
  --env SALT_MASTER_USE_PUBKEY_SIGNATURE=True \
  --volume "${KEYS_DIR}":/home/salt/data/keys || error "container started"
ok "container started"

# Test that minion keys are inside the expected directory
echo "==> Checking keys directory ..."
[[ -d "${KEYS_DIR}/${SALT_MINION_ID}" ]] || error "keys directory"
ok "keys directory"

# Test salt-minion test.ping
echo "==> Test salt-minion test.ping ..."
wait_for_minion "${SALT_MINION_ID}" || error "salt-minion ready with signed keys"
salt "${SALT_MINION_ID}" test.ping || error "salt-minion test.ping"
ok "salt-minion test.ping"

# Stop container
echo "==> Stopping previous container ..."
cleanup || error "Unable to stop previour container"

# Test salt-minion with custom configuration
echo "==> Creating salt-minion configuration file ..."
EXPECTED_PYENV_ROOT_PATH=/usr/local/pyenv-cdalvaro
MINION_CONFIG_DIR="${SCRIPT_PATH}/minion_config"
mkdir -p "${MINION_CONFIG_DIR}"
cat >"${MINION_CONFIG_DIR}/pyenv.conf" <<EOF
pyenv.root: ${EXPECTED_PYENV_ROOT_PATH}
EOF
ok "salt-minion pyenv config file created"

# Test salt-minion pyenv config with custom configuration
echo "==> Starting docker-salt-master (${PLATFORM}) with custom salt-minion configuration ..."
start_container_and_wait \
  --env SALT_MINION_ENABLED=True \
  --env SALT_MINION_ID \
  --env SALT_MASTER_SIGN_PUBKEY=True \
  --volume "${KEYS_DIR}":/home/salt/data/keys \
  --volume "${MINION_CONFIG_DIR}:/home/salt/data/minion_config" || error "container started"
ok "container started"

# Test the minion is responding
echo "==> Test salt-minion is responding when reusing previous keys ..."
wait_for_minion "${SALT_MINION_ID}" || error "salt-minion ready with previous keys"
salt "${SALT_MINION_ID}" test.ping || error "salt-minion test.ping with previous keys"
ok "salt-minion test.ping with previous keys"
check_equal "$(docker-exec stat -c %a "/home/salt/data/keys/${SALT_MINION_ID}/minion.pem")" 400 "salt-minion private key mode"

# Test the configuration is loaded properly
echo "==> Test salt-minion pyenv configuration ..."
TEST_PYENV_OUTPUT="$(salt --out=json "${SALT_MINION_ID}" config.get 'pyenv.root' || error "salt-minion config.get pyenv.root")"
PYENV_ROOT_PATH="$(echo -n "${TEST_PYENV_OUTPUT}" | jq -rM --arg mID "${SALT_MINION_ID}" '.[$mID]')"
check_equal "${PYENV_ROOT_PATH}" "${EXPECTED_PYENV_ROOT_PATH}" "salt-minion pyenv configuration"

# Stop container
echo "==> Stopping previous container ..."
cleanup || error "Unable to stop previour container"

# Test salt-minion with keys provided via secrets.
# The secret is only readable by root, and the keys directory is not mounted (as recommended in the README).
echo "==> Starting docker-salt-master (${PLATFORM}) with SALT_MINION_KEY_FILE ..."
sudo rm -rf "${SECRETS_DIR}"
mkdir -p "${SECRETS_DIR}"
sudo install -o root -g root -m 400 "${KEYS_DIR}/${SALT_MINION_ID}"/minion.{pem,pub} "${SECRETS_DIR}/"
start_container_and_wait \
  --env SALT_MINION_ENABLED=True \
  --env SALT_MINION_ID \
  --env SALT_MINION_KEY_FILE=/run/secrets/minion \
  --volume "${SECRETS_DIR}":/run/secrets:ro || error "container started"
ok "container started"

echo "==> Test salt-minion uses the provided keys ..."
docker-exec cmp /run/secrets/minion.pem "/home/salt/data/keys/${SALT_MINION_ID}/minion.pem" || error "salt-minion keys match the secret"
ok "salt-minion keys match the secret"
wait_for_minion "${SALT_MINION_ID}" || error "salt-minion ready with keys from secrets"
salt "${SALT_MINION_ID}" test.ping || error "salt-minion test.ping with keys from secrets"
ok "salt-minion test.ping with keys from secrets"

sudo rm -rf "${SECRETS_DIR}"

echo "==> Stopping previous container ..."
cleanup || error "Unable to stop previour container"

# Ids that are the name of a file or a directory that the master keeps in the keys directory.
# The container must exit with them. It has the name that cleanup removes, in case it keeps running.
echo "==> Checking the reserved ids are rejected ..."
for reserved_id in minions ssh generated master.pem master_sign.pub master_pubkey_signature; do
  status=0
  output="$(timeout 60 docker run --rm --name "${CONTAINER_NAME}" --platform "${PLATFORM}" \
    --env SALT_MINION_ENABLED=True --env SALT_MINION_ID="${reserved_id}" "${IMAGE_NAME}" 2>&1)" || status=$?
  echo "${output}" | tail -n 1
  [[ ${status} -eq 1 ]] || error "the id '${reserved_id}' is rejected (exit code: ${status})"
  grep -q "Invalid SALT_MINION_ID '${reserved_id}': this name is reserved" <<<"${output}" ||
    error "the id '${reserved_id}' is rejected with its error message"
  ok "the id '${reserved_id}' is rejected"
done
