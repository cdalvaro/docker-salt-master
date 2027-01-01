#!/usr/bin/env bash
# shellcheck disable=SC2016

echo "🧪 Running basic tests ..."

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

# Log file from a previous run, with the mode set by older images
mkdir -p "${LOGS_DIR}/salt"
install -m 755 /dev/null "${LOGS_DIR}/salt/master.1"

# Read-only volume with a file that belongs to the default uid of the salt user
ROOTS_DIR="${SCRIPT_PATH}/roots"
mkdir -p "${ROOTS_DIR}"
touch "${ROOTS_DIR}/foo.txt"
sudo chown 1000:1000 "${ROOTS_DIR}/foo.txt"

# Formulas with names that must be escaped or ignored in the master configuration
FORMULAS_DIR="${SCRIPT_PATH}/3pfs"
mkdir -p "${FORMULAS_DIR}/b-formula" "${FORMULAS_DIR}/a: 'formula' #1" "${FORMULAS_DIR}/c"$'\n'"auto_accept: True"

# Run test instance
echo "==> Starting docker-salt-master (${PLATFORM}) ..."
start_container_and_wait \
  --volume "${ROOTS_DIR}":/home/salt/data/srv:ro \
  --volume "${FORMULAS_DIR}":/home/salt/data/3pfs:ro ||
  error "container started"
ok "container started"

echo "==> Checking salt-master configuration placeholders ..."
# grep exits with 1 when there are no matches and with >1 on errors (including docker exec failures)
status=0
docker-exec grep -n '{{' /etc/salt/master || status=$?
[[ ${status} -eq 0 ]] && error "unrendered placeholders in /etc/salt/master"
[[ ${status} -eq 1 ]] || error "unable to check /etc/salt/master (exit code ${status})"
ok "no unrendered placeholders in /etc/salt/master"

echo "==> Checking salt-minion configuration placeholders ..."
status=0
docker-exec grep -n '{{' /etc/salt/minion || status=$?
[[ ${status} -eq 0 ]] && error "unrendered placeholders in /etc/salt/minion"
[[ ${status} -eq 1 ]] || error "unable to check /etc/salt/minion (exit code ${status})"
ok "no unrendered placeholders in /etc/salt/minion"

echo "==> Checking 3rd-party formulas ..."
MASTER_FORMULAS="$(docker-exec /opt/saltstack/salt/bin/python3 -c '
import salt.config
opts = salt.config.master_config("/etc/salt/master")
print("auto_accept:", opts["auto_accept"])
print(*opts["file_roots"]["base"][1:], sep="\n")
')"
EXPECTED_FORMULAS="auto_accept: False
/home/salt/data/3pfs/a: 'formula' #1
/home/salt/data/3pfs/b-formula"
check_equal "${MASTER_FORMULAS}" "${EXPECTED_FORMULAS}" "3rd-party formulas in the master configuration"

# Check salt versions
EXPECTED_VERSION="${SALT_VERSION}"

echo "==> Checking salt-master version ..."
output=$(docker-exec salt-master --versions)
echo "${output}"

CURRENT_MASTER_VERSION="$(echo -n "${output}" | grep -Ei 'salt: ([^\s]+)' | awk '{print $2}')"
check_salt_version "${CURRENT_MASTER_VERSION}" "${EXPECTED_VERSION}" "salt-master version"

echo "==> Checking salt-minion version ..."
output=$(docker-exec salt-minion --versions)
echo "${output}"

CURRENT_MINION_VERSION="$(echo -n "${output}" | grep -Ei 'salt: ([^\s]+)' | awk '{print $2}')"
check_salt_version "${CURRENT_MINION_VERSION}" "${EXPECTED_VERSION}" "salt-minion version"

echo "==> Checking salt-minion service ..."
docker-exec bash -c 'test -z "$(ps aux | grep salt-minion | grep -v grep)"' || error "salt-minion is running inside the container by default"
ok "salt-minion is not running inside the container"

echo "==> Checking salt-exporter service ..."
docker-exec bash -c 'test -z "$(ps aux | grep salt-exporter | grep -v grep)"' || error "salt-exporter is running inside the container by default"
ok "salt-exporter is not running inside the container"

# Test minion connection
setup_and_start_salt_minion || error "salt-minion started"
ok "salt-minion started"

salt "${TEST_MINION_ID}" test.ping || error "${TEST_MINION_ID} ping"
ok "${TEST_MINION_ID} ping"

echo "==> Checking salt user permissions ..."

# Test salt home permissions
docker-exec bash -c 'test $(stat -c "%U:%G" "${SALT_HOME}") = "${SALT_USER}:${SALT_USER}"' || error "salt home permissions"
ok "salt home permissions"

# The files that the image creates in the home directory. usermod does not change their owner with a custom PUID.
HOME_FILES_OWNERS="$(docker-exec bash -c 'for f in /etc/skel/.[!.]*; do stat -c "%U:%G" "${SALT_HOME}/${f##*/}"; done | sort -u')"
check_equal "${HOME_FILES_OWNERS}" "salt:salt" "salt home files owner"

# Test salt PUID and PGID
EXPECTED_PUID="$(id -u)"
EXPECTED_PGID="$(id -g)"
CURRENT_PUID="$(docker-exec bash -c 'id -u salt')"
CURRENT_PGID="$(docker-exec bash -c 'id -g salt')"
check_equal "${CURRENT_PUID}" "${EXPECTED_PUID}" "salt user id"
check_equal "${CURRENT_PGID}" "${EXPECTED_PGID}" "salt group id"

echo "==> Checking log files permissions ..."
check_equal "$(stat -c %a "${LOGS_DIR}/salt/master.1")" 640 "existing log file mode"
check_equal "$(stat -c %a "${LOGS_DIR}/salt/master")" 640 "new log file mode"

echo "==> Checking there is not ubuntu user/group ..."
docker-exec bash -c 'getent passwd ubuntu >/dev/null 2>&1' && error "ubuntu user is present inside the container"
ok "There is not ubuntu user inside the container"

docker-exec bash -c 'getent group ubuntu >/dev/null 2>&1' && error "ubuntu group is present inside the container"
ok "There is not ubuntu group inside the container"
