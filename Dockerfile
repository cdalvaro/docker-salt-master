FROM ghcr.io/astral-sh/uv:0.12.19@sha256:04d046b13e60d6bcec73cbc5e1cad25d680dea90c8573340950a0ac2d1aef424 AS uv

FROM public.ecr.aws/docker/library/ubuntu:resolute-20261123@sha256:a8417def3fc37c2d8cf513fe69ef871d415a45a27847779fae461c5047710edd

ARG SALT_VERSION

# https://github.com/saltstack/salt/releases
ENV SALT_VERSION=${SALT_VERSION}

ENV SALT_EXPORTER_VERSION="0.14.1"
ARG SALT_EXPORTER_TARGZ_AMD64_SHA256="3a7d2424aa1236d14c20d0267b1fcf6ee967b09d344ad31aa54400ab4ce1afe6"
ARG SALT_EXPORTER_TARGZ_ARM64_SHA256="f53e0f59692775a3828d273273e8c4e5f869bab6497b539b6750b3a8c4c81878"

# SALT_USER, SALT_HOME and SALT_SHELL are also read by the Salt packages maintainer scripts during install.sh.
# Do not rename or remove them: without SALT_HOME, the packages would move the salt user's home
# to the onedir install directory (/opt/saltstack/salt).
# https://docs.saltproject.io/en/latest/ref/configuration/nonroot.html
ENV SALT_DOCKER_DIR="/etc/docker-salt" \
  SALT_ROOT_DIR="/etc/salt" \
  SALT_CACHE_DIR='/var/cache/salt' \
  SALT_USER="salt" \
  SALT_HOME="/home/salt" \
  SALT_SHELL="/bin/bash"

ENV SALT_BUILD_DIR="${SALT_DOCKER_DIR}/build" \
  SALT_RUNTIME_DIR="${SALT_DOCKER_DIR}/runtime" \
  SALT_DATA_DIR="${SALT_HOME}/data"

ENV SALT_CONFS_DIR="${SALT_DATA_DIR}/config" \
  SALT_KEYS_DIR="${SALT_DATA_DIR}/keys" \
  SALT_BASE_DIR="${SALT_DATA_DIR}/srv" \
  SALT_LOGS_DIR="${SALT_DATA_DIR}/logs" \
  SALT_FORMULAS_DIR="${SALT_DATA_DIR}/3pfs" \
  SALT_SSH_DIR="${SALT_DATA_DIR}/salt-ssh"

# Python versions for salt-ssh ssh_ext_alternatives (SALT_SSH_PYTHON_VERSIONS).
# Python is installed outside /root, so the salt user can run it.
ENV SALT_SSH_PYTHON_DIR="/opt/salt-ssh" \
  UV_PYTHON_INSTALL_DIR="/opt/uv/python"

RUN mkdir -p ${SALT_BUILD_DIR}
WORKDIR ${SALT_BUILD_DIR}

# Install packages
# hadolint ignore=DL3008
RUN apt-get update \
  && DEBIAN_FRONTEND=noninteractive apt-get install --yes --quiet --no-install-recommends \
  sudo ca-certificates apt-transport-https wget locales openssh-client gpg gpg-agent openssl \
  supervisor logrotate git gettext-base tzdata inotify-tools psmisc \
  && DEBIAN_FRONTEND=noninteractive update-locale LANG=C.UTF-8 LC_MESSAGES=POSIX \
  && DEBIAN_FRONTEND=noninteractive apt-get clean --yes \
  && rm -rf /var/lib/apt/lists/*

# Install saltstack
COPY assets/build ${SALT_BUILD_DIR}
RUN bash ${SALT_BUILD_DIR}/install.sh

# COPY keeps the file modes of the build context, which depend on the umask of the host.
# Modes are set explicitly, so the salt user can always read the runtime files (e.g. config/master.yml).
COPY assets/runtime ${SALT_RUNTIME_DIR}
RUN chmod -R 755 ${SALT_RUNTIME_DIR}

COPY assets/sbin/* /usr/local/sbin/
RUN chmod 755 /usr/local/sbin/*

COPY --from=uv /uv /usr/local/bin/uv

COPY assets/supervisor/supervisord.conf /etc/supervisor/supervisord.conf

# Cleaning tasks
WORKDIR ${SALT_HOME}
RUN rm -rf "${SALT_BUILD_DIR:?}"

# Entrypoint
COPY entrypoint.sh /sbin/entrypoint.sh
RUN chmod 755 /sbin/entrypoint.sh

# Shared resources
EXPOSE 4505 4506 8000 2112
RUN mkdir -p "${SALT_BASE_DIR}" "${SALT_FORMULAS_DIR}" "${SALT_KEYS_DIR}" "${SALT_CONFS_DIR}" "${SALT_LOGS_DIR}" "${SALT_SSH_DIR}"

# Build metadata. BUILD_DATE and VCS_REF change on every build, and IMAGE_REVISION on every image revision.
# A new value invalidates the build cache of every instruction below its declaration,
# so they are declared after the last RUN to reuse the layers above.
ARG BUILD_DATE
ARG VCS_REF

ENV IMAGE_REVISION="_21"
ENV IMAGE_VERSION="${SALT_VERSION}${IMAGE_REVISION}"

LABEL org.opencontainers.image.title="Dockerized Salt Master"
LABEL org.opencontainers.image.description="salt-master ${SALT_VERSION} containerized"
LABEL org.opencontainers.image.documentation="https://github.com/cdalvaro/docker-salt-master/blob/${IMAGE_VERSION}/README.md"
LABEL org.opencontainers.image.url="https://github.com/cdalvaro/docker-salt-master"
LABEL org.opencontainers.image.source="https://github.com/cdalvaro/docker-salt-master.git"
LABEL org.opencontainers.image.authors="Carlos Álvaro <github@cdalvaro.io>"
LABEL org.opencontainers.image.vendor="cdalvaro"
LABEL org.opencontainers.image.created="${BUILD_DATE}"
LABEL org.opencontainers.image.version="${IMAGE_VERSION}"
LABEL org.opencontainers.image.revision="${VCS_REF}"
LABEL org.opencontainers.image.base.name="public.ecr.aws/docker/library/ubuntu:resolute-20261123"
LABEL org.opencontainers.image.licenses="MIT"

ENTRYPOINT [ "/sbin/entrypoint.sh" ]
CMD [ "app:start" ]
