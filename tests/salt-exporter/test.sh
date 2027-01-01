#!/usr/bin/env bash

echo "🧪 Running salt-exporter tests ..."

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

export SALT_MINION_ID=test.builtin.minion
SALT_EXPORTER_CONFIG_DIR="${SCRIPT_PATH}/salt-exporter"
SUPERVISORCTL=(supervisorctl -c /etc/supervisor/supervisord.conf)

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  check_salt_exporter_running
#   DESCRIPTION:  Check that supervisord reports salt-exporter as RUNNING.
#----------------------------------------------------------------------------------------------------------------------
function check_salt_exporter_running() {
  local status
  # supervisord reports STARTING until salt-exporter has been running for some seconds (startsecs)
  for _ in {1..20}; do
    status="$(docker-exec "${SUPERVISORCTL[@]}" status salt-exporter || true)"
    [[ "${status}" == *STARTING* ]] || break
    sleep 1
  done
  echo "${status}"
  if grep -q 'RUNNING' <<<"${status}"; then
    ok "salt-exporter is running"
  else
    error "salt-exporter is not running"
  fi
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  wait_for_metric
#   DESCRIPTION:  Wait until the metrics endpoint exposes a line matching the given regex.
#     ARGUMENTS:  $1 -> Metrics URL. $2 -> Extended regex. $3 -> Assertion message. $4 -> Timeout in seconds (default: 30).
#----------------------------------------------------------------------------------------------------------------------
function wait_for_metric() {
  local url="$1"
  local regex="$2"
  local message="$3"
  local timeout_seconds="${4:-30}"
  local elapsed_seconds=0
  local metrics=

  while [[ ${elapsed_seconds} -lt ${timeout_seconds} ]]; do
    metrics="$(curl -fsS "${url}" 2>/dev/null || true)"
    if grep -qE -- "${regex}" <<<"${metrics}"; then
      ok "${message}"
      return 0
    fi
    sleep 2
    ((elapsed_seconds += 2))
  done

  echo "${metrics}" | grep '^salt_' >&2 || true
  error "${message} (expected a metric matching: '${regex}')"
}

# Run test instance with salt-exporter and the built-in salt-minion
echo "==> Starting docker-salt-master (${PLATFORM}) with salt-exporter enabled ..."
start_container_and_wait \
  --publish 2112:2112 \
  --env SALT_EXPORTER_ENABLED=True \
  --env SALT_MINION_ENABLED=True \
  --env SALT_MINION_ID \
  --volume "${SCRIPT_PATH}/roots":/home/salt/data/srv:ro || error "container started"
ok "container started"

# Test salt-exporter is running inside the container
echo "==> Test salt-exporter is running inside the container ..."
check_salt_exporter_running

# Test the metrics endpoint
echo "==> Test salt-exporter metrics endpoint ..."
wait_for_port 2112 || error "salt-exporter is listening"
curl -fsS -o /dev/null http://localhost:2112/metrics || error "salt-exporter metrics endpoint"
ok "salt-exporter metrics endpoint"

# Test salt-exporter reads the keys directory (pki-dir)
wait_for_minion "${SALT_MINION_ID}" || error "salt-minion ready"
ok "salt-minion ready"
wait_for_metric http://localhost:2112/metrics '^salt_health_minions_total 1$' "salt-exporter reads accepted minions from the keys directory"

# Test salt-exporter reads the salt-master event bus (ipc-file)
echo "==> Test salt-exporter collects job events ..."
# salt-exporter connects to the event bus once salt-master has created it, and it does not see the previous events.
# The job is sent again until salt-exporter collects it.
for _ in {1..15}; do
  salt "${SALT_MINION_ID}" test.ping || error "salt-minion test.ping"
  METRICS="$(curl -fsS http://localhost:2112/metrics 2>/dev/null || true)"
  if grep -qE '^salt_new_job_total\{function="test.ping"' <<<"${METRICS}"; then
    break
  fi
  sleep 2
done
wait_for_metric http://localhost:2112/metrics '^salt_new_job_total\{function="test.ping"' "salt-exporter collects new jobs"
wait_for_metric http://localhost:2112/metrics "^salt_responses_total\{minion=\"${SALT_MINION_ID}\",success=\"true\"\}" "salt-exporter collects minion responses"

# Test salt-exporter parses highstate results
echo "==> Test salt-exporter collects highstate results ..."
salt "${SALT_MINION_ID}" state.highstate || error "salt-minion state.highstate"
wait_for_metric http://localhost:2112/metrics "^salt_function_status\{function=\"state.highstate\",minion=\"${SALT_MINION_ID}\",state=\"highstate\"\} 1$" "salt-exporter collects highstate results"

# Stop container
echo "==> Stopping previous container ..."
cleanup || error "Unable to stop previous container"

# Test salt-exporter with custom configuration
echo "==> Creating salt-exporter configuration file ..."
mkdir -p "${SALT_EXPORTER_CONFIG_DIR}"
cat >"${SALT_EXPORTER_CONFIG_DIR}/config.yml" <<EOF
listen-port: 2113
EOF
ok "salt-exporter config file created"

echo "==> Starting docker-salt-master (${PLATFORM}) with custom salt-exporter configuration ..."
start_container_and_wait \
  --publish 2113:2113 \
  --env SALT_EXPORTER_ENABLED=True \
  --env SALT_EXPORTER_LOG_LEVEL=info \
  --volume "${SALT_EXPORTER_CONFIG_DIR}":/home/salt/data/salt-exporter:ro || error "container started"
ok "container started"

echo "==> Test salt-exporter is running with custom configuration ..."
check_salt_exporter_running

# Test the port defined in config.yml
echo "==> Test salt-exporter metrics endpoint on the configured port ..."
wait_for_port 2113 || error "salt-exporter is listening on port 2113"
curl -fsS -o /dev/null http://localhost:2113/metrics || error "salt-exporter metrics endpoint on port 2113"
ok "salt-exporter metrics endpoint on port 2113"

# Test SALT_EXPORTER_LOG_LEVEL: info messages are only logged with level info or lower
echo "==> Test salt-exporter log level ..."
SALT_EXPORTER_LOG="$(docker-exec bash -c 'cat "${SALT_LOGS_DIR}/supervisor/salt-exporter.log"' || true)"
if grep -qF 'exposing metrics on :2113/metrics' <<<"${SALT_EXPORTER_LOG}"; then
  ok "salt-exporter log level"
else
  echo "${SALT_EXPORTER_LOG}" >&2
  error "salt-exporter log level (expected log to contain: 'exposing metrics on :2113/metrics')"
fi
