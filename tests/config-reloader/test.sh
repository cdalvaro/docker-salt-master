#!/usr/bin/env bash

echo "🧪 Running config-reloader tests ..."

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

# Run test instance
echo "==> Starting docker-salt-master (${PLATFORM:?}) ..."
start_container_and_wait \
  --env SALT_RESTART_MASTER_ON_CONFIG_CHANGE=True ||
  error "container started"
ok "container started"

# Get initial configuration values
echo "==> Checking initial configuration values ..."
FILE_BUFFER_SIZE="$(salt-run config.get file_buffer_size)"
YAML_UTF8="$(salt-run config.get yaml_utf8)"

FILE_BUFFER_SIZE_EXPECTED=1048576
YAML_UTF8_EXPECTED=

check_equal "${FILE_BUFFER_SIZE}" "${FILE_BUFFER_SIZE_EXPECTED}" "file_buffer_size"
check_equal "${YAML_UTF8}" "${YAML_UTF8_EXPECTED}" "yaml_utf8"

# Update fileserver config
echo "==> Updating file_buffer_size config ..."
FILE_BUFFER_SIZE_EXPECTED=2097152
sed -i "s/file_buffer_size:.*/file_buffer_size: ${FILE_BUFFER_SIZE_EXPECTED}/" "${SCRIPT_PATH}/config/fileserver.conf"
sleep 30 # Wait for the config to be reloaded

FILE_BUFFER_SIZE="$(salt-run config.get file_buffer_size)"
check_equal "${FILE_BUFFER_SIZE}" "${FILE_BUFFER_SIZE_EXPECTED}" "file_buffer_size"

NUMBER_OF_CONFIG_RELOADS="$(grep -c "Configuration reloaded." "${LOGS_DIR:?}/supervisor/config-reloader.log")"
check_equal "${NUMBER_OF_CONFIG_RELOADS}" "1" "config-reloader properly executed"

# Create yaml_utf8 config
echo "==> Creating yaml_utf8 config ..."
YAML_UTF8_EXPECTED=True
cat >"${SCRIPT_PATH}/config/yaml_utf8.conf" <<EOF
# Enable extra routines for YAML renderer used states containing UTF characters.
yaml_utf8: ${YAML_UTF8_EXPECTED}
EOF
sleep 30 # Wait for the config to be reloaded

YAML_UTF8="$(salt-run config.get yaml_utf8)"
check_equal "${YAML_UTF8}" "${YAML_UTF8_EXPECTED}" "yaml_utf8"

NUMBER_OF_CONFIG_RELOADS="$(grep -c "Configuration reloaded." "${LOGS_DIR}/supervisor/config-reloader.log")"
check_equal "${NUMBER_OF_CONFIG_RELOADS}" "2" "config-reloader properly executed"

# Configuration directory behind a symlink that is atomically replaced, as git-sync or Kubernetes ConfigMaps do.
# inotify keeps watching the previous directory, so only the periodic check can notice the change.
echo "==> Restarting docker-salt-master with SALT_CONFS_DIR behind a symlink ..."
cleanup || error "previous container stopped"

SYNC_DIR="${SCRIPT_PATH}/sync"
rm -rf "${SYNC_DIR:?}"
mkdir -p "${SYNC_DIR}/rev1" "${SYNC_DIR}/rev2" "${SYNC_DIR}/rev3"
echo "file_buffer_size: 1048576" >"${SYNC_DIR}/rev1/fileserver.conf"
cp "${SYNC_DIR}/rev1/fileserver.conf" "${SYNC_DIR}/rev2/"
echo "file_buffer_size: 4194304" >"${SYNC_DIR}/rev3/fileserver.conf"
ln -s rev1 "${SYNC_DIR}/current"

function swap_config_dir() {
  ln -sfn "$1" "${SYNC_DIR}/.current" && mv -T "${SYNC_DIR}/.current" "${SYNC_DIR}/current"
}

function count_reloads() {
  grep -c "Configuration reloaded." "${LOGS_DIR}/supervisor/config-reloader.log"
}

start_container_and_wait \
  --env SALT_RESTART_MASTER_ON_CONFIG_CHANGE=True \
  --env SALT_CONFS_DIR=/home/salt/data/sync/current \
  --volume "${SYNC_DIR}":/home/salt/data/sync:ro ||
  error "container started"
ok "container started"
RELOADS_BEFORE="$(count_reloads)"

echo "==> Replacing the config directory with an identical copy ..."
swap_config_dir rev2
sleep 40 # Longer than the 30 seconds between periodic checks
check_equal "$(count_reloads)" "${RELOADS_BEFORE}" "salt-master not restarted when the config content is the same"

echo "==> Replacing the config directory with a changed copy ..."
swap_config_dir rev3
for _ in $(seq 1 18); do
  [[ "$(count_reloads)" -gt "${RELOADS_BEFORE}" ]] && break
  sleep 5
done
check_equal "$(count_reloads)" "$((RELOADS_BEFORE + 1))" "config-reloader detected the replaced config directory"
