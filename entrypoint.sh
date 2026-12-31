#!/bin/bash

set -e
set -o pipefail

FUNCTIONS_FILE="${SALT_RUNTIME_DIR}/functions.sh"
# shellcheck source=assets/runtime/functions.sh
source "${FUNCTIONS_FILE}"

[[ "${DEBUG,,}" == true ]] && set -o xtrace

case "${1}" in
  app:start|app:gen-signed-keys)

    # Keys can also be generated from a running container, which is already initialized
    [[ "${1}" == app:gen-signed-keys && -S /var/run/supervisor.sock ]] || initialize_system

    case "${1}" in
      app:start)
        salt-master --versions

        log_info "Starting supervisord ..."
        exec /usr/bin/supervisord -nc /etc/supervisor/supervisord.conf
        ;;
      app:gen-signed-keys)
        shift 1
        if [[ -n "${1}" && ! "${1}" =~ ^[A-Za-z0-9_-][A-Za-z0-9._-]*$ ]]; then
          log_error "Invalid key name: '${1}'. It must be a name, not a path."
          exit 1
        fi
        if [[ -n "${1}" && -e "${SALT_KEYS_DIR}/generated/${1}" ]]; then
          log_error "'${SALT_KEYS_DIR}/generated/${1}' already exists"
          exit 1
        fi
        new_keys_dir="$(gen_signed_keys "${1:+${SALT_KEYS_DIR}/generated/${1}}")"
        log_info "Generated keys are available inside the keys directory at: ${new_keys_dir##"${SALT_KEYS_DIR}"/}"
        ;;
      *)
        log_error "Unknown command: ${1}"
        exit 1
        ;;
    esac
    ;;
  app:restart)
    shift 1
    case "${1}" in
      salt-master|salt-api)
        log_info "Restarting ${1} service ..."
        exec supervisorctl restart "${1}"
        ;;
      *)
        log_error "Unable to restart ${1} service. Service is unknown"
        exit 1
        ;;
    esac
    ;;
  app:reload-3rd-formulas)
    configure_salt_formulas
    exec "$0" app:restart salt-master
    ;;
  app:help)
    echo "Available options:"
    echo "  app:start                         - Start configured services. (default)"
    echo "  app:restart                       - Restart the specified service on a running container. Choices: salt-master, salt-api"
    echo "  app:reload-3rd-formulas           - Update master.yml with available 3rd-formulas and restart salt-master service"
    echo "  app:gen-signed-keys <key_name>    - Create a master_sign key pair and its signature inside ${SALT_KEYS_DIR}/generated/"
    echo "  app:help                          - Displays this help."
    echo "  [command]                         - Execute the specified command, eg. bash."
    ;;
  *)
    exec "$@"
    ;;
esac
