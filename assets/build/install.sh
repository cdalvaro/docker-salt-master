#!/usr/bin/env bash

set -o errexit
set -o pipefail
set -o nounset

export DEBIAN_FRONTEND=noninteractive

FUNCTIONS_FILE="${SALT_BUILD_DIR}/functions.sh"
# shellcheck source=assets/build/functions.sh
source "${FUNCTIONS_FILE}"

log_info "Installing required packages and build dependencies ..."
REQUIRED_PACKAGES=(
  binutils patchelf libldap-common libgit2-1.9
)

BUILD_DEPENDENCIES=(
  gcc libssl-dev libsasl2-dev libldap2-dev libgit2-dev
)

log_info "Adding salt repository..."
add_salt_repository

apt-get update
install_pkgs "${REQUIRED_PACKAGES[@]}" "${BUILD_DEPENDENCIES[@]}"

# Remove ubuntu user if exists
if getent passwd ubuntu >/dev/null 2>&1; then
  log_info "Removing ubuntu user ..."
  userdel --remove ubuntu
fi

if getent group ubuntu >/dev/null 2>&1; then
  log_info "Removing ubuntu group ..."
  groupdel ubuntu
fi

# Create salt user
# https://manpages.ubuntu.com/manpages/xenial/en/man8/useradd.8.html
log_info "Creating ${SALT_USER} user ..."
useradd --home-dir "${SALT_HOME}" --create-home \
  --shell "${SALT_SHELL}" --user-group "${SALT_USER}" \
  --groups shadow

# Set PATH
exec_as_salt cat >>"${SALT_HOME}/.profile" <<EOF
PATH=/usr/local/sbin:/usr/local/bin:\$PATH
EOF

# Install salt packages
log_info "Installing salt packages ..."
install_pkgs \
  salt-common="${SALT_VERSION/rc/~rc}" \
  salt-master="${SALT_VERSION/rc/~rc}" \
  salt-minion="${SALT_VERSION/rc/~rc}" \
  salt-api="${SALT_VERSION/rc/~rc}" \
  salt-ssh="${SALT_VERSION/rc/~rc}"

# Salt versions before 3008.0 may not recognize OpenSSH's (yes/no/[fingerprint]) host-key prompt.
# Keep host-key rejection enabled; versions with the upstream fix are left untouched.
log_info "Checking salt-ssh host-key prompt compatibility ..."
/opt/saltstack/salt/bin/python3 "${SALT_BUILD_DIR}/salt-ssh-host-key-prompt.py"

# Install python packages
log_info "Installing python packages ..."
salt-pip install pygit2==1.20.1
salt-pip install python-ldap

# Python packages that salt-ssh packs into the thin, installed for SALT_SSH_PYTHON_VERSIONS
log_info "Getting the Python packages of the salt-ssh thin ..."
mkdir -p "${SALT_SSH_PYTHON_DIR}"
/opt/saltstack/salt/bin/python3 "${SALT_BUILD_DIR}/salt-ssh-thin-packages.py" | tee "${SALT_SSH_PYTHON_DIR}/thin-packages.txt"

# Lock files of this Salt version, used to pin those packages.
# They also set the Python versions that can be used in SALT_SSH_PYTHON_VERSIONS.
log_info "Getting the Python lock files of Salt ${SALT_VERSION} ..."
/opt/saltstack/salt/bin/python3 "${SALT_BUILD_DIR}/salt-ssh-locks.py" "${SALT_VERSION}" "${SALT_SSH_PYTHON_DIR}/locks"

# ssh_ext_alternatives packs the salt package of the onedir, which is the only Salt installation of the image
ln -s "$(/opt/saltstack/salt/bin/python3 -c 'import os, salt; print(os.path.dirname(salt.__file__))')" \
  "${SALT_SSH_PYTHON_DIR}/salt"

# Configure ssh
# Host keys are checked (OpenSSH default). {{SALT_KEYS_DIR}} is rendered when the container starts.
log_info "Configuring ssh ..."
{
  echo "    UserKnownHostsFile {{SALT_KEYS_DIR}}/ssh/known_hosts"
  echo "    LogLevel ERROR"
  echo "#   IdentityFile salt_ssh_key"
} >>/etc/ssh/ssh_config

# Install salt-exporter for Prometheus metrics
if is_arm64; then
  SALT_EXPORTER_ARCH=arm64
  SALT_EXPORTER_TARGZ_SHA256="${SALT_EXPORTER_TARGZ_ARM64_SHA256}"
else
  SALT_EXPORTER_ARCH=amd64
  SALT_EXPORTER_TARGZ_SHA256="${SALT_EXPORTER_TARGZ_AMD64_SHA256}"
fi
SALT_EXPORTER_TARGZ_FILE="salt-exporter_${SALT_EXPORTER_VERSION}_Linux_${SALT_EXPORTER_ARCH}.tar.gz"
SALT_EXPORTER_TARGZ_URL="https://github.com/kpetremann/salt-exporter/releases/download/v${SALT_EXPORTER_VERSION}/${SALT_EXPORTER_TARGZ_FILE}"

download "${SALT_EXPORTER_TARGZ_URL}" "${SALT_EXPORTER_TARGZ_FILE}"
check_sha256 "${SALT_EXPORTER_TARGZ_FILE}" "${SALT_EXPORTER_TARGZ_SHA256}"
extract "${SALT_EXPORTER_TARGZ_FILE}" -C /usr/local/bin salt-exporter
rm -f "${SALT_EXPORTER_TARGZ_FILE}"

# Configure logrotate
log_info "Configuring logrotate ..."

# fix "unknown group 'syslog'" error preventing logrotate from functioning
sed -i "s|^su root syslog$|su root root|" /etc/logrotate.conf

# Configure supervisor
log_info "Configuring supervisor ..."

# configure supervisord to start salt-master
cat >/etc/supervisor/conf.d/salt-master.conf <<EOF
[program:salt-master]
priority=5
directory=/tmp
command=/usr/bin/salt-master
user=root
autostart=true
autorestart=true
startsecs=5
stopsignal=TERM
stopasgroup=true
killasgroup=true
stdout_logfile=/dev/stdout
stdout_logfile_maxbytes=0
stderr_logfile=/dev/stderr
stderr_logfile_maxbytes=0
EOF

# configure supervisord to start crond
cat >/etc/supervisor/conf.d/cron.conf <<EOF
[program:cron]
priority=20
directory=/tmp
command=/usr/sbin/cron -f
user=root
autostart=true
autorestart=true
stdout_logfile=%(ENV_SALT_LOGS_DIR)s/supervisor/%(program_name)s.log
stderr_logfile=%(ENV_SALT_LOGS_DIR)s/supervisor/%(program_name)s.log
EOF

# Purge build dependencies and cleanup apt
((${#BUILD_DEPENDENCIES[@]} != 0)) && apt-get purge -y --auto-remove "${BUILD_DEPENDENCIES[@]}"
apt-get clean --yes
rm -rf /var/lib/apt/lists/*

export -n DEBIAN_FRONTEND

# Set home directory permissions
log_info "Setting ${SALT_USER} home directory permissions ..."
chown -R "${SALT_USER}:${SALT_USER}" "${SALT_HOME}"
