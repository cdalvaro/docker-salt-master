# Changelog

This file only reflects the changes that are made in this image.
Please refer to the [Salt 3008.7 Release Notes](https://docs.saltproject.io/en/3008/topics/releases/3008.7.html)
for the list of changes in SaltStack.

**3008.7_21**

- Fix the built-in minion taking about 50 seconds to connect to the master after each start of the container, where the container has IPv6. Its master was `localhost`, which is also `::1` there, but the master only listens on IPv4. The minion now connects to `127.0.0.1`.

**3008.7_20**

- Reject more values of `SALT_MINION_ID` that are the name of a file or a directory of the keys of the master: `ssh`, `generated`, `master.pem`, `master.pub`, and the names of the signing key and of the signature. With `ssh`, the `salt` user lost access to the keys of `salt-ssh`; with `generated`, `app:gen-signed-keys` failed; and with the name of a file, the container did not start.
- Fix the owner of `.profile`, `.bashrc` and `.bash_logout` in the home directory of the `salt` user when `PUID` or `PGID` are not `1000`.

**3008.7_19**

- Reuse the build cache when building the images. The build metadata (date, commit and image revision) was declared at the beginning of the `Dockerfile`, so every layer was built again on each build. The content of the image does not change.

**3008.7_18**

- Retire the support for Salt `3007.x` (STS), which reached its end of support in June 2026. The published images are still available, but they are no longer updated.

**3008.7_17**

- Pin the base images by digest, the key of the Salt repository by checksum, and `python-ldap` to version `3.4.8`, so they can not change without a new image revision.

**3008.7_16**

- Rotate the `salt-key` log file, like the rest of the Salt logs.
- Fix a `rmdir` error in the log when the container is restarted with a custom `SALT_CONFS_DIR`.

**3008.7_15**

- Fix the health check reporting a healthy container when `salt-master` is running but does not respond.
- Fix the health check sending a job to all the minions each time it is executed.

**3008.7_14**

- Fix the private key of the built-in minion being readable by any user after a restart when `SALT_MINION_ID` starts with `minions`.
- Reject the values of `SALT_MINION_ID` that are also the name of a directory used by the master, like `minions` or `gpgkeys`.
- Reject the values of `TIMEZONE` that are not a time zone but a directory, like `Europe`. They were ignored, and `UTC` was used.

**3008.7_13**

- Fix formula directories in `3pfs` with special characters in their names breaking or modifying the master configuration. Names are now escaped, and the ones with control characters, like line breaks, are ignored with a warning.
- Add the formulas in `3pfs` to `file_roots` in alphabetical order. The order depended on the filesystem, and it decides which file is used when several formulas have the same one.

**3008.7_12**

- Fix the error shown when the removed `SALT_API_SERVICE_ENABLED` variable is set. The container stopped with a message saying that it was only deprecated.

**3008.7_11**

- Fix `salt-api` being restarted a few seconds after `docker restart`.
- Fix `event buffer overflowed` errors in the log when starting with several services enabled.

**3008.7_10**

- Remove build commands that had no effect. The `en_US.UTF-8` locale was never generated, and the image keeps using `C.UTF-8`.

**3008.7_9**

- Fix `app:gen-signed-keys <key_name>` creating the keys outside the keys directory, where they were lost. They are now created inside `keys/generated/<key_name>`, and existing keys are never overwritten.
- Fix `app:gen-signed-keys` reporting success when the keys could not be generated.
- Fix `app:gen-signed-keys` breaking `supervisorctl` when executed in a running container.

**3008.7_8**

- Fix the container not starting with a custom `PUID` when a read-only volume contains files that belong to the user `1000`.

**3008.7_7**

- Fix the log files being readable by any user of the host, and executable, after a restart. They now keep the mode used by Salt (`0640`). If you read them from the host, do it with the user set in `PUID`.

**3008.7_6**

- Fix `salt-api` deleting all the files in `/etc/pki/tls/certs` on every start, including the ones mounted from the host. Existing certificates are now used and never modified, so you can provide your own or keep the generated one.
- Add the `subjectAltName` extension to the self-signed certificate of `salt-api`. Without it, browsers and other clients, like those written in Go, reject the certificate even if it is trusted.

**3008.7_5**

- Fix the container not starting with `SALT_MASTER_USE_PUBKEY_SIGNATURE=True` when any key has to be generated. `app:gen-signed-keys` did not generate the keys either.

**3008.7_4**

- Fix the `SALT_API_USER` password being written to the container log when `DEBUG=True`.

**3008.7_3**

- Fix the container not starting when the signing keys have to be generated and `SALT_MASTER_SIGN_KEY_NAME` or `SALT_MASTER_PUBKEY_SIGNATURE` have a custom value. `app:gen-signed-keys` failed too.

**3008.7_2**

- Fix `SALT_MASTER_SIGN_PUBKEY=true` (lowercase) being only partially applied: Salt signed the replies, but the keys from `SALT_MASTER_SIGN_KEY_FILE` were ignored and the built-in `salt-minion` could not authenticate the master. Docker Compose turns an unquoted `True` into `true`, so the example in the README was affected.

**3008.7_1**

- Fix the built-in `salt-minion` not connecting when its keys are provided with `SALT_MINION_KEY_FILE`. Salt 3008 ignores symlinked keys, so they are now copied into `keys/SALT_MINION_ID/`, as is already done with the master keys. If that directory already has different keys, they take precedence and a warning is logged, instead of stopping the container.
- Master and minion keys provided via secrets no longer need to be readable by the `salt` user (GPG keys still do).

**3008.7**

- Update `salt-master` to `3008.7`.

**3008.6_3** & **3007.18_3**

- Update [`salt-exporter`](https://kpetremann.github.io/salt-exporter/) to `0.14.1`. `salt_job_duration_seconds` is now reported in seconds instead of milliseconds ([kpetremann/salt-exporter#93](https://github.com/kpetremann/salt-exporter/issues/93)). If you adapted your queries or alerts to milliseconds, update them.
- The Salt Exporter Grafana dashboard shows the job duration in seconds.

**3008.6_2** & **3007.18_2**

- Add [`salt-exporter`](https://kpetremann.github.io/salt-exporter/) `0.14.0`, a Prometheus exporter for Salt events. It is disabled by default: set `SALT_EXPORTER_ENABLED=True` and publish port `2112` to expose the metrics. Check the [Salt Exporter](README.md#salt-exporter) section for more details.
- Add two Grafana dashboards for the `salt-exporter` metrics and the highstate results of each minion in [`docs/grafana/`](docs/grafana).
- Change Docker base image to `ubuntu:resolute-20261123`.

**3007.18_1**

- `config-reloader` also checks the configuration files every 30 seconds, so it detects the changes inotify does not report: a symlinked configuration directory that gets replaced (git-sync, Kubernetes ConfigMaps) or a network filesystem modified from another host. `salt-master` is only restarted when the content of the configuration files changes.

**3008.6_1**

- `config-reloader` also checks the configuration files every 30 seconds, so it detects the changes inotify does not report: a symlinked configuration directory that gets replaced (git-sync, Kubernetes ConfigMaps) or a network filesystem modified from another host. `salt-master` is only restarted when the content of the configuration files changes.

**3008.6**

- Update `salt-master` to `3008.6`.

**3007.18**

- Update `salt-master` to `3007.18` _Chlorine_.

**3007.17_1**

- Update SaltGUI to version `1.35.1`, which fixes two XSS vulnerabilities ([GHSA-pr7r-5wv5-qwjm](https://github.com/erwindon/SaltGUI/security/advisories/GHSA-pr7r-5wv5-qwjm) and [GHSA-q237-5hh5-2698](https://github.com/erwindon/SaltGUI/security/advisories/GHSA-q237-5hh5-2698)).

**3008.5_1**

- Update SaltGUI to version `1.35.1`, which fixes two XSS vulnerabilities ([GHSA-pr7r-5wv5-qwjm](https://github.com/erwindon/SaltGUI/security/advisories/GHSA-pr7r-5wv5-qwjm) and [GHSA-q237-5hh5-2698](https://github.com/erwindon/SaltGUI/security/advisories/GHSA-q237-5hh5-2698)).

**3008.5**

- Update `salt-master` to `3008.5`.

**3007.17**

- Update `salt-master` to `3007.17` _Chlorine_.

**3007.16**

- Update `salt-master` to `3007.16` _Chlorine_.

**3008.4**

- Update `salt-master` to `3008.4`.
- Fetch the `salt-ssh` Python lock files from the official Salt release source archive, verifying its SHA512 checksum, including packaging revisions not published on PyPI.

**3008.3**

- Update `salt-master` to `3008.3`.
- Include the Docker image changes introduced in `3007.15`.

**3007.15**

- Update `salt-master` to `3007.15` _Chlorine_.
- Update `pygit2` to `1.20.1`.
- Backport OpenSSH host-key prompt recognition for Salt versions before `3008.0`, preserving host-key verification.
- Bound negative `salt-ssh` checks to 60 seconds so stalled commands fail explicitly.

**3008.2_3**

- Add support for `salt-ssh`.
- Add `SALT_SSH_DIR` environment variable to set the directory with the `salt-ssh` roster file (`roster`) and the additional roster files (`roster.d/`). Default: `/home/salt/data/salt-ssh`.
- Check SSH host keys: the SSH client no longer sets `StrictHostKeyChecking no`, and known host keys are stored in `${SALT_KEYS_DIR}/ssh/known_hosts` (next to the `salt-ssh` key) instead of `/dev/null`. `UserKnownHostsFile` can be overridden with `ssh_options` in the master configuration.
- Add `uv` `0.12.19`.
- Add `SALT_SSH_PYTHON_VERSIONS` environment variable to install Python versions with `uv` for `salt-ssh` targets with other Python versions (`ssh_ext_alternatives`).
- Fix the container startup when the image is built from a checkout with a restrictive `umask` (e.g. `027` or `077`): the file modes of the runtime scripts and configuration templates are set explicitly, so the `salt` user can read `master.yml` and `minion.yml`.
- Change Docker base image to `ubuntu:resolute-20260912`.

**3008.2_2**

- Update SaltGUI to version `1.34.0`.

**3008.2_1**

- Refactor GPG setup to use the `GNUPGHOME` environment variable as the single source of truth for the GnuPG homedir, and render it as `gpg_keydir` in the master configuration.
- Remove support for the deprecated `SALT_API_SERVICE_ENABLED` variable. Use `SALT_API_ENABLED` instead.
- Remove the unimplemented `SALT_MASTER_ROOT_USER` variable from the documentation.
- Restrict the `salt-api` TLS private key permissions to `600`.
- Validate `SALT_MINION_ID` to reject `/` and `..` and prevent path traversal.
- Drop dead return-code handling in the additional Python packages installer.

**3008.2**

- Update `salt-master` to `3008.2`.
- Change Docker base image to `ubuntu:resolute-20260610`.

**3008.1**

- Update `salt-master` to `3008.1`.

**3008.0**

- Update `salt-master` to `3008.0`.

**3008.0rc4**

- Update `salt-master` to `3008.0rc4` _Chlorine_.

**3008.0rc3**

- Update `salt-master` to `3008.0rc3` _Chlorine_.
- Change Docker base image to `ubuntu:resolute-20260413`.
- Install `libgit2-dev 1.9.1` from apt as a build dependency to support `pygit2 1.19.2`.
- Dearmor Salt GPG key for APT compatibility.

**3006.25**

- Update `salt-master` to `3006.25` _Sulfur_.

**3007.14**

- Update `salt-master` to `3007.14` _Chlorine_.

**3006.24**

- Update `salt-master` to `3006.24` _Sulfur_.

**3007.13_2** & **3006.23_2**

- Update SaltGUI to version `1.33.0`.

**3007.13_1** & **3006.23_1**

- Fix the matrioska effect with `logrotate`.

**3006.23**

- Update `salt-master` to `3006.23` _Sulfur_.

**3006.22**

- Update `salt-master` to `3006.22` _Sulfur_.

**3007.13**

- Update `salt-master` to `3007.13` _Chlorine_.

**3006.21**

- Update `salt-master` to `3006.21` _Sulfur_.

**3007.12**

- Update `salt-master` to `3007.12` _Chlorine_.
- Change Docker base image to `ubuntu:noble-20260113`.

**3006.20**

- Update `salt-master` to `3006.20` _Sulfur_.
- Change Docker base image to `ubuntu:noble-20260113`.

**3007.11**

- Update `salt-master` to `3007.11` _Chlorine_.

**3006.19**

- Update `salt-master` to `3006.19` _Sulfur_.

**3007.10**

- Update `salt-master` to `3007.10` _Chlorine_.

**3006.18**

- Update `salt-master` to `3006.18` _Sulfur_.

**3007.9**

- Update `salt-master` to `3007.9` _Chlorine_.
- Change Docker base image to `ubuntu:noble-20251013`.
- Update `pygit2` to version `1.18.2`.

**3007.8**

- Update `salt-master` to `3007.8` _Chlorine_.
- Change Docker base image to `ubuntu:noble-20250910`.
- Fixed `supervisord` config.
- Restart `salt-api` when `salt-master` restarts.
- `salt-api` and `salt-minion` outputs are no longer redirected to _stdout/stderr_.
- `.log` extension has been removed from salt log files.
- Fix `logrotate` rules.
- Run `salt-api` under `salt` user.

**3007.7**

- Update `salt-master` to `3007.7` _Chlorine_.
- Change Docker base image to `ubuntu:noble-20250716`.

**3007.6_1**

- Allow disabling SSL for the CherryPy server using the env variable `SALT_API_DISABLE_SSL`.

**3007.6**

- Update `salt-master` to `3007.6` _Chlorine_.
- Change Docker base image to `ubuntu:noble-20250619`.

**3007.5_1**

- Fix a bug checking deprecated versions ([#304](https://github.com/cdalvaro/docker-salt-master/issues/304)).

**3007.5**

- Update `salt-master` to `3007.5` _Chlorine_.
- Update SaltGUI to version `1.32.1`.

**3007.4**

- Update `salt-master` to `3007.4` _Chlorine_.
- Update SaltGUI to version `1.32.0`.

**3007.3**

- Upgrade `salt-master` to `3007.3` _Chlorine_.
- Change Docker base image to `ubuntu:noble-20250529`.

**3007.2_1**

- Added support for [SaltGUI](https://github.com/erwindon/SaltGUI) `1.31.0` as a separate image tagged with `-gui`. This image extends the main image with everything needed to support SaltGUI. See [README.md - SaltGUI](README.md#saltgui) for usage details.

**3007.2**

- Upgrade `salt-master` to `3007.2` _Chlorine_.
- Change Docker base image to `ubuntu:noble-20250415.1`.

**3007.1_6**

- When `SALT_CONFS_DIR` is set to something different than the default value, `/home/salt/data/config`. A symlink is created pointing from `SALT_CONFS_DIR` to `/home/salt/data/config`. This is done to simplify the configuration files allowing to use the same configuration files in different containers.

**3007.1_5**

- Fixes an issue that prevents config-reload from working properly ([#270](https://github.com/cdalvaro/docker-salt-master/pull/270)).

**3007.1_4**

- Add support for LDAP ([#267](https://github.com/cdalvaro/docker-salt-master/pull/267)).

**3007.1_3**

- Do not create volumes inside Dockerfile. **Warning**: If keys or logs directories are not mounted, data will be lost after container deletion.

**3007.1_2**

- Revert default `salt`'s user PUID and PGID values to `1000`. Now the `ubuntu` user is deleted before `salt` user creation.
- Fixes an issue setting permissions for master keys under some platforms ([#245](https://github.com/cdalvaro/docker-salt-master/issues/245)).
- Change Docker base image to `ubuntu:noble-20240530`.

**3007.1_1**

- Change `salt` user UID to `1001` to avoid collisions with default `ubuntu` user.

**3007.1**

- Upgrade `salt-master` to `3007.1` _Chlorine_.
- Change Docker base image to `ubuntu:noble-20240429`.
- Change Supervisor's user to `root` for `salt-master` and `salt-api` services.

**3007.0_2**

- Rename `SALT_API_SERVICE_ENABLED` to `SALT_API_ENABLED`.
  `SALT_API_SERVICE_ENABLED` is still supported for backward compatibility but support will be removed starting from Salt 3008.
- Add support for built-in `salt-minion` service.
  It can be enabled by setting the `SALT_MINION_ENABLED` environment variable to `true`.

**3007.0_1**

- Add support for installing Python extra packages ([#234](https://github.com/cdalvaro/docker-salt-master/issues/234) for more details).

**3007.0**

- Upgrade `salt-master` to `3007.0` _Chlorine_.
- Change Docker base image to `ubuntu:jammy-20240227`.

**3006.7_1**

- Fix an issue setting keys directory permissions.

**3006.7**

- Upgrade `salt-master` to `3006.7` _Sulfur_.
- Change Docker base image to `ubuntu:jammy-20240212`.
- Update `pygit2` to version `1.14.1`.

**3006.6**

- Upgrade `salt-master` to `3006.6` _Sulfur_.
- Change Docker base image to `ubuntu:jammy-20240111`.
- Update `pygit2` to version `1.14.0`.

**3006.5_1**

- Fix healthcheck script.

**3006.5**

- Upgrade `salt-master` to `3006.5` _Sulfur_.
- Change Docker base image to `ubuntu:jammy-20231211.1`.
- Update `pygit2` to version `1.13.3`.

**3006.4**

- Upgrade `salt-master` to `3006.4` _Sulfur_.
- Change Docker base image to `ubuntu:jammy-20231004`.
- Upgrade `pygit2` to version `1.13.1`.

**3006.3_1**

- Fix salt home directory permissions. Issue #211

**3006.3**

- Upgrade `salt-master` to `3006.3` _Sulfur_.
- Change Docker base image to `ubuntu:jammy-20230816`.
- Upgrade `pygit2` to version `1.12.2`.

**3006.2**

- Upgrade `salt-master` to `3006.2` _Sulfur_.
- Change Docker base image to `ubuntu:jammy-20230624`.

**3006.1_1**

- Stream `salt-master` output to stdout and stderr.
- Do not capture `salt-api` output with supervisord.
- Add `.log` extension to master and api log files.
- Change stop signal for master and api processes to `TERM`.

**3006.1**

- Upgrade `salt-master` to `3006.1` _Sulfur_.
- Change Docker base image to `ubuntu:jammy-20230425`.

**3006.0**

- Upgrade `salt-master` to `3006.0` _Sulfur_.
- Change Docker base image to `ubuntu:jammy-20230308`.
- Use [_onedir_](https://docs.saltproject.io/en/latest/topics/releases/3006.0.html#onedir-packaging) system for installing salt.
- Remove support for arm32 architecture.

**3005.1-2_1**

- Fix: check GPG env variables before exiting if `gpgkeys` directory is empty.

**3005.1-2**

- Upgrade `salt-master` to `3005.1-2` _Phosphorus_.

**3005.1_2**

- Add support for GPG keys.
- Ensure `salt-minion` is not installed.
- Remove `GitPython` documentation, since it has some
  [using warnings](https://docs.saltproject.io/en/latest/topics/tutorials/gitfs.html#id2).
- Add _Development_ section to [README.md](README.md).
- CI(tests): Install `salt-minion` for integration tests.
- CI(tests): Improve log support.
- CI(tests): Always run tests.
- CI: Always perform cleanup tasks.
- CI: Improve build times.

**3005.1_1**

- If `SALT_LEVEL_LOGFILE` is not defined, then fallback to `SALT_LOG_LEVEL`.
- Do not create automatically mount points for the following paths:
  - `/home/salt/data/3pfs`
  - `/home/salt/data/config`
  - `/home/salt/data/srv`
  - This avoids creating unnecessary volumes.
- Change Docker base image to `ubuntu:jammy-20221101`.

**3005.1**

- Upgrade `salt-master` to `3005.1` _Phosphorus_.
- Upgrade `salt-bootstrap` to version `2022.10.04`.
- Change Docker base image to `ubuntu:jammy-20220815`.

**3005_1**

- Add support for setting the `salt-master` keys via Docker secrets using the environment variables:
  - `SALT_MASTER_KEY_FILE`: The path to the master-key-pair {pem,pub} files without suffixes.
  - `SALT_MASTER_SIGN_KEY_FILE`: The path to the signing-key-pair {pem,pub} without suffixes.
  - `SALT_MASTER_PUBKEY_SIGNATURE_FILE`: The path of the salt-master public key file with the pre-calculated
    signature.
- Add support for setting the `salt-api` user's password via Docker secrets using the environment.
  variable `SALT_API_USER_PASS_FILE`.
  - Note: Has priority over `SALT_API_USER_PASS`.

**3005**

- Upgrade `salt-master` to `3005` _Phosphorus_.
- Upgrade `salt-bootstrap` to version `2022.08.13`.
- Change Docker base image to `ubuntu:jammy-20220801`.
- Use `python3` default distro version.
- Install `python3-pygit2` version `1.6.1` from Ubuntu repositories.
- Remove `USERMAP_UID` and `USERMAP_GID` env variables in favor of `PUID` and `PGID`, respectively.
- CI(tests): Use `python3` version `3.10`.

**3004.2**

- Upgrade `salt-master` to `3004.2` _Silicon_.
- Remove Jinja2 patch to avoid Markup import error.

**3004.1**

- Upgrade `salt-master` to `3004.1` _Silicon_.
- Upgrade `salt-bootstrap` to version `2022.03.15`.
- Upgrade `pygit2` to version `1.9.1`.
- Upgrade `libgit2` to version `1.4.2`.
- Fix Jinja2 version to avoid Markup import error.
- Change Docker base image to `ubuntu:hirsute-20220113`.

**3004_6**

- Set the number of worker threads to start by setting `SALT_WORKER_THREADS` env variable.

**3004_5**

- Set the number of workers for the runner/wheel in the reactor by setting `SALT_REACTOR_WORKER_THREADS` env variable.

**3004_4**

- Fix an issue restarting `salt-master` processes with `supervisorctl` when reloading config.

**3004_3**

- Deprecate `USERMAP_UID` env variable in favor of `PUID`.
- Deprecate `USERMAP_GID` env variable in favor of `PGID`.
- Add `TZ` in addition to `TIMEZONE` to the list of accepted env variables.

Support for the `USERMAP_UID` and `USERMAP_GID` env variables will be removed with Salt 3005.

**3004_2**

- Support for automatically restart `salt-master` after config changes.

**3004_1**

- Install `libssh2 1.10.0` from source.
- Install `libgit2 1.3.0` from source.
- Install `pygit2 1.7.0` from pip repositories.
- Change Docker base image to `ubuntu:hirsute-20210917`.
- Upgrade Python to version `3.9`.

**3004**

- Upgrade `salt-master` to `3004` _Silicon_.
- Change Docker base image to `ubuntu:focal-20211006`.

**3003.3**

- Upgrade `salt-master` to `3003.3` _Aluminium_.
- Change Docker base image to `ubuntu:focal-20210827`.

**3003.2**

- Upgrade `salt-master` to `3003.2` _Aluminium_.
- Change Docker base image to `ubuntu:focal-20210723`.

**3003.1**

- Upgrade `salt-master` to `3003.1` _Aluminium_.
- Change Docker base image to `ubuntu:focal-20210609`.

**3003**

- Upgrade `salt-master` to `3003` _Aluminium_.
- Add python3 `timelib` `0.2.5`.
- Change Docker base image to `ubuntu:focal-20210325`.
- Replace `m2crypto` by `pycryptodome` (see [saltstack/salt#56625](https://github.com/saltstack/salt/pull/56625)).

**3002.6**

- Upgrade `salt-master` to `3002.6` _Magnesium_.

**3002.5**

- Upgrade `salt-master` to `3002.5` _Magnesium_.

**3002.4**

- Upgrade `salt-master` to `3002.4` _Magnesium_.

**3002.3**

- Upgrade `salt-master` to `3002.3` _Magnesium_.

**3002.2**

- Upgrade `salt-master` to `3002.2` _Magnesium_.

**3002.1**

- Upgrade `salt-master` to `3002.1` _Magnesium_.
- Change Docker base image to `ubuntu:focal-20201008`.
- Fix issue changing _read-only_ directories ownership.
  ([@Kidswiss](https://github.com/Kidswiss) - [#47](https://github.com/cdalvaro/docker-salt-master/pull/47))

**3002**

- Upgrade `salt-master` to `3002` _Magnesium_.
- Bring back support for Linux ARMv7 platform.
- Remove patch for muting sudo `RLIMIT_CORE` message.
- Install `pygit2` and `m2crypto` from ubuntu repositories.
- Change Docker base image to `ubuntu:focal-20200925`.

**3001.1**

- Upgrade `salt-master` to `3001.1` _Sodium_.
- Upgrade `m2crypto` to version `0.36.0`.
- Change Docker base image to `ubuntu:focal-20200720`.

**3001**

- Upgrade `salt-master` to `3001` _Sodium_.
- Upgrade Python to version `3.8`.
- Upgrade `libgit2` to version `1.0.1`.
- Change Docker base image to `ubuntu:focal-20200606`.

**3000.3_2**

- Add support for local third party formulas.
- Add healthcheck script.
- Remove HEALTCHECK from Dockerfile.

**3000.3_1**

- Add support for `salt-api` service.
- Add entrypoint support to restart services.
- Use previous image as Docker cache.
- Add `build-arg` to Makefile.

**3000.3**

- Upgrade `salt-master` to `3000.3`.
- Upgrade `pygit2` to version `1.2.1`.

**3000.2**

- Upgrade `salt-master` to `3000.2`.
- Upgrade `pygit2` to version `1.2.0`.
- Change Docker base image to `ubuntu:bionic-20200403`.

**3000.1**

- Upgrade `salt-master` to `3000.1`.
- Upgrade `libgit2` to version `1.0.0`.
- Upgrade `pygit2` to version `1.1.1`.

**3000_1**

- Add container healthcheck.
- Change Docker base image to `ubuntu:bionic-20200311`.

**3000**

- Upgrade `salt-master` to `3000` _Neon_.
- Change Docker base image to `ubuntu:bionic-20200112`.
- Upgrade pygit2 to version `1.0.3`.

**2019.2.3**

- Upgrade `salt-master` to `2019.2.3`.
- Change Docker base image to `ubuntu:bionic-20191202`.
- Upgrade `libgit2` to version `0.28.4`.
- Upgrade `pygit2` to version `1.0.2`.

**2019.2.2**

- Upgrade `salt-master` to `2019.2.2`.
- Change Docker base image to `ubuntu:bionic-20191010`.

**2019.2.1**

- Upgrade `salt-master` to `2019.2.1`.
- Change Docker base image to `ubuntu:bionic-20190912.1`.
- Upgrade `libssh2` to version `1.9.0`.
- Upgrade `m2crypto` to version `0.35.2`.

**2019.2.0**

- Upgrade `salt-master` to `2019.2.0`.
- Change Docker base image to `ubuntu:bionic-20190204`.
- Upgrade Python to version `3.6`.
- Upgrade `libgit2` to `0.27.8`.
- Reduce image size by updating, installing and cleaning packages in one single step.

**2018.3.4**

- Upgrade `salt-master` to `2018.3.4`.
- Change Docker base image to `ubuntu:xenial-20190122`.

**2018.3.3**

- Upgrade `salt-master` to `2018.3.3`.
- Change Docker base image to `ubuntu:xenial-20181113`.
- Add `GitPython` support.
- Add `PyGit2` support.
- Expose `/home/salt/data/logs`.
- Run `salt-master` as `salt` user.
- Add support for setting timezone.
- Add logrotate support.
- Add supervisor support.
- Add cron support.
- Add Docker Labels from _label-schema.org_.
- Addressed a bug that caused the container to crash when `/home/salt/data/keys/minions` was not present.

**2018.3.2**

- First version: `salt-master` `2018.3.2`.
