#!/usr/bin/env bash

set -o errexit
set -o pipefail

ENV_DEFAULTS_FILE="${SALT_RUNTIME_DIR}/env-defaults.sh"
# shellcheck source=assets/runtime/env-defaults.sh
source "${ENV_DEFAULTS_FILE}"

# cdalvaro managed block string
SELF_MANAGED_BLOCK_STRING="## cdalvaro managed block"

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  exec_as_salt
#   DESCRIPTION:  Execute the pass command as the `SALT_USER` user.
#----------------------------------------------------------------------------------------------------------------------
function exec_as_salt() {
  if [[ $(whoami) == "${SALT_USER}" ]]; then
    "$@"
  else
    sudo -HEu "${SALT_USER}" "$@"
  fi
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  log_debug
#   DESCRIPTION:  Echo debug information to stdout.
#----------------------------------------------------------------------------------------------------------------------
function log_debug() {
  if [[ "${DEBUG,,}" == true || "${ECHO_DEBUG,,}" == true ]]; then
    echo "[DEBUG] $*"
  fi
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  log_info
#   DESCRIPTION:  Echo information to stdout.
#----------------------------------------------------------------------------------------------------------------------
function log_info() {
  echo "[INFO] $*"
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  log_warn
#   DESCRIPTION:  Echo warning information to stdout.
#----------------------------------------------------------------------------------------------------------------------
function log_warn() {
  (echo >&2 "[WARN] $*")
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  log_error
#   DESCRIPTION:  Echo errors to stderr.
#----------------------------------------------------------------------------------------------------------------------
function log_error() {
  (echo >&2 "[ERROR] $*")
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  map_uidgid
#   DESCRIPTION:  Map salt user with host user.
#----------------------------------------------------------------------------------------------------------------------
function map_uidgid() {
  ORIG_PUID=$(id -u "${SALT_USER}")
  ORIG_PGID=$(id -g "${SALT_USER}")
  PGID=${PGID:-${PUID:-$ORIG_PGID}}
  PUID=${PUID:-$ORIG_PUID}
  if [[ "${PUID}" != "${ORIG_PUID}" ]] || [[ "${PGID}" != "${ORIG_PGID}" ]]; then
    log_info "Mapping UID and GID for ${SALT_USER}:${SALT_USER} to ${PUID}:${PGID} ..."
    if ! groupmod -o -g "${PGID}" "${SALT_USER}"; then
      log_error "Failed to update GID for '${SALT_USER}' to ${PGID}"
      return 1
    fi
    # usermod changes the owner of the files inside the home directory too, including those in mounted volumes,
    # and fails if any of them is read-only. It skips them when the home directory belongs to another user.
    chown root "${SALT_HOME}"
    if ! usermod -o -u "${PUID}" -g "${PGID}" "${SALT_USER}"; then
      log_error "Failed to update UID for '${SALT_USER}' to ${PUID}"
      return 1
    fi

    chown -h "${SALT_USER}:${SALT_USER}" "${SALT_HOME}"
    # usermod has skipped these too: the files that the image creates in the home directory.
    # Their owner does not affect the services, so a file that can not be changed (a read-only mount) is left as is.
    local skel_file=
    for skel_file in /etc/skel/.[!.]*; do
      skel_file="${SALT_HOME}/${skel_file##*/}"
      if [[ -f "${skel_file}" && ! -L "${skel_file}" ]]; then
        chown "${SALT_USER}:${SALT_USER}" "${skel_file}" 2>/dev/null ||
          log_warn "Unable to change the owner of '${skel_file}'"
      fi
    done
    find "${SALT_HOME}" \
      -not -path "${SALT_CONFS_DIR}*" \
      -not -path "${SALT_KEYS_DIR}*" \
      -not -path "${SALT_BASE_DIR}*" \
      -not -path "${SALT_LOGS_DIR}*" \
      -not -path "${SALT_FORMULAS_DIR}*" \
      -not -path "${SALT_SSH_DIR}*" \
      -path "${SALT_DATA_DIR}/*" \
      \( ! -uid "${PUID}" -o ! -gid "${PGID}" \) \
      -exec chown -h "${SALT_USER}": {} +
  fi
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  update_template
#   DESCRIPTION:  Replace placeholders with values.
#     ARGUMENTS:
#           - 1: Template file with placeholders to replace
#           - @: Placeholder values
#----------------------------------------------------------------------------------------------------------------------
function update_template() {
  local FILE=${1?missing argument}
  shift

  [[ ! -f "${FILE}" ]] && return 1

  local VARIABLES=("$@")
  local USR=
  local tmp_file=

  USR=$(stat -c %U "${FILE}")
  tmp_file=$(mktemp)
  cp -a "${FILE}" "${tmp_file}"

  for variable in "${VARIABLES[@]}"; do
    sed -ri "s|[{]{2}${variable}[}]{2}|\${${variable}}|g" "${tmp_file}"
  done

  # Replace placeholders
  (
    export "${VARIABLES[@]}"
    local IFS=":"
    # shellcheck disable=SC2024
    sudo -HEu "${USR}" envsubst "${VARIABLES[*]/#/$}" <"${tmp_file}" >"${FILE}"
  )

  rm -f "${tmp_file}"
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  configure_timezone
#   DESCRIPTION:  Configure containers timezone.
#----------------------------------------------------------------------------------------------------------------------
function configure_timezone() {
  log_info "Configuring container timezone ..."

  # Perform sanity check of provided timezone value
  if [[ -f "/usr/share/zoneinfo/${TIMEZONE}" ]]; then
    log_info "Setting TimeZone -> ${TIMEZONE} ..."

    # Set localtime
    ln -snf "/usr/share/zoneinfo/${TIMEZONE}" /etc/localtime

    # Set timezone
    echo "${TIMEZONE}" >/etc/timezone
  else
    log_error "Timezone: '${TIMEZONE}' is not valid. Check available timezones at: https://en.wikipedia.org/wiki/List_of_tz_database_time_zones"
    return 1
  fi
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  gen_signed_keys
#   DESCRIPTION:  Generate a master_sign key pair and its signature.
#----------------------------------------------------------------------------------------------------------------------
function gen_signed_keys() {
  local output_dir="$1"

  if [[ ! -f "${SALT_KEYS_DIR}/master.pub" ]]; then
    log_error "Unable to create signed keys without public key: '${SALT_KEYS_DIR}/master.pub'"
    return 1
  fi

  local generated_keys_dir=
  generated_keys_dir=$(exec_as_salt mktemp -d -t "master_sign.XXXXX")
  [[ -n "${output_dir}" ]] || output_dir="${SALT_KEYS_DIR}/generated/$(basename "${generated_keys_dir}")"

  # This is a really ugly fix realted with issue #226
  #
  ## master's config file changing the keys directory by a temporary directory
  ## This avoid and issue writing the signed keys in the keys directory
  ## when this directory is mounted from the host.
  cp "${SALT_ROOT_DIR}/master" "${generated_keys_dir}/"
  sed -i "s#${SALT_KEYS_DIR}#${generated_keys_dir}#" "${generated_keys_dir}/master"
  # salt-key can not generate the signature with this option enabled: it would look for it first
  sed -i 's/^master_use_pubkey_signature:.*/master_use_pubkey_signature: False/' "${generated_keys_dir}/master"

  # Create keys. Results are checked because errexit is ignored inside a command substitution
  local salt_key_output=
  if ! salt_key_output=$(salt-key --gen-signature --auto-create --user "${SALT_USER}" \
    --config-dir "${generated_keys_dir}" \
    --pub "${SALT_KEYS_DIR}/master.pub" \
    --signature-path "${generated_keys_dir}" 2>&1); then
    log_error "Unable to create signed keys: ${salt_key_output}"
    return 1
  fi

  # Move keys
  exec_as_salt mkdir -p "${output_dir}" || return 1
  mv "${generated_keys_dir}/${SALT_MASTER_SIGN_KEY_NAME}".{pem,pub} "${output_dir}/" || return 1
  mv "${generated_keys_dir}/${SALT_MASTER_PUBKEY_SIGNATURE}" "${output_dir}/" || return 1

  # Fix permissions on generated keys
  chmod 400 "${output_dir}/${SALT_MASTER_SIGN_KEY_NAME}.pem"
  chmod 644 "${output_dir}/${SALT_MASTER_SIGN_KEY_NAME}.pub"
  chmod 644 "${output_dir}/${SALT_MASTER_PUBKEY_SIGNATURE}"

  # Cleanup
  rm -rf "${generated_keys_dir}"

  echo -n "${output_dir}"
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  _check_key_pair_exists
#   DESCRIPTION:  Check whether the given key-pair files exist.
#     ARGUMENTS:
#           - 1: The path to the key-pair file
#
#----------------------------------------------------------------------------------------------------------------------
function _check_key_pair_exists() {
  local key_pair_file="$1"
  if [[ ! -f "${key_pair_file}.pem" || ! -f "${key_pair_file}.pub" ]]; then
    [[ -f "${key_pair_file}.pem" ]] || log_error "'${key_pair_file}.pem' doesn't exist"
    [[ -f "${key_pair_file}.pub" ]] || log_error "'${key_pair_file}.pub' doesn't exist"
    return 1
  fi
  return 0
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  _copy_secret
#   DESCRIPTION:  Copy a secret file as a regular file into pki_dir with the
#                 given mode, owned by the salt user.
#     ARGUMENTS:
#           - 1: Source file
#           - 2: Target file (inside pki_dir)
#           - 3: chmod mode for the copied file
#----------------------------------------------------------------------------------------------------------------------
function _copy_secret() {
  local source_file="$1"
  local target_file="$2"
  local mode="$3"

  # Read as root: the secret may not be readable by the salt user.
  install -o "${SALT_USER}" -g "${SALT_USER}" -m "${mode}" "${source_file}" "${target_file}"
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  _install_key_pair_files
#   DESCRIPTION:  Copy a key-pair (private 400, public 644) into pki_dir.
#     ARGUMENTS:
#           - 1: Source key-pair file (without .pem/.pub suffix)
#           - 2: Target key-pair file (without .pem/.pub suffix)
#----------------------------------------------------------------------------------------------------------------------
function _install_key_pair_files() {
  local source_key_pair="$1"
  local target_key_pair="$2"

  _copy_secret "${source_key_pair}.pem" "${target_key_pair}.pem" 400
  _copy_secret "${source_key_pair}.pub" "${target_key_pair}.pub" 644
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  _warn_secret_ignored
#   DESCRIPTION:  Warn that on-disk key material takes precedence over the
#                 provided secret.
#     ARGUMENTS:
#           - 1: Name of the env variable that provided the secret
#           - 2: Source (secret) path as configured
#           - 3: Human-readable label
#           - 4: Target directory holding the on-disk file(s)
#----------------------------------------------------------------------------------------------------------------------
function _warn_secret_ignored() {
  local env_var="$1"
  local source_path="$2"
  local label="$3"
  local target_dir="$4"

  log_warn "  ${env_var} is set to '${source_path}' but the ${label} already present in '${target_dir}' do NOT match it."
  log_warn "  The on-disk ${label} take precedence and the secret is IGNORED. Remove the mounted ${label} (or fix the mismatch) if you want the secret to be used."
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  _provision_key_pair
#   DESCRIPTION:  Provision a service key-pair from a complete externally
#                 provided (secret) key-pair, honouring the Salt 3008.0
#                 constraint that keys in pki_dir must be regular files.
#
#                 The source key-pair is assumed complete: callers validate it
#                 with _check_key_pair_exists beforehand.
#     ARGUMENTS:
#           - 1: Source (secret) key-pair file without suffix
#           - 2: Target key-pair file without suffix (inside pki_dir)
#           - 3: Human-readable label (e.g. master, master_sign, minion)
#           - 4: Name of the env variable that provided the secret
#----------------------------------------------------------------------------------------------------------------------
function _provision_key_pair() {
  local source_key_pair="$1"
  local target_key_pair="$2"
  local label="$3"
  local env_var="$4"

  # localfs_key rejects symlinks, and a symlinked target would make `cp` write
  # through the link. Drop both legs' symlinks up-front; only the private
  # key's symlink marks a legacy (<3008) layout.
  local pem_was_symlink=false
  if [[ -L "${target_key_pair}.pem" ]]; then
    rm -f "${target_key_pair}.pem"
    pem_was_symlink=true
  fi
  [[ -L "${target_key_pair}.pub" ]] && rm -f "${target_key_pair}.pub"

  if [[ "${pem_was_symlink}" == true ]]; then
    log_info "     Replacing legacy symlinked ${label} keys with a copy of '${source_key_pair}.{pem,pub}' (Salt 3008.0 rejects symlinked keys) ..."
    _install_key_pair_files "${source_key_pair}" "${target_key_pair}"
  elif [[ ! -f "${target_key_pair}.pem" ]]; then
    log_info "     Copying ${label} keys from '${source_key_pair}.{pem,pub}' ..."
    _install_key_pair_files "${source_key_pair}" "${target_key_pair}"
  elif cmp -s "${source_key_pair}.pem" "${target_key_pair}.pem"; then
    log_info "     Using existing ${label} keys (they match the provided secret) ..."
    _install_key_pair_files "${source_key_pair}" "${target_key_pair}"
  else
    # The on-disk private key wins and is left untouched.
    _warn_secret_ignored "${env_var}" "${source_key_pair}" "${label} keys" "$(dirname "${target_key_pair}")"
  fi
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  _provision_protected_file
#   DESCRIPTION:  Provision a single authoritative, non-derivable file (e.g.
#                 master_pubkey_signature) from a provided secret, with the
#                 same precedence rules as _provision_key_pair: a symlinked or
#                 missing target is replaced by a COPY of the secret; an
#                 existing regular file is NEVER overwritten and, on mismatch,
#                 a non-fatal WARNING is logged (on-disk file wins).
#     ARGUMENTS:
#           - 1: Source (secret) file
#           - 2: Target file (inside pki_dir)
#           - 3: Human-readable label
#           - 4: Name of the env variable that provided the secret
#           - 5: (optional) chmod mode for the copied file (default 644)
#----------------------------------------------------------------------------------------------------------------------
function _provision_protected_file() {
  local source_file="$1"
  local target_file="$2"
  local label="$3"
  local env_var="$4"
  local mode="${5:-644}"

  if [[ -L "${target_file}" ]]; then
    log_info "     Replacing legacy symlinked ${label} with a copy of '${source_file}' (Salt 3008.0 rejects symlinked keys) ..."
    rm -f "${target_file}"
  fi

  if [[ ! -f "${target_file}" ]]; then
    log_info "     Copying ${label} from '${source_file}' ..."
    _copy_secret "${source_file}" "${target_file}" "${mode}"
  elif cmp -s "${source_file}" "${target_file}"; then
    log_info "     Using existing ${label} (it matches the provided secret) ..."
  else
    _warn_secret_ignored "${env_var}" "${source_file}" "${label}" "$(dirname "${target_file}")"
  fi
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  setup_master_keys
#   DESCRIPTION:  Setup the salt-master key-pair.
#                 If a key-pair is provided via SALT_MASTER_KEY_FILE it is
#                 copied into pki_dir (see _provision_key_pair). Otherwise the
#                 existing key-pair is kept, or a new one is generated.
#----------------------------------------------------------------------------------------------------------------------
function setup_master_keys() {
  log_info " ==> Setting up salt-master keys ..."

  local target_key_pair="${SALT_KEYS_DIR}/master"

  if [[ -n "${SALT_MASTER_KEY_FILE}" ]]; then
    # shellcheck disable=SC2310
    _check_key_pair_exists "${SALT_MASTER_KEY_FILE}" || return 1
    _provision_key_pair "${SALT_MASTER_KEY_FILE}" "${target_key_pair}" master SALT_MASTER_KEY_FILE
  elif [[ ! -f "${target_key_pair}.pem" ]]; then
    log_info "     Creating new keys ..."
    # Fix issue #226
    local tmp_gen_dir=
    tmp_gen_dir="$(exec_as_salt mktemp -d)"
    salt-key --gen-keys master --gen-keys-dir "${tmp_gen_dir}" --user "${SALT_USER}" >/dev/null 2>&1
    mv "${tmp_gen_dir}"/master.{pem,pub} "${SALT_KEYS_DIR}/"
    rm -rf "${tmp_gen_dir}"
  else
    log_info "     Using existing keys ..."
  fi
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  setup_keys_for_service
#   DESCRIPTION:  Setup keys for the given service.
#                 If a key-pair is provided via env variable, it is copied into
#                 the keys directory (see _provision_key_pair). Otherwise the
#                 existing key-pair is kept, or a new one is generated.
#     ARGUMENTS:
#           - 1: The service name: master, minion
#           - 2: The env variable name with the key-pair file path: SALT_MASTER_KEY_FILE, SALT_MINION_KEY_FILE
#           - 3: The keys directory: SALT_KEYS_DIR, SALT_MINION_KEYS_DIR
#
#----------------------------------------------------------------------------------------------------------------------
function setup_keys_for_service() {
  local service="$1"
  local key_file_env_var="$2"
  local keys_dir="$3"

  log_info " ==> Setting up salt-${service} keys ..."

  local key_pair_file="${!key_file_env_var}"
  local target_key_pair="${keys_dir}/${service}"
  if [[ -n "${key_pair_file}" ]]; then
    # shellcheck disable=SC2310
    _check_key_pair_exists "${key_pair_file}" || return 1
  fi

  exec_as_salt mkdir -p "${keys_dir}"

  if [[ -n "${key_pair_file}" ]]; then
    _provision_key_pair "${key_pair_file}" "${target_key_pair}" "${service}" "${key_file_env_var}"
  elif [[ ! -f "${target_key_pair}.pem" ]]; then
    log_info "     Creating new keys ..."
    # Fix issue #226
    local tmp_keys_dir=
    tmp_keys_dir="$(exec_as_salt mktemp -d)"
    salt-key --gen-keys "${service}" --gen-keys-dir "${tmp_keys_dir}" --user "${SALT_USER}" >/dev/null 2>&1
    mv "${tmp_keys_dir}"/"${service}".{pem,pub} "${keys_dir}/"
    rm -rf "${tmp_keys_dir}"
  else
    log_info "     Using existing keys ..."
  fi
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  _setup_master_sign_keys
#   DESCRIPTION:  Setup salt-master sign keys.
#----------------------------------------------------------------------------------------------------------------------
function _setup_master_sign_keys() {
  log_info " ==> Setting up master_sign keys ..."

  local target_key_pair="${SALT_KEYS_DIR}/${SALT_MASTER_SIGN_KEY_NAME}"

  if [[ -n "${SALT_MASTER_SIGN_KEY_FILE}" ]]; then
    # shellcheck disable=SC2310
    _check_key_pair_exists "${SALT_MASTER_SIGN_KEY_FILE}" || return 1
    _provision_key_pair "${SALT_MASTER_SIGN_KEY_FILE}" "${target_key_pair}" master_sign SALT_MASTER_SIGN_KEY_FILE
  elif [[ ! -f "${target_key_pair}.pem" ]]; then
    log_info "     Generating signed keys ..."
    gen_signed_keys "${SALT_KEYS_DIR}" >/dev/null
  fi

  if [[ -n "${SALT_MASTER_PUBKEY_SIGNATURE_FILE}" ]]; then
    if [[ ! -f "${SALT_MASTER_PUBKEY_SIGNATURE_FILE}" ]]; then
      log_error "     SALT_MASTER_PUBKEY_SIGNATURE_FILE is set to '${SALT_MASTER_PUBKEY_SIGNATURE_FILE}' but it doesn't exist."
      return 1
    fi
    _provision_protected_file "${SALT_MASTER_PUBKEY_SIGNATURE_FILE}" \
      "${SALT_KEYS_DIR}/${SALT_MASTER_PUBKEY_SIGNATURE}" \
      master_pubkey_signature SALT_MASTER_PUBKEY_SIGNATURE_FILE 644
  fi
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  _check_and_link_gpgkey
#   DESCRIPTION:  Check and link a gpgkey if env variable is set.
#     ARGUMENTS:
#           - 1: The name of the GPG env variable
#           - 2: The target gpg file
#----------------------------------------------------------------------------------------------------------------------
function _check_and_link_gpgkey() {
  local GPGKEY_VARIABLE_NAME="$1"
  local TARGET_GPGKEY="$2"
  local SOURCE_GPGKEY="${!GPGKEY_VARIABLE_NAME}"

  [[ -n "${SOURCE_GPGKEY}" ]] || return 0

  if [[ ! -f "${SOURCE_GPGKEY}" ]]; then
    log_warn "'${GPGKEY_VARIABLE_NAME}' (=${SOURCE_GPGKEY}) is set, but file does not exist."
    return 0
  fi

  if [[ -f "${TARGET_GPGKEY}" ]] && ! cmp -s "${SOURCE_GPGKEY}" "${TARGET_GPGKEY}"; then
    log_error "'${GPGKEY_VARIABLE_NAME}' (=${SOURCE_GPGKEY}) is set and ${TARGET_GPGKEY} exists, but they dont match." \
      " Please, unset '${GPGKEY_VARIABLE_NAME}' or remove '${TARGET_GPGKEY}'."
    return 1
  fi

  log_info "Linking '${SOURCE_GPGKEY}' to '${TARGET_GPGKEY}' ..."
  mkdir -p "$(dirname "${TARGET_GPGKEY}")"
  ln -sfn "${SOURCE_GPGKEY}" "${TARGET_GPGKEY}"
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  _setup_gpgkeys
#   DESCRIPTION:  Setup GPG keys.
#----------------------------------------------------------------------------------------------------------------------
function _setup_gpgkeys() {
  log_info " ==> Setting up GPG keys ..."

  local private_key="${SALT_KEYS_GPGKEYS_DIR}/private.key"
  local public_key="${SALT_KEYS_GPGKEYS_DIR}/pubkey.gpg"

  _check_and_link_gpgkey 'SALT_GPG_PRIVATE_KEY_FILE' "${private_key}"
  _check_and_link_gpgkey 'SALT_GPG_PUBLIC_KEY_FILE' "${public_key}"

  if [[ ! -d "${SALT_KEYS_GPGKEYS_DIR}" || -z "$(ls -A "${SALT_KEYS_GPGKEYS_DIR}")" ]]; then
    log_info "     Could not find GPG keys. GPG setup skipped."
    return 0
  fi

  if [[ ! -f "${private_key}" || ! -f "${public_key}" ]]; then
    log_error "     GPG keys are not valid. Please, check the documentation for more information:"
    log_error "      - https://github.com/cdalvaro/docker-salt-master#gpg-keys-for-renderers"
    [[ -f "${private_key}" ]] || log_error "GPG private key: '${private_key##*/}' doesn't exist"
    [[ -f "${public_key}" ]] || log_error "GPG public key: '${public_key##*/}' doesn't exist"
    return 1
  fi

  log_info "     Importing GPG keys ..."

  mkdir -p "${GNUPGHOME}"
  chown "${SALT_USER}:${SALT_USER}" "${GNUPGHOME}"
  chmod 700 "${GNUPGHOME}"

  local GPG_COMMON_OPTS=(
    --no-tty --batch # non-interactive mode
    --homedir="${GNUPGHOME}"
  )

  exec_as_salt gpg "${GPG_COMMON_OPTS[@]}" --import "${private_key}"
  exec_as_salt gpg "${GPG_COMMON_OPTS[@]}" --import "${public_key}"

  log_info "     Setting trust level to ultimate ..."
  local key_id=
  key_id="$(exec_as_salt gpg "${GPG_COMMON_OPTS[@]}" --list-packets "${private_key}" | awk '/keyid:/{ print $2 }' | head -1)"
  if [[ -z "${key_id}" ]]; then
    log_error "Unable to determine GPG key id from '${private_key}'. Skipping trust setup."
    return 1
  fi
  printf 'trust\n5\ny\nquit\n' | exec_as_salt gpg "${GPG_COMMON_OPTS[@]}" --command-fd 0 --edit-key "${key_id}"

  log_info "     Killing GnuPG background processes for the Salt GPG homedir ..."
  exec_as_salt gpgconf --homedir "${GNUPGHOME}" --kill all
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  setup_salt_keys
#   DESCRIPTION:  Repair keys permissions and creates keys if needed.
#----------------------------------------------------------------------------------------------------------------------
function setup_salt_keys() {
  log_info "Setting up salt keys ..."

  # ssh: salt-ssh key and known_hosts (ssh does not create missing directories for known_hosts)
  mkdir -p "${SALT_KEYS_DIR}/minions" "${SALT_KEYS_DIR}/ssh"
  find "${SALT_KEYS_DIR}" -type d -exec chown "${SALT_USER}": {} \;

  setup_master_keys
  [[ "${SALT_MASTER_SIGN_PUBKEY,,}" == true ]] && _setup_master_sign_keys
  _setup_gpgkeys

  log_info "Setting up salt-master's keys permissions ..."
  find "${SALT_KEYS_DIR}" -maxdepth 1 -type f -print0 | while IFS= read -r -d '' key_file; do
    log_info "Updating '${key_file}' key permissions ..."

    local mode=
    [[ "${key_file}" =~ .*\.pem$ ]] && mode=400 || mode=644

    chmod "${mode}" "${key_file}" >/dev/null 2>&1 ||
      log_warn "  There was an issue updating permissions. However, services may work as expected."

    chown -h "${SALT_USER}": "${key_file}" >/dev/null 2>&1 ||
      log_warn "  There was an issue updating ownership. However, services may work as expected."
  done

  log_info "Setting up minions's keys permissions ..."
  find "${SALT_KEYS_DIR}/minions"* -maxdepth 1 -type f ! -name minion.pem -exec chmod 644 {} \;
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  configure_salt_master
#   DESCRIPTION:  Configure master service.
#----------------------------------------------------------------------------------------------------------------------
function configure_salt_master() {
  log_info "Configuring salt-master service ..."
  # https://docs.saltstack.com/en/latest/ref/configuration/master.html

  exec_as_salt cp -p "${SALT_RUNTIME_DIR}/config/master.yml" "${SALT_ROOT_DIR}/master"

  # Update main configuration
  update_template "${SALT_ROOT_DIR}/master" \
    SALT_USER \
    SALT_LOG_LEVEL \
    SALT_LEVEL_LOGFILE \
    SALT_LOGS_DIR \
    SALT_SSH_DIR \
    SALT_BASE_DIR \
    SALT_CACHE_DIR \
    SALT_CONFS_DIR \
    SALT_KEYS_DIR \
    SALT_REACTOR_WORKER_THREADS \
    SALT_WORKER_THREADS \
    GNUPGHOME

  # Update keys configuration
  # SALT_MASTER_USE_PUBKEY_SIGNATURE is applied by initialize_system, once all the keys have been generated
  SALT_MASTER_USE_PUBKEY_SIGNATURE=False update_template "${SALT_ROOT_DIR}/master" \
    SALT_MASTER_SIGN_PUBKEY \
    SALT_MASTER_SIGN_KEY_NAME \
    SALT_MASTER_PUBKEY_SIGNATURE \
    SALT_MASTER_USE_PUBKEY_SIGNATURE
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  configure_salt_ssh
#   DESCRIPTION:  Configure the SSH client used by salt-ssh.
#----------------------------------------------------------------------------------------------------------------------
function configure_salt_ssh() {
  log_info "Configuring salt-ssh ..."

  # Known host keys are stored next to the salt-ssh key (pki_dir/ssh).
  # This location can be overridden with UserKnownHostsFile in the ssh_options of the master configuration.
  update_template /etc/ssh/ssh_config SALT_KEYS_DIR

  # ssh-copy-id (used by salt-ssh --key-deploy) creates its temporary files under ~/.ssh
  exec_as_salt mkdir -p -m 700 "${SALT_HOME}/.ssh"
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  configure_salt_api
#   DESCRIPTION:  Configure salt-api if service is set to be enabled.
#----------------------------------------------------------------------------------------------------------------------
function configure_salt_api() {
  rm -f /etc/supervisor/conf.d/salt-api.conf

  if [[ -n "${SALT_API_SERVICE_ENABLED}" ]]; then
    log_error "SALT_API_SERVICE_ENABLED is no longer supported. Use SALT_API_ENABLED instead."
    return 1
  fi

  [[ ${SALT_API_ENABLED,,} == true || -n "${SALTGUI_VERSION}" ]] || return 0

  if [[ -n "${SALT_API_USER}" ]]; then
    # Keep the password out of the logs when DEBUG enables xtrace. It is restored when the function returns.
    local -
    set +o xtrace

    if [[ ${SALT_API_USER} == "${SALT_USER}" ]]; then
      log_error "SALT_API_USER cannot be the same as '${SALT_USER}'."
      return 1
    fi

    if [[ -n "${SALT_API_USER_PASS_FILE}" ]]; then
      if [[ ! -f "${SALT_API_USER_PASS_FILE}" ]]; then
        log_error "SALT_API_USER_PASS_FILE '${SALT_API_USER_PASS_FILE}' does not exist."
        return 1
      elif [[ -n "${SALT_API_USER_PASS}" ]]; then
        log_warn "SALT_API_USER_PASS_FILE and SALT_API_USER_PASS cannot be set at the same time. The first one will be used."
      fi
      SALT_API_USER_PASS="$(cat "${SALT_API_USER_PASS_FILE}")"
    fi

    if [[ -z "${SALT_API_USER_PASS}" ]]; then
      log_error "SALT_API_USER_PASS env variable must be set to create '${SALT_API_USER}' user."
      return 2
    fi

    if ! id -u "${SALT_API_USER}" &>/dev/null; then
      log_info "Creating '${SALT_API_USER}' user for salt-api ..."
      adduser --quiet --disabled-password --gecos "Salt API" "${SALT_API_USER}"
    fi
    echo "${SALT_API_USER}:${SALT_API_USER_PASS}" | chpasswd
    unset SALT_API_USER_PASS
  fi

  log_info "Configuring salt-api service ..."

  # Existing files may have been mounted by the user: never modify them
  local cert="/etc/pki/tls/certs/${SALT_API_CERT_CN}"
  if [[ -f "${cert}.crt" && -f "${cert}.key" ]]; then
    log_info "  Using existing certificate: '${cert}.crt'"
  elif [[ -e "${cert}.crt" || -e "${cert}.key" ]]; then
    log_error "Both '${cert}.crt' and '${cert}.key' are required, but only one of them exists."
    return 1
  else
    log_info "  Generating self-signed certificate: '${cert}.crt'"
    local san="DNS:${SALT_API_CERT_CN}"
    [[ "${SALT_API_CERT_CN}" =~ ^[0-9.]+$|: ]] && san="IP:${SALT_API_CERT_CN}"
    mkdir -p "${cert%/*}"
    openssl req -x509 -nodes -newkey rsa:2048 \
      -keyout "${cert}.key" \
      -out "${cert}.crt" \
      -days 3650 \
      -subj "/CN=${SALT_API_CERT_CN}" \
      -addext "subjectAltName=${san}" >/dev/null 2>&1
    chown "${SALT_USER}": "${cert}".{crt,key}
    chmod 600 "${cert}.key"
  fi

  cat >>"${SALT_ROOT_DIR}/master" <<EOF


#####        salt-api settings       #####
##########################################
# Basic configuration for salt-api
api_logfile: ${SALT_LOGS_DIR}/salt/api

rest_cherrypy:
  port: 8000
  host: 0.0.0.0
  disable_ssl: ${SALT_API_DISABLE_SSL}
  ssl_crt: ${cert}.crt
  ssl_key: ${cert}.key
EOF

  if [[ -n "${SALTGUI_VERSION}" ]]; then
    cat >>"${SALT_ROOT_DIR}/master" <<EOF
  app: /opt/saltgui/index.html
  static: /opt/saltgui/static
  static_path: /static
EOF
  fi

  # configure supervisord to start salt-api
  cat >/etc/supervisor/conf.d/salt-api.conf <<EOF
[program:salt-api]
priority=10
directory=/tmp
command=/usr/bin/salt-api
user=%(ENV_SALT_USER)s
autostart=true
autorestart=true
stopsignal=TERM
stdout_logfile=%(ENV_SALT_LOGS_DIR)s/supervisor/%(program_name)s.log
stderr_logfile=%(ENV_SALT_LOGS_DIR)s/supervisor/%(program_name)s.log

[eventlistener:salt-master-watchdog]
command=/usr/local/sbin/salt-master-watchdog.py
events=PROCESS_STATE_RUNNING
priority=5
user=root
autostart=true
autorestart=true
startsecs=1
stdout_logfile=%(ENV_SALT_LOGS_DIR)s/supervisor/%(program_name)s.log
stderr_logfile=%(ENV_SALT_LOGS_DIR)s/supervisor/%(program_name)s.log
EOF

}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  configure_salt_exporter
#   DESCRIPTION:  Configure salt-exporter if service is set to be enabled.
#----------------------------------------------------------------------------------------------------------------------
function configure_salt_exporter() {
  [[ ${SALT_EXPORTER_ENABLED,,} == true ]] || return 0

  local -a SALT_EXPORTER_COMMAND_EXTRA_OPTS=(
    -log-level
    "%(ENV_SALT_EXPORTER_LOG_LEVEL)s"
    -ipc-file
    /var/run/salt/master/master_event_pub.ipc
  )
  if [[ -f "${SALT_EXPORTER_DIR}/config.yml" ]]; then
    SALT_EXPORTER_COMMAND_EXTRA_OPTS+=(
      -config-file
      "%(ENV_SALT_EXPORTER_DIR)s/config.yml"
    )
  fi

  # configure supervisord to start salt-exporter
  cat >/etc/supervisor/conf.d/salt-exporter.conf <<EOF
[program:salt-exporter]
priority=10
directory=/tmp
command=/usr/local/bin/salt-exporter ${SALT_EXPORTER_COMMAND_EXTRA_OPTS[@]}
environment=SALT_PKI_DIR="%(ENV_SALT_KEYS_DIR)s"
user=%(ENV_SALT_USER)s
autostart=true
autorestart=true
stopsignal=TERM
stdout_logfile=%(ENV_SALT_LOGS_DIR)s/supervisor/%(program_name)s.log
stderr_logfile=%(ENV_SALT_LOGS_DIR)s/supervisor/%(program_name)s.log
EOF

}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  configure_salt_minion
#   DESCRIPTION:  Configure salt-minion if service is set to be enabled.
#----------------------------------------------------------------------------------------------------------------------
function configure_salt_minion() {
  rm -f /etc/supervisor/conf.d/salt-minion.conf
  [[ ${SALT_MINION_ENABLED,,} == true ]] || return 0

  # SALT_MINION_ID is rendered unquoted into minion.yml (`id: ...`) and used to
  # build filesystem paths (the minion keys directory and the preaccepted key
  # filename). Restrict it to a YAML- and path-safe allow-list, and reject
  # parent references, so both the config value and the paths stay boring.
  if [[ ! "${SALT_MINION_ID}" =~ ^[A-Za-z0-9_.-]+$ || "${SALT_MINION_ID}" == *".."* ]]; then
    log_error "Invalid SALT_MINION_ID '${SALT_MINION_ID}': only [A-Za-z0-9_.-] characters are allowed and '..' is not permitted."
    return 1
  fi

  # The minion keys are stored in a directory with this name, next to the ones used by the master.
  # With the name of one of its directories, that directory ends up owned by root, and the master can not use it.
  # With the name of one of its files, the directory can not be created.
  case "${SALT_MINION_ID}" in
    . | generated | gpgkeys | minions | minions_autosign | minions_denied | minions_pre | minions_rejected | ssh | \
      master.pem | master.pub | "${SALT_MASTER_SIGN_KEY_NAME}.pem" | "${SALT_MASTER_SIGN_KEY_NAME}.pub" | \
      "${SALT_MASTER_PUBKEY_SIGNATURE}")
      log_error "Invalid SALT_MINION_ID '${SALT_MINION_ID}': this name is reserved for the keys of the master."
      return 1
      ;;
  esac

  log_info "Configuring salt-minion service ..."

  # Get master's fingerprint
  log_info " ==> Getting master's fingerprint ..."
  #
  # WORKAROUND: Salt 3008 regression — `salt-key -f` / `--finger-all`
  # returns a fingerprint that does NOT match what the minion verifies
  # against during authentication. Root cause:
  #
  #   * Minion auth verifier (salt/crypt.py, ~line 1689) calls
  #     `pem_finger(<path>)` (positional → path=) which reads the file
  #     from disk, drops the first/last non-empty lines (BEGIN/END
  #     markers) and normalizes CRLF→LF before hashing.
  #
  #   * `salt-key.finger()` in 3008 (salt/key.py) was refactored to load
  #     keys from a cache and call `pem_finger(key=<raw_bytes>)`. The
  #     `key=` branch of pem_finger does NOT apply the same normalization,
  #     so it emits a different digest than the minion's verifier — no
  #     CLI flag exists to force the file-based code path.
  #
  # Result: the minion's `master_finger` config (sourced from salt-key)
  # never matches the master's actual key → repeated CRITICAL
  # "fingerprint does not match" errors and failed auth.
  #
  # Fix: bypass `salt-key` and call `salt.utils.crypt.pem_finger`
  # directly from Python with the file path. This guarantees byte-for-
  # byte equivalence with the minion's verifier because BOTH call the
  # exact same function with the exact same argument shape. If Salt
  # ever changes the algorithm (e.g. adopts the base64-decoded-binary
  # approach proposed in saltstack/salt#63742, or tweaks line handling),
  # the minion and this command update together — no manual re-sync.
  #
  # Tracking:
  #   * Upstream issue (related, not the same bug): saltstack/salt#63742
  #     https://github.com/saltstack/salt/issues/63742
  #   * Related upstream issues:
  #     - https://github.com/saltstack/salt/issues/55779 (--finger-all listing)
  #     - https://github.com/saltstack/salt/issues/30078 (invalid fingerprint)
  #   * Salt source references (v3008.0):
  #     - salt/key.py `finger()` (uses cache + key=raw):
  #       https://github.com/saltstack/salt/blob/v3008.0/salt/key.py
  #     - salt/crypt.py minion verifier (uses path=):
  #       https://github.com/saltstack/salt/blob/v3008.0/salt/crypt.py
  #     - salt/utils/crypt.py `pem_finger()`:
  #       https://github.com/saltstack/salt/blob/v3008.0/salt/utils/crypt.py
  #   * Previous attempts in this repo (all produced wrong digests):
  #     - 9fd4f29  `salt-key --finger-all`              (Salt 3008 bug above)
  #     - c12483a  `openssl rsa -outform DER | sha256`  (hashes DER bytes,
  #                                                     not PEM text body)
  #     - bash reimpl (strip BEGIN/END + ALL whitespace, sha256)
  #                (drops `\n` between base64 lines that Salt 3008 keeps)
  #     - bash reimpl (awk NF | sed 1d;$d | tr -d \r | sha256)
  #                (algorithmically correct against 3008.0, but brittle:
  #                 any change in pem_finger upstream would silently break
  #                 the digest again — same trap as the previous attempts)
  #
  # Note on the interpreter: Salt 3008 ships as a "onedir" package with
  # its own bundled Python at /opt/saltstack/salt/bin/python3. The
  # system `python3` (if present) does NOT have the `salt` module on
  # its sys.path, so we must invoke the bundled interpreter explicitly.
  # See: https://docs.saltproject.io/en/latest/topics/packaging/index.html
  #
  # Revisit on every Salt upgrade: surface area is the interpreter
  # path, the import path, and the function name. If any of those
  # change (onedir layout, module move, signature change) the call
  # below must be updated. Algorithm changes inside pem_finger are
  # absorbed automatically.
  #
  # shellcheck disable=SC2034
  SALT_MASTER_FINGERPRINT="$(/opt/saltstack/salt/bin/python3 -c \
    'import sys; from salt.utils.crypt import pem_finger; print(pem_finger(sys.argv[1]))' \
    "${SALT_KEYS_DIR}/master.pub")"

  # Update main configuration
  exec_as_salt cp -p "${SALT_RUNTIME_DIR}/config/minion.yml" "${SALT_ROOT_DIR}/minion"

  update_template "${SALT_ROOT_DIR}/minion" \
    SALT_MINION_ID \
    SALT_LOG_LEVEL \
    SALT_LEVEL_LOGFILE \
    SALT_LOGS_DIR \
    SALT_CACHE_DIR \
    SALT_MINION_CONFS_DIR \
    SALT_MINION_KEYS_DIR \
    SALT_USER \
    SALT_MASTER_FINGERPRINT \
    SALT_MASTER_SIGN_PUBKEY

  # Setup keys
  setup_keys_for_service minion SALT_MINION_KEY_FILE "${SALT_MINION_KEYS_DIR}"
  # Previous images made it readable by any user when the id starts with "minions"
  chmod 400 "${SALT_MINION_KEYS_DIR}/minion.pem"

  if [[ "${SALT_MASTER_SIGN_PUBKEY,,}" == true ]]; then
    # Copy master_sign.pub into the pki minion directory
    log_info " ==> Copying master_sign.pub ..."
    if [[ ! -f "${SALT_KEYS_DIR}/${SALT_MASTER_SIGN_KEY_NAME}.pub" ]]; then
      log_error "SALT_MASTER_SIGN_PUBKEY is enabled but ${SALT_KEYS_DIR}/${SALT_MASTER_SIGN_KEY_NAME}.pub is not found."
      return 1
    fi
    cp -fp "${SALT_KEYS_DIR}/${SALT_MASTER_SIGN_KEY_NAME}.pub" "${SALT_MINION_KEYS_DIR}/master_sign.pub"
    chown "${SALT_USER}": "${SALT_MINION_KEYS_DIR}/master_sign.pub"
  else
    [[ -f "${SALT_MINION_KEYS_DIR}/master_sign.pub" ]] && rm -f "${SALT_MINION_KEYS_DIR}/master_sign.pub"
  fi

  # Preaccept minion's keys
  log_info " ==> Preaccepting minion's keys ..."
  cp -fp "${SALT_MINION_KEYS_DIR}/minion.pub" "${SALT_KEYS_DIR}/minions/${SALT_MINION_ID}"
  chown "${SALT_USER}": "${SALT_KEYS_DIR}/minions/${SALT_MINION_ID}"

  # Configure supervisord to start salt-minion
  log_info " ==> Configuring supervisord to start salt-minion ..."
  cat >/etc/supervisor/conf.d/salt-minion.conf <<EOF
[program:salt-minion]
priority=20
directory=/tmp
command=/usr/bin/salt-minion
user=root
autostart=true
autorestart=true
stopsignal=TERM
stdout_logfile=%(ENV_SALT_LOGS_DIR)s/supervisor/%(program_name)s.log
stderr_logfile=%(ENV_SALT_LOGS_DIR)s/supervisor/%(program_name)s.log
EOF

}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  configure_salt_formulas
#   DESCRIPTION:  Configure salt-formulas.
#----------------------------------------------------------------------------------------------------------------------
function configure_salt_formulas() {
  log_info "Configuring 3rd-party salt-formulas ..."
  local master_yml_id="${SELF_MANAGED_BLOCK_STRING} - file_roots-base"
  local begin_delim="${master_yml_id} - begin"
  local end_delim="${master_yml_id} - end"

  tmp_file="$(mktemp /tmp/file_roots-base.XXXXXX)"
  {
    while IFS= read -r -d '' directory; do
      if [[ "${directory}" == *[[:cntrl:]]* ]]; then
        log_warn "Ignoring formula directory with control characters in its name: ${directory@Q}"
        continue
      fi
      # YAML single-quoted string: the only character to escape is the quote itself
      echo "    - '${directory//\'/\'\'}'"
    done < <(find "${SALT_FORMULAS_DIR}/" -mindepth 1 -maxdepth 1 -type d -print0 | sort -z)
  } >"${tmp_file}"

  sed -i "/${begin_delim}/,/${end_delim}/!b;//!d;/${begin_delim}/r ${tmp_file}" "${SALT_ROOT_DIR}/master"
  rm "${tmp_file}"
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  initialize_datadir
#   DESCRIPTION:  Initialize main directories.
#----------------------------------------------------------------------------------------------------------------------
function initialize_datadir() {
  log_info "Configuring directories ..."

  # This symlink simplifies paths for loading sls files
  [[ -d /srv ]] && [[ ! -L /srv ]] && rm -rf /srv
  ln -sfnv "${SALT_BASE_DIR}" /srv
  if [[ -w "${SALT_BASE_DIR}" ]]; then
    chown -R "${SALT_USER}:${SALT_USER}" "${SALT_BASE_DIR}" || log_error "Unable to change '${SALT_BASE_DIR}' ownership"
  else
    log_info "${SALT_BASE_DIR} is mounted as a read-only volume. Ownership won't be changed."
  fi

  # Salt configuration directory
  if [[ "${SALT_CONFS_DIR}" != "${SALT_DATA_DIR}/config" ]]; then
    # It is already a symlink after a container restart
    [[ -L "${SALT_DATA_DIR}/config" ]] || rmdir "${SALT_DATA_DIR}/config" && ln -sfnv "${SALT_CONFS_DIR}" "${SALT_DATA_DIR}/config"
  fi

  if [[ -w "${SALT_CONFS_DIR}" ]]; then
    chown -R "${SALT_USER}:${SALT_USER}" "${SALT_CONFS_DIR}" || log_error "Unable to change '${SALT_CONFS_DIR}' ownership"
  else
    log_info "${SALT_CONFS_DIR} is mounted as a read-only volume. Ownership won't be changed."
  fi

  # Set Salt root permissions
  chown -R "${SALT_USER}:${SALT_USER}" "${SALT_ROOT_DIR}"

  # Set Salt run permissions
  mkdir -p /var/run/salt
  chown -R "${SALT_USER}:${SALT_USER}" /var/run/salt

  # Set cache permissions
  mkdir -p "${SALT_CACHE_DIR}/master"
  chown -R "${SALT_USER}:${SALT_USER}" "${SALT_CACHE_DIR}"

  # Keys directories
  if [[ ! -w "${SALT_KEYS_DIR}" ]]; then
    log_error "Keys directory: '${SALT_KEYS_DIR}' must be mounted as a read-write volume"
    exit 1
  fi

  # Salt formulas
  if [[ -w "${SALT_FORMULAS_DIR}" ]]; then
    chown -R "${SALT_USER}:${SALT_USER}" "${SALT_FORMULAS_DIR}" || log_error "Unable to change '${SALT_FORMULAS_DIR}' ownership"
  else
    log_info "${SALT_FORMULAS_DIR} is mounted as a read-only volume. Ownership won't be changed."
  fi

  # Salt SSH directory
  if [[ -w "${SALT_SSH_DIR}" ]]; then
    chown -R "${SALT_USER}:${SALT_USER}" "${SALT_SSH_DIR}" || log_error "Unable to change '${SALT_SSH_DIR}' ownership"
  else
    log_info "${SALT_SSH_DIR} is mounted as a read-only volume. Ownership won't be changed."
  fi

  # Logs directory
  if [[ ! -w "${SALT_LOGS_DIR}" ]]; then
    log_error "Logs directory: '${SALT_LOGS_DIR}' must be mounted as a read-write volume"
    exit 1
  fi

  [[ -d /var/log/salt ]] && [[ ! -L /var/log/salt ]] && rm -rf /var/log/salt
  mkdir -p "${SALT_LOGS_DIR}/salt" "${SALT_LOGS_DIR}/supervisor" /var/log
  ln -sfnv "${SALT_LOGS_DIR}/salt" /var/log/salt

  # Same mode that Salt and logrotate use to create the log files
  find "${SALT_LOGS_DIR}" -type d -exec chmod 0755 {} +
  find "${SALT_LOGS_DIR}" -type f -exec chmod 0640 {} +
  chown -R "${SALT_USER}:${SALT_USER}" "${SALT_LOGS_DIR}"
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  configure_logrotate
#   DESCRIPTION:  Configure logrotate.
#----------------------------------------------------------------------------------------------------------------------
function configure_logrotate() {
  log_info "Configuring logrotate ..."
  local LOGROTATE_CONFIG_DIR='/etc/logrotate.d'
  local LOGROTATE_CONFIG_FILE="${LOGROTATE_CONFIG_DIR}/salt-common"

  mkdir -p "${LOGROTATE_CONFIG_DIR}"

  # configure supervisord log rotation
  cat >/etc/logrotate.d/supervisord <<EOF
${SALT_LOGS_DIR}/supervisor/*.log {
  ${SALT_LOG_ROTATE_FREQUENCY}
  missingok
  rotate ${SALT_LOG_ROTATE_RETENTION}
  compress
  delaycompress
  notifempty
  copytruncate
}
EOF

  # configure salt logs rotation
  cat >"${LOGROTATE_CONFIG_FILE}" <<EOF
${SALT_LOGS_DIR}/salt/api
${SALT_LOGS_DIR}/salt/key
${SALT_LOGS_DIR}/salt/master
${SALT_LOGS_DIR}/salt/minion
${SALT_LOGS_DIR}/salt/ssh {
  ${SALT_LOG_ROTATE_FREQUENCY}
  missingok
  rotate ${SALT_LOG_ROTATE_RETENTION}
  compress
  delaycompress
  notifempty
  create 0640 ${SALT_USER} ${SALT_USER}
}

EOF

}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  configure_config_reloader
#   DESCRIPTION:  Configure config reloader.
#----------------------------------------------------------------------------------------------------------------------
function configure_config_reloader() {
  rm -f /etc/supervisor/conf.d/config-reloader.conf
  [[ "${SALT_RESTART_MASTER_ON_CONFIG_CHANGE,,}" == true ]] || return 0

  log_info "Configuring config reloader ..."

  # configure supervisord to start config-reloader
  cat >/etc/supervisor/conf.d/config-reloader.conf <<EOF
[program:config-reloader]
priority=20
directory=/tmp
command=/usr/local/sbin/config-reloader
user=root
autostart=true
autorestart=true
stdout_logfile=%(ENV_SALT_LOGS_DIR)s/supervisor/%(program_name)s.log
stderr_logfile=%(ENV_SALT_LOGS_DIR)s/supervisor/%(program_name)s.log
EOF
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  install_python_additional_packages
#   DESCRIPTION:  Install additional python packages.
#----------------------------------------------------------------------------------------------------------------------
function install_python_additional_packages() {
  if [[ -n "${PYTHON_PACKAGES_FILE}" ]]; then
    log_info "Installing additional python packages from: ${PYTHON_PACKAGES_FILE} ..."

    if [[ ! -f "${PYTHON_PACKAGES_FILE}" ]]; then
      log_error "PYTHON_PACKAGES_FILE is set to '${PYTHON_PACKAGES_FILE}' but it doesn't exist."
      return 1
    fi

    [[ -z "${PYTHON_PACKAGES}" ]] || log_warn "PYTHON_PACKAGES is set, but it will be ignored because PYTHON_PACKAGES_FILE is set."

    salt-pip install --no-cache-dir -r "${PYTHON_PACKAGES_FILE}"
    return $?
  fi

  if [[ -n "${PYTHON_PACKAGES}" ]]; then
    IFS=" " read -ra PYTHON_PACKAGES <<<"${PYTHON_PACKAGES}"
    log_info "Installing additional python packages: ${PYTHON_PACKAGES[*]} ..."
    salt-pip install --no-cache-dir "${PYTHON_PACKAGES[@]}"
    return $?
  fi
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  install_salt_ssh_python_versions
#   DESCRIPTION:  Install the Python versions set in SALT_SSH_PYTHON_VERSIONS for salt-ssh ssh_ext_alternatives.
#----------------------------------------------------------------------------------------------------------------------
function install_salt_ssh_python_versions() {
  [[ -n "${SALT_SSH_PYTHON_VERSIONS}" ]] || return 0

  # Versions can be separated by any whitespace (including new lines), so none of them is ignored
  local python_versions=()
  IFS=$' \t\n' read -r -d '' -a python_versions <<<"${SALT_SSH_PYTHON_VERSIONS}" || true

  # The Python version of salt-master does not need an environment: its targets use the default thin
  local onedir_version
  onedir_version="$(/opt/saltstack/salt/bin/python3 -c 'import sys; print("{}.{}".format(*sys.version_info))')"

  # All versions are checked before installing any of them.
  # ssh_ext_alternatives matches the Python version of the targets by MAJOR.MINOR,
  # so there is one environment per MAJOR.MINOR and its path does not include the patch version.
  local python_version minor_version
  local minor_versions=()
  for python_version in "${python_versions[@]}"; do
    if [[ ! "${python_version}" =~ ^([0-9]+\.[0-9]+)(\.[0-9]+)?$ ]]; then
      log_error "Invalid Python version '${python_version}' in SALT_SSH_PYTHON_VERSIONS. Use MAJOR.MINOR or MAJOR.MINOR.PATCH (e.g. 3.10 or 3.10.4)."
      return 1
    fi

    minor_version="${BASH_REMATCH[1]}"
    if [[ "${minor_version}" == "${onedir_version}" ]]; then
      log_error "Python ${minor_version} in SALT_SSH_PYTHON_VERSIONS is the Python version of salt-master. Targets with this version use the default salt-ssh thin."
      return 1
    fi

    # Python versions supported by this Salt version: the ones with a lock file (see salt-ssh-locks.py)
    if [[ ! -f "${SALT_SSH_PYTHON_DIR}/locks/${minor_version}.lock" ]]; then
      local supported_versions
      supported_versions="$(for lock_file in "${SALT_SSH_PYTHON_DIR}"/locks/*.lock; do basename "${lock_file}" .lock; done |
        awk -v onedir="${onedir_version}" '$0 != onedir' | sort -V | xargs)"
      log_error "Python ${minor_version} in SALT_SSH_PYTHON_VERSIONS is not supported by Salt ${SALT_VERSION}. Supported versions: ${supported_versions}."
      return 1
    fi

    if [[ " ${minor_versions[*]} " == *" ${minor_version} "* ]]; then
      log_error "Python ${minor_version} is set more than once in SALT_SSH_PYTHON_VERSIONS. Set only one version per MAJOR.MINOR."
      return 1
    fi
    minor_versions+=("${minor_version}")
  done

  local i venv_dir lock_file
  for i in "${!python_versions[@]}"; do
    python_version="${python_versions[i]}"
    venv_dir="${SALT_SSH_PYTHON_DIR}/python${minor_versions[i]}"
    lock_file="${SALT_SSH_PYTHON_DIR}/locks/${minor_versions[i]}.lock"

    # SALT_SSH_PYTHON_VERSIONS and the lock files can't change in a container, so a working environment is reused
    # when the container restarts, without the Internet. bin/python-isolated is only created after installing
    # the packages, so an interrupted installation is never reused.
    if _check_salt_ssh_python_environment "${venv_dir}" 2>/dev/null; then
      log_info "Using the existing Python ${python_version} environment for salt-ssh at ${venv_dir} ..."
      continue
    fi

    log_info "Installing Python ${python_version} for salt-ssh at ${venv_dir} ..."
    rm -rf "${venv_dir}"
    if ! _create_salt_ssh_python_environment "${venv_dir}" "${python_version}" "${lock_file}"; then
      log_error "Unable to install Python ${python_version} for salt-ssh at ${venv_dir}."
      return 1
    fi
  done
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  _create_salt_ssh_python_environment
#   DESCRIPTION:  Create a Python environment with the packages that salt-ssh packs into the thin.
#     ARGUMENTS:
#           - 1: The environment directory
#           - 2: The Python version (MAJOR.MINOR or MAJOR.MINOR.PATCH)
#           - 3: The lock file used to pin the packages
#----------------------------------------------------------------------------------------------------------------------
function _create_salt_ssh_python_environment() {
  local venv_dir="$1"
  local python_version="$2"
  local lock_file="$3"

  # This function is called in an if condition, where errexit is ignored, so every command checks its own result.
  uv venv --managed-python --python "${python_version}" "${venv_dir}" || return 1

  # Only the packages that salt-ssh packs into the thin are installed (thin-packages.txt is generated by install.sh),
  # pinned with the lock file of this Salt version. Salt itself is not installed: ssh_ext_alternatives packs the salt
  # package of the onedir (SALT_SSH_PYTHON_DIR/salt).
  uv pip install --no-cache --python "${venv_dir}" \
    --constraints "${lock_file}" --requirements "${SALT_SSH_PYTHON_DIR}/thin-packages.txt" || return 1

  # salt-ssh runs py_bin (auto_detect) from the directory of the salt-master Python modules,
  # so bin/python would import those modules instead of the ones of this environment.
  # Isolated mode (-I) leaves the current directory out of sys.path.
  cat >"${venv_dir}/bin/python-isolated" <<EOF || return 1
#!/bin/sh
exec "${venv_dir}/bin/python" -I "\$@"
EOF
  chmod +x "${venv_dir}/bin/python-isolated" || return 1

  _check_salt_ssh_python_environment "${venv_dir}"
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  _check_salt_ssh_python_environment
#   DESCRIPTION:  Check that a Python environment for salt-ssh imports the modules required by ssh_ext_alternatives.
#     ARGUMENTS:
#           - 1: The environment directory
#----------------------------------------------------------------------------------------------------------------------
function _check_salt_ssh_python_environment() {
  local venv_dir="$1"

  # Modules required by salt.utils.thin.get_ext_tops()
  "${venv_dir}/bin/python-isolated" -c 'import jinja2, yaml, tornado, msgpack, distro'
}

#---  FUNCTION  -------------------------------------------------------------------------------------------------------
#          NAME:  initialize_system
#   DESCRIPTION:  Initialize the system.
#----------------------------------------------------------------------------------------------------------------------
function initialize_system() {
  map_uidgid
  initialize_datadir
  configure_logrotate
  configure_timezone
  configure_salt_master
  configure_salt_ssh
  setup_salt_keys
  configure_salt_api
  configure_salt_exporter
  configure_salt_minion
  # salt-key can not generate keys with this option enabled: it looks for the signature in the output directory
  sed -i "s/^master_use_pubkey_signature:.*/master_use_pubkey_signature: ${SALT_MASTER_USE_PUBKEY_SIGNATURE}/" "${SALT_ROOT_DIR}/master"
  configure_salt_formulas
  configure_config_reloader
  install_python_additional_packages
  install_salt_ssh_python_versions
  # Files from a previous run, as they survive a container restart
  rm -rf /var/run/supervisor.sock /tmp/salt-master-watchdog.first_run

  log_info "System initialized successfully!"
}
