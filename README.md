# Containerized Salt Master

<p align="center">
  <picture>
    <source media="(prefers-color-scheme: dark)" srcset="/social/docker-salt-master-banner-dark.svg">
    <source media="(prefers-color-scheme: light)" srcset="/social/docker-salt-master-banner-light.svg">
    <img alt="Salt Master: every grain in its place, from a single container" src="/social/docker-salt-master-banner-light.svg">
  </picture>
</p>

<p align="center">
  <a href="https://docs.saltproject.io/en/3008/topics/releases/3008.7.html"><img alt="Salt Project" src="https://img.shields.io/badge/salt-3008.7%20lts-57BCAD.svg?logo=SaltProject"/></a>
  <a href="https://gallery.ecr.aws/ubuntu/ubuntu"><img alt="Ubuntu Image" src="https://img.shields.io/badge/ubuntu-resolute--20261123-E95420.svg?logo=Ubuntu"/></a>
  <a href="https://hub.docker.com/repository/docker/cdalvaro/docker-salt-master/tags"><img alt="Docker Image Size" src="https://img.shields.io/docker/image-size/cdalvaro/docker-salt-master/latest?logo=docker&color=2496ED"/></a>
  <a href="https://github.com/users/cdalvaro/packages/container/package/docker-salt-master"><img alt="Architecture AMD64" src="https://img.shields.io/badge/arch-amd64-inactive.svg"/></a>
  <a href="https://github.com/users/cdalvaro/packages/container/package/docker-salt-master"><img alt="Architecture ARM64" src="https://img.shields.io/badge/arch-arm64-inactive.svg"/></a>
</p>

Other languages: [🇪🇸 Español](/docs/es-ES/README.md)

Container image to run a [Salt Project](https://saltproject.io) master on Docker or any other OCI-compatible runtime.

`salt-master` is installed inside the image using the Salt Project repositories for Ubuntu as documented in the [official documentation](https://docs.saltproject.io/salt/install-guide/en/latest/topics/install-by-operating-system/linux-deb.html).

For other methods to install `salt-master`, please refer to
the [Salt install guide](https://docs.saltproject.io/salt/install-guide/en/latest/index.html).

## 🐳 Installation

### Container Registries

#### Recommended

Automated builds of the image are available on
[GitHub Container Registry](https://github.com/cdalvaro/docker-salt-master/pkgs/container/docker-salt-master) and is
the recommended method of installation.

```sh
docker pull ghcr.io/cdalvaro/docker-salt-master:3008.7_21
```

You can also pull the `latest` tag, which is built from the repository `HEAD`

```sh
docker pull ghcr.io/cdalvaro/docker-salt-master:latest
```

#### Other Registries

These images are also available from:

- [AWS ECR](https://gallery.ecr.aws/cdalvaro/docker-salt-master): `public.ecr.aws/cdalvaro/docker-salt-master`
- [Docker Registry](https://hub.docker.com/r/cdalvaro/docker-salt-master): `docker.io/cdalvaro/docker-salt-master`
- [Quay.io](https://quay.io/repository/cdalvaro/docker-salt-master): `quay.io/cdalvaro/docker-salt-master`

#### Long Term Support

The current LTS (Long Term Support) Salt version is also available through the explicit version tag.

```sh
docker pull ghcr.io/cdalvaro/docker-salt-master:3008.7_21
```

There is also a specific tag that tracks the latest LTS version: `ghcr.io/cdalvaro/docker-salt-master:lts`

> [!NOTE]
> The `sts` and `3007.x` tags are still available, but they are no longer updated. Salt 3007 reached its
> [end of support](https://docs.saltproject.io/salt/install-guide/en/latest/topics/salt-version-support-lifecycle.html)
> in June 2026.

#### Available Tags

- `latest`
- `3008.7_21`, `lts`

All versions have their SaltGUI counterparts:

- `latest-gui`
- `3008.7_21-gui`, `lts-gui`

### Build From Source

Alternatively, you can build the image locally using `make` command:

```sh
make release
```

## 🚀 Quick Start

The quickest way to get started is using [docker compose](https://docs.docker.com/compose/).

```sh
wget https://raw.githubusercontent.com/cdalvaro/docker-salt-master/master/compose.yml
```

Start the `docker-salt-master` container with the `compose.yml` file by executing:

```sh
docker compose up --detach
```

Alternatively, you can manually launch the `docker-salt-master` container:

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 \
    --env 'SALT_LOG_LEVEL=info' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

## ⚙️ Configuration

### Custom Configuration

This image uses its own `master.yml` file to configure `salt-master` to run properly inside the container. However, you
can still tune other configuration parameters to fit your needs by adding your configuration files inside a `config/`
directory and mounting it into `/home/salt/data/config/`.

For example, you can customize the [Reactor System](https://docs.saltproject.io/en/latest/topics/reactor/index.html) by
adding a `reactor.conf` file to `config/`:

```sls
# config/reactor.conf
reactor:                                          # Master config section "reactor"
  - 'salt/minion/*/start':                        # Match tag "salt/minion/*/start"
    - /home/salt/data/config/reactor/start.sls    # Things to do when a minion starts
```

Then, you have to add the `start.sls` file into your `config/reactor/` directory:

```sls
# config/reactor/start.sls
highstate_run:
  local.state.apply:
    - tgt: {{ data['id'] }}
```

Finally, run your `docker-salt-master` instance mounting the required directories:

```sh
docker run --name salt_master -d \
    --publish 4505:4505 --publish 4506:4506 \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    --volume $(pwd)/config/:/home/salt/data/config/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

This image provides support for automatically restart `salt-master` when configuration files change.
This support is disabled by default, but it can be enabled by setting the
`SALT_RESTART_MASTER_ON_CONFIG_CHANGE` environment variable to `True`.

Changes are detected right away through inotify, and the configuration files are also checked every 30 seconds.
This catches the changes inotify does not report: a configuration directory behind a symlink that gets replaced
(as [git-sync](https://github.com/kubernetes/git-sync) or Kubernetes ConfigMaps do),
or a network filesystem (NFS, CephFS) modified from another host.
`salt-master` is only restarted when the content of the configuration files changes.

### Custom States

In order to provide salt with your custom states, you must bind the volume `/home/salt/data/srv/` to your `roots` directory.

### Minion Keys

Minion keys can be added automatically on startup to `docker-salt-master` by mounting the volume `/home/salt/data/keys`
and copying the minion keys inside `keys/minions/` directory.

**Note:** It is _recommended to mount this directory to a named volume or a host directory_. That way, you can manage your keys outside the container and avoid losing them when the container is removed.

```sh
mkdir -p keys/minions
rsync root@minion1:/etc/salt/pki/minion/minion.pub keys/minions/minion1

docker run --name salt_master -d \
    --publish 4505:4505 --publish 4506:4506 \
    --env 'SALT_LOG_LEVEL=info' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    --volume $(pwd)/config/:/home/salt/data/config/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

Also, you can set your `docker-salt-master` instance to auto accept minions that match certain grains. To do that, add
the `autosign_grains.conf` to your `config` directory:

```sls
# config/autosign_grains.conf
autosign_grains_dir: /home/salt/data/srv/autosign_grains
```

Then, inside `roots/autosign_grains` you can place a file named like the grain you want to match and fill it with the
content to match. For example, if you want to auto accept minions that belong to specific domains, you have to add
the `domain` file with the domains you want to allow:

```sls
# roots/autosign_grains/domain
cdalvaro.io
cdalvaro.com
```

It is possible that you have to configure the minion to send the specific grains to the master in the minion config
file:

```sls
# minion: /etc/salt/minion.d/autosign_grains.conf
autosign_grains:
  - domain
```

More info at:
[Salt Project - Auto accept Minions From Grains](https://docs.saltproject.io/en/latest/topics/tutorials/autoaccept_grains.html)

### Master Signed Keys

It is possible to use signed master keys by establishing the environment variable `SALT_MASTER_SIGN_PUBKEY` to `True`.

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 \
    --env 'SALT_LOG_LEVEL=info' \
    --env 'SALT_MASTER_SIGN_PUBKEY=True' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

The container will create the `master_sign` key and its signature. More information about how to configure the minion
service can be
found [here](https://docs.saltproject.io/en/latest/topics/tutorials/multimaster_pki.html#prepping-the-minion-to-verify-received-public-keys)
.

Additionally, you can generate new signed keys for your existing master key
by executing the following command:

```sh
docker run --name salt_master -it --rm \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest \
    app:gen-signed-keys
```

The newly created keys will appear inside `keys/generated/master_sign.XXXXX` directory.
Where `XXXXX` is a random code to avoid possible collisions with previous generated keys.

You can choose the name of the directory with `app:gen-signed-keys <key_name>`. If it already exists, the command fails
without modifying it.

If the container is already running, use `docker exec` instead:

```sh
docker exec salt_master /sbin/entrypoint.sh app:gen-signed-keys my_new_keys
```

#### Working with Secrets

> [!IMPORTANT]
> **Change introduced in 3008.0 — please read if you use secrets.**
>
> Up to Salt 3007, master keys provided via secrets were **symlinked** into the
> keys directory, so the private material never left `/run/secrets` even if the
> whole keys volume was bind-mounted.
>
> Salt 3008.0 changed how the master loads its keys: the new `localfs_key`
> cache driver **rejects symlinked key files**. To remain compatible, secret
> keys are now **copied** into the keys directory (`/home/salt/data/keys`) as
> regular files.
>
> **Consequence:** if you both provide keys via secrets **and** bind-mount the
> full keys volume (`/home/salt/data/keys`), the master private key will be
> **copied onto that persisted volume** and is therefore more exposed than
> before. To keep the private material off persistent storage, when using
> secrets it is **recommended to NOT bind-mount the whole keys volume**. Mount
> only the minion key sub-directories you actually need to persist — usually
> just the accepted minions:
>
> - `/home/salt/data/keys/minions` — accepted minion keys (most common)
> - `/home/salt/data/keys/minions_rejected` — rejected minion keys (optional)
> - `/home/salt/data/keys/minions_pre`, `minions_denied`, `minions_autosign` — optional
>
> These are bind-mounted directories (not symlinks), so Salt 3008.0 accepts
> them while the master keys stay on the container's ephemeral layer, recreated
> from the secrets on every start.
>
> **Migration / safety net:** on upgrade, any pre-existing **symlinked** master
> key is automatically replaced by a copy of the secret. If a master key is
> already present as a **regular file** (e.g. you mounted the full keys volume),
> it is **not** overwritten: it is validated against the secret and, on
> mismatch, a `WARN` is logged — the on-disk key wins and the secret is ignored.

Master keys can be provided via Docker secrets. To do that, you have to set the following environment variable:

- `SALT_MASTER_KEY_FILE`: The path to the master-key-pair {pem,pub} files without suffixes.

Additionally, you can provide the master-sign key pair as well:

- `SALT_MASTER_SIGN_KEY_FILE`: The path to the master-sign-key-pair {pem,pub} files without suffixes.
- `SALT_MASTER_PUBKEY_SIGNATURE_FILE`: The path of the salt-master public key file with the pre-calculated signature.

Here you have a complete `compose.yml` example

```yml
services:
  salt-master:
    image: ghcr.io/cdalvaro/docker-salt-master:latest
    ports:
      - "4505:4505"
      - "4506:4506"
    volumes:
      - ./config:/home/salt/data/config
    secrets:
      - source: salt-master-pem-key
        target: master.pem
        uid: 1000 # Or $PUID if env variable established
        gid: 1000 # Or $PGID if env variable established
        mode: 0400
      - source: salt-master-pub-key
        target: master.pub
        uid: 1000 # Or $PUID if env variable established
        gid: 1000 # Or $PGID if env variable established
        mode: 0644
      - source: salt-master-sign-priv-key
        target: master_sign.pem
        uid: 1000 # Or $PUID if env variable established
        gid: 1000 # Or $PGID if env variable established
        mode: 0400
      - source: salt-master-sign-pub-key
        target: master_sign.pub
        uid: 1000 # Or $PUID if env variable established
        gid: 1000 # Or $PGID if env variable established
        mode: 0644
      - source: salt-master-signature
        target: master_pubkey_signature
        uid: 1000 # Or $PUID if env variable established
        gid: 1000 # Or $PGID if env variable established
        mode: 0644
    environment:
      SALT_MASTER_SIGN_PUBKEY: "True"
      SALT_MASTER_KEY_FILE: /run/secrets/master
      SALT_MASTER_SIGN_KEY_FILE: /run/secrets/master_sign
      SALT_MASTER_PUBKEY_SIGNATURE_FILE: /run/secrets/master_pubkey_signature

secrets:
  salt-master-pem-key:
    file: keys/master.pem
  salt-master-pub-key:
    file: keys/master.pub
  salt-master-sign-priv-key:
    file: keys/master_sign.pem
  salt-master-sign-pub-key:
    file: keys/master_sign.pub
  salt-master-signature:
    file: keys/master_pubkey_signature
```

Note that the example above intentionally does **not** bind-mount the whole
keys volume. To persist accepted minion keys across container recreation while
keeping the master private key off persistent storage, mount only the minion
sub-directory:

```yml
volumes:
  - ./config:/home/salt/data/config
  - ./keys/minions:/home/salt/data/keys/minions
```

### Salt API

You can enable `salt-api` service by setting env variable `SALT_API_ENABLED` to `True`.

A self-signed SSL certificate will be automatically generated and the following configuration will be added to the
master configuration file:

```yml
rest_cherrypy:
  port: 8000
  ssl_crt: /etc/pki/tls/certs/localhost.crt
  ssl_key: /etc/pki/tls/certs/localhost.key
```

The certificate is issued for the name (or IP address) set in `SALT_API_CERT_CN`, `localhost` by default, which is also
the name of the files. A new one is generated each time the container is created. To keep it, mount a directory in
`/etc/pki/tls/certs`.

To use your own certificate, place `<SALT_API_CERT_CN>.crt` and `<SALT_API_CERT_CN>.key` in that directory. Existing
files are never modified, so make sure that the `salt` user (`PUID`) can read them.

The container exposes port `8000` by default, although you can map this port to whatever port you like in
your `docker run` command:

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 --publish 8000:8000 \
    --env 'SALT_API_ENABLED=True' \
    --env 'SALT_API_USER_PASS=4wesome-Pass0rd' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    --volume $(pwd)/config/:/home/salt/data/config/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

If you choose using the [compose.yml](/compose.yml) file to manage your `salt-master` instance, uncomment `salt-api`
settings to enable and configure the service.

By default, user `salt_api` is created, and you can set its password by setting the environment
variable `SALT_API_USER_PASS`.

You can also change the salt-api _username_ by setting `SALT_API_USER`. It is possible to disable this user by
explicitly setting this variable to an empty string: `SALT_API_USER=''` if you are going to use an `LDAP` server.

As a security measure, if `SALT_API_ENABLED` is set to `True` and you don't disable `SALT_API_USER`, you'll be
required to set `SALT_API_USER_PASS`. Otherwise, the setup process will fail and your container won't work.

`SALT_API_USER_PASS_FILE` env variable is available to provide the password via a file. This is useful when using Docker
secretes. More info about how to configure secrets can be found in the subsection
[_Working with secrets_](#working-with-secrets).

With all that set, you'll be able to provide your _salt-api_ custom configuration by creating the `salt-api.conf` file
inside your `conf` directory.

#### External Authentication

Here is an example of giving permission to the `salt_api` user via pam:

```yml
external_auth:
  pam:
    salt_api:
      - .*
      - "@runner"
      - "@wheel"
      - "@jobs"
```

This example allows everything. Grant each user only the functions they need, especially if the
[built-in minion](#salt-minion) is enabled.

> [!NOTE]
> The `salt` user can read `/etc/shadow`, as `pam` authentication requires it. Any code executed by the master, like
> runners or custom modules, can read the password hash of the `salt-api` user, so choose a strong password and don't
> reuse it.

You can specify different authentication methods, as well as specifying groups (by adding a `%` to the name). For example to authenticate the `admins` group via LDAP:

```yml
external_auth:
  ldap:
    admins%:
      - .*
      - "@runner"
      - "@wheel"
      - "@jobs"
```

#### LDAP Configuration

To authenticate via LDAP you will need to configure salt to access your LDAP server. The following example authenticates API logins against the LDAP server. It then defines group configuration for `external_auth` searches (looking up the user's group membership via `memberOf` attributes in their person object):

```yml
auth.ldap.uri: ldaps://server.example.com # Your LDAP server
auth.ldap.basedn: "dc=server,dc=example,dc=com" # Search base DN (subtree scope).
auth.ldap.binddn: "uid={{ username }},dc=server,dc=example,dc=com" # The DN to authenticate as (username is substituted from the API authentication information).
auth.ldap.accountattributename: "uid" # The user account attribute type
auth.ldap.groupou: "" # Must be set to an empty string if not in use
auth.ldap.groupclass: "person" # The object class to look at when checking group membership
auth.ldap.groupattribute: "memberOf" # The attribute in that object to look at when checking group membership
```

Finally (since `v3006`) [you will need to enable](https://docs.saltproject.io/en/latest/topics/netapi/netapi-enable-clients.html) one or more client interfaces:

```yml
netapi_enable_clients:
  - local
```

Details of all client interfaces is available at the following
link: [Netapi Client Interfaces](https://docs.saltproject.io/en/latest/topics/netapi/netapi-enable-clients.html)

More information is available in the following
link: [External Authentication System (eAuth)](https://docs.saltproject.io/en/latest/topics/eauth/index.html#acl-eauth).

Now you have your `docker-salt-master` Docker image ready to accept external authentications and to connect external tools
such as [`saltstack/pepper`](https://github.com/saltstack/pepper).

#### Salt Pepper

The `pepper` CLI script allows users to execute Salt commands from computers that are external to computers running the `salt-master` or `salt-minion` daemons as though they were running Salt locally.

##### Installation

```sh
pip3 install salt-pepper
```

##### Configuration

Then configure pepper by filling your `~/.pepperrc` file with your salt-api credentials:

```conf
[main]
SALTAPI_URL=https://your.salt-master.hostname:8000/
SALTAPI_USER=salt_api
SALTAPI_PASS=4wesome-Pass0rd
SALTAPI_EAUTH=pam
```

##### Usage

Begin executing salt states with `pepper`:

```sh
pepper '*' test.ping
```

### Salt Minion

This image contains support for running a built-in `salt-minion` service.
You can enable it by setting the environment variable `SALT_MINION_ENABLED` to `True`.

The `salt-minion` will be automatically accepted by the master. Keys will be automatically configured,
even if `SALT_MASTER_SIGN_PUBKEY=True`.

> [!IMPORTANT]
> `salt-master` runs as the `salt` user, but this minion runs as `root` inside the container. Anyone who can send it
> commands, including `salt-api` users allowed to do so in [`external_auth`](#external-authentication), can run them
> as `root` there. Enable it only if you need it.

However, minion keys can be provided via Docker secrets.
To do that, you have to set the env variable `SALT_MINION_KEY_FILE`,
pointing to the path inside the container of the minion-key-pair {pem,pub} files without extensions.

Minion's keys will be stored inside the `keys/SALT_MINION_ID/` directory.
Keys provided via secrets are **copied** there, so the same recommendation as for the master keys applies:
[do not bind-mount the whole keys volume](#working-with-secrets) if you want to keep the private key off persistent storage.
If the directory already contains different keys, those are used and a `WARN` is logged.

This minion can be configured in the same way as the master.
You can add your custom configuration files inside a `minion_config/` directory
and mount it into `/home/salt/data/minion_config/`.

The default id of the minion is `builtin.minion`.
But you can change it by setting the environment variable `SALT_MINION_ID`.

The id can not be the name of a file or a directory that the master keeps in `keys/`, like `minions`, `ssh`,
`generated` or `master.pem`. The container does not start with one of those.

Log levels are the same as the master,
and you can set them by using the `SALT_LOG_LEVEL` and `SALT_LEVEL_LOGFILE` environment variables.

Here you have an example of how to run a `salt-master` with a built-in `salt-minion`:

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 \
    --env 'SALT_MINION_ENABLED=True' \
    --env 'SALT_MINION_ID=control-minion' \
    --env 'SALT_MASTER_SIGN_PUBKEY=True' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    --volume $(pwd)/config/:/home/salt/data/config/ \
    --volume $(pwd)/minion_config/:/home/salt/data/minion_config/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

### Salt SSH

This image includes [`salt-ssh`](https://docs.saltproject.io/en/latest/topics/ssh/index.html), to run Salt commands
and states on hosts over SSH, without installing `salt-minion` on them. Target hosts only need an SSH server and
`python3` (and passwordless `sudo` if you use `sudo: True`).

Add your hosts to a [roster file](https://docs.saltproject.io/en/latest/topics/ssh/roster.html) named `roster`,
inside a `salt-ssh/` directory:

```yml
# salt-ssh/roster
web1:
  host: 192.168.1.10
  user: root

db1:
  host: db1.example.com
  user: deploy
  sudo: True
```

Mount this directory into `/home/salt/data/salt-ssh/` (you can change this path with `SALT_SSH_DIR`):

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    --volume $(pwd)/config/:/home/salt/data/config/ \
    --volume $(pwd)/salt-ssh/:/home/salt/data/salt-ssh/:ro \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

The first time, deploy the `salt-ssh` key to each host. It asks for the host password once
(`-i` accepts the host key):

```sh
docker exec -it --user salt salt_master salt-ssh -i --key-deploy --askpass web1 test.ping
```

This trusts the host key of this first connection without verifying it. To avoid that, add the verified host keys to
`known_hosts` beforehand (see [Host Keys](#host-keys)) and run this command without `-i`, or add
`keys/ssh/salt-ssh.rsa.pub` to your hosts by other means (`salt-ssh` creates it the first time it runs).

From then on, `salt-ssh` authenticates with its key:

```sh
docker exec --user salt salt_master salt-ssh '*' test.ping
docker exec --user salt salt_master salt-ssh web1 state.apply
```

> [!IMPORTANT]
> Always run `salt-ssh` as the `salt` user (`docker exec --user salt`), so the files it creates are owned by `salt`.
> Its key (`salt-ssh.rsa`) and the known host keys (`known_hosts`) are stored in `keys/ssh/`:
> keep this directory in a volume to reuse them when the container is recreated.

`salt-ssh` logs are written to `logs/salt/ssh`.

#### Salt SSH Configuration

`salt-ssh` reads the `salt-master` configuration, so you can configure it with an `ssh.conf` file inside your `config/`
directory (see [Custom Configuration](#custom-configuration)). For example, to set default values for all the hosts:

```yml
# config/ssh.conf
roster_defaults:
  user: deploy
  sudo: True
```

All the options are listed in the
[master configuration reference](https://docs.saltproject.io/en/latest/ref/configuration/master.html#salt-ssh-configuration).
Don't override `roster_file` or `rosters`: set `SALT_SSH_DIR` to change their location instead.

#### Host Keys

`salt-ssh` checks the host keys of the targets against `keys/ssh/known_hosts`, so the first connection to a host fails
with `The host key needs to be accepted`. Run `salt-ssh` once with `-i` (`--ignore-host-keys`) to accept and store
its key:

```sh
docker exec --user salt salt_master salt-ssh -i web1 test.ping
```

To verify the host key instead of trusting the first connection, add it to `known_hosts` beforehand: scan the `host`
of the roster, and check that its fingerprints match the ones you get from the host through a trusted channel:

```sh
ssh-keyscan 192.168.1.10 > web1.keys
ssh-keygen -lf web1.keys                # Add the keys only if these fingerprints match
cat web1.keys >> keys/ssh/known_hosts
```

> [!WARNING]
> `-i`, `--key-deploy` and roster entries that only use a password (`priv: null`) accept new host keys without
> checking them, and `-i` also accepts keys that have changed. Use `-i` only for the first connection to a host.

To store `known_hosts` somewhere else, set `UserKnownHostsFile` in `ssh_options` (roster entries with their own
`ssh_options` replace this list). For example, next to your roster:

```yml
# config/ssh.conf
ssh_options:
  - UserKnownHostsFile=/home/salt/data/salt-ssh/known_hosts
```

#### Private Keys from Docker Secrets

Instead of the generated key, you can set the private key of a host with the `priv` option of the roster
(or of `roster_defaults`, for all the hosts). For example, with a Docker secret:

```yml
# salt-ssh/roster
web1:
  host: 192.168.1.10
  user: root
  priv: /run/secrets/salt-ssh-key
```

```yml
# compose.yml
services:
  salt-master:
    image: ghcr.io/cdalvaro/docker-salt-master:latest
    secrets:
      - source: salt-ssh-key
        uid: 1000 # Or $PUID if env variable established
        gid: 1000 # Or $PGID if env variable established
        mode: 0600

secrets:
  salt-ssh-key:
    file: ./secrets/salt-ssh-key
```

Docker Compose mounts the key with the same owner and permissions it has on the host, so it must be owned by the `salt`
user (`uid` `1000`, or the one set in `PUID`) and have `600` permissions. Add its public key to the `authorized_keys`
file of your hosts beforehand.

If you deploy this service with Docker Swarm (`docker stack deploy`), you can use the long secret syntax to set its `uid`,
`gid`, and `mode` inside the container. With `docker compose up` and a file-backed secret, those settings are ignored;
set the source file’s ownership and permissions on the host instead.

#### Using salt-ssh from Salt API

To run `salt-ssh` through [`salt-api`](#salt-api), enable its `ssh` client:

```yml
# config/salt-api.conf
netapi_enable_clients:
  - local
  - ssh
```

Requests use the main roster, or a roster of `salt-ssh/roster.d/` set with `roster_file`.
For example, to run `test.ping` on every host of `roster.d/production`:

```sh
curl -sSk https://localhost:8000/run \
    -H 'Accept: application/x-yaml' \
    -d client=ssh \
    -d tgt='*' \
    -d fun=test.ping \
    -d roster_file=production \
    -d username=salt_api \
    -d password=4wesome-Pass0rd \
    -d eauth=pam
```

The hosts must already be in `known_hosts`.

> [!WARNING]
> `roster.d/` does not restrict which rosters each API user can use, so enable the `ssh` client only if you trust all
> your API users.

#### Targets with Other Python Versions

`salt-ssh` sends the Python modules of `salt-master` to the targets, and some of them may not work with older Python
versions. For these targets, set `SALT_SSH_PYTHON_VERSIONS` with their Python versions (e.g. `3.9`, or `3.9.20` for
an exact version). When the container starts, it installs them with [`uv`](https://docs.astral.sh/uv/) at
`/opt/salt-ssh/python<MAJOR.MINOR>`, with the Python modules pinned by the lock files of its Salt version.

Add this option to the `docker run` command above:

```sh
    --env 'SALT_SSH_PYTHON_VERSIONS=3.9' \
```

Then, add an [`ssh_ext_alternatives`](https://docs.saltproject.io/en/latest/topics/ssh/ssh_ext_alternatives.html)
entry to your `config/ssh.conf` file:

```yml
# config/ssh.conf
ssh_ext_alternatives:
  python3.9: # Namespace: any name
    py-version: [3, 9]
    path: /opt/salt-ssh/salt # The salt package of salt-master. It is an alias to the 'onedir' installation.
    auto_detect: True
    py_bin: /opt/salt-ssh/python3.9/bin/python-isolated
```

Keep in mind that:

- You can only set the Python versions supported by the Salt version of this image (the ones in `/opt/salt-ssh/locks`),
  except the Python version of `salt-master`.
- `py_bin` must be `bin/python-isolated`, not `bin/python`, so it doesn't load the Python modules of `salt-master`.
- Run `salt-ssh` with `--regen-thin` (`-t`) after changing `ssh_ext_alternatives`.
- The container needs access to the Internet to install the Python versions each time it is created (restarts
  reuse them).
- You can ignore the `Could not auto detect file location for module ...` errors about legacy modules, like
  `singledispatch` or `ssl_match_hostname`.

### Salt Exporter

[`salt-exporter`](https://kpetremann.github.io/salt-exporter/) is a Prometheus exporter that builds metrics from Salt
events: new jobs, minion responses, job duration or the result of highstates, among others.

It is disabled by default. To enable it, set the environment variable `SALT_EXPORTER_ENABLED=True` and publish port
`2112`, where `salt-exporter` serves the metrics (`http://<host>:2112/metrics`):

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 --publish 2112:2112 \
    --env 'SALT_EXPORTER_ENABLED=True' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

The metrics endpoint has no authentication. Even if you don't publish port `2112`, any container on the same Docker
network (Compose, Swarm) can reach it. The metrics contain no secrets, but they reveal your minion IDs and the jobs you
run. You can serve them over TLS with the `tls` section of `config.yml`, but that only encrypts the traffic. If you
enable it, use absolute paths inside the container for the certificate and the key (for example, inside
`/home/salt/data/salt-exporter/`), and set `scheme: https` in the Prometheus scrape configuration.

#### Salt Exporter Configuration

`salt-exporter` works with its default configuration, but you can customize it with an optional `config.yml` file,
inside a `salt-exporter/` directory. For example, to ignore jobs run with `test=True` or `mock=True`:

```yml
# salt-exporter/config.yml
metrics:
  global:
    filters:
      ignore-test: true
      ignore-mock: true
```

Mount this directory into `/home/salt/data/salt-exporter/` (you can change this path with `SALT_EXPORTER_DIR`):

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 --publish 2112:2112 \
    --env 'SALT_EXPORTER_ENABLED=True' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    --volume $(pwd)/salt-exporter/:/home/salt/data/salt-exporter/:ro \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

The file is read when the container starts. If you create or modify it, restart the container to apply the changes.

All the available options are in the
[`salt-exporter` configuration documentation](https://kpetremann.github.io/salt-exporter/salt-exporter/configuration/).

`salt-exporter` messages are written to `supervisor/salt-exporter.log`, inside the logs directory
(`/home/salt/data/logs/`).

> [!NOTE]
> The image manages these `salt-exporter` parameters, so they have no effect if you define them in `config.yml`:
>
> - `log-level`: use the `SALT_EXPORTER_LOG_LEVEL` environment variable. The supported values are in the
>   [`salt-exporter` documentation](https://kpetremann.github.io/salt-exporter/salt-exporter/configuration/#global-parameters).
> - `ipc-file` and `pki-dir`: they point to the `salt-master` event bus and keys directory.
>
> If you change `listen-port` in `config.yml`, publish that port instead of `2112`.

#### Minion Configuration

`salt-exporter` only sees the events that reach the `salt-master` event bus, so some metrics depend on how your minions
are configured:

- **Scheduled highstates.** Jobs run by the minion scheduler send their result to `salt-master` by default. Don't set
  `return_job: False` on them, or `salt-exporter` will never see your scheduled highstates.
- **Heartbeat.** `salt_health_last_heartbeat` is updated with the events of the
  [`status` beacon](https://docs.saltproject.io/en/latest/ref/beacons/all/salt.beacons.status.html). Without it, the
  metric keeps the time when `salt-exporter` started, and you cannot tell whether a minion is offline. The beacon only
  needs to send `time`, the smallest payload.

```yml
# /etc/salt/minion.d/salt-exporter.conf
schedule:
  highstate:
    function: state.highstate
    hours: 1

beacons:
  status:
    - interval: 300
    - time:
        - all
```

Restart `salt-minion` to apply the changes.

#### Prometheus

Add the container as a target in the Prometheus configuration:

```yml
# prometheus.yml
scrape_configs:
  - job_name: salt-master
    static_configs:
      - targets:
          - salt-master.example.com:2112
```

#### Grafana Dashboards

There are two Grafana dashboards in [`docs/grafana/`](/docs/grafana). To use them, go to _Dashboards › New › Import_ in
Grafana, upload the JSON file and pick your Prometheus data source in the _Data source_ selector of the dashboard.

##### Salt Exporter

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="/docs/grafana/salt-exporter-dark.gif">
  <source media="(prefers-color-scheme: light)" srcset="/docs/grafana/salt-exporter-light.gif">
  <img alt="Salt Exporter dashboard." src="/docs/grafana/salt-exporter-light.gif">
</picture>

[`salt-exporter.json`](/docs/grafana/salt-exporter.json) shows the state of your minions with the `salt-exporter`
metrics: the result and duration of the last highstate of each minion, its history over time, the minions that are
offline, and the jobs and responses received by `salt-master`.

You can filter by Prometheus job (`job` label) and minion, and choose after how long without a heartbeat a minion is
considered offline (`Offline after`, 15 minutes by default, three missed beats of the beacon above). The highstate
panels need scheduled highstates to return to `salt-master` (the default), and the `Connection` and `Offline minions`
panels need the `status` beacon (see [Minion Configuration](#minion-configuration)).

##### Salt Highstate by Host

<picture>
  <source media="(prefers-color-scheme: dark)" srcset="/docs/grafana/salt-highstate-by-host-dark.gif">
  <source media="(prefers-color-scheme: light)" srcset="/docs/grafana/salt-highstate-by-host-light.gif">
  <img alt="Salt Highstate by Host dashboard." src="/docs/grafana/salt-highstate-by-host-light.gif">
</picture>

[`salt-highstate-by-host.json`](/docs/grafana/salt-highstate-by-host.json) shows the details of the last highstate of
each minion: the number of failed, changed and succeeded states, the duration of the run and the failed states with
their comments.

These metrics are not built by `salt-exporter`. Each minion writes them with the `prometheus_textfile` returner of
[`saltext.prometheus`](https://github.com/salt-extensions/saltext-prometheus) into the directory read by the
[textfile collector](https://github.com/prometheus/node_exporter#textfile-collector) of `node_exporter` (or Grafana
Alloy):

```sh
salt-pip install saltext.prometheus
```

Add the returner to the scheduled highstate of the [Minion Configuration](#minion-configuration) file:

```yml
# /etc/salt/minion.d/salt-exporter.conf
schedule:
  highstate:
    function: state.highstate
    hours: 1
    returner: prometheus_textfile

beacons:
  status:
    - interval: 300
    - time:
        - all

prometheus_textfile.filename: /var/lib/node_exporter/textfile_collector/salt.prom
prometheus_textfile.mode: "0644"
prometheus_textfile.show_failed_states: True
```

> [!NOTE]
> The dashboard joins these metrics with the `salt-exporter` heartbeats to show the full minion ID, so it also needs
> the `status` beacon. The `instance` label of the `node_exporter` metrics must be the short hostname of the minion
> (`web-01` for `web-01.example.com`). For example:
>
> ```yml
> # prometheus.yml
> scrape_configs:
>   - job_name: node
>     static_configs:
>       - targets:
>           - web-01.example.com:9100
>         labels:
>           instance: web-01
> ```

### Host Mapping

By default, the container is configured to run `salt-master` as user and group `salt` with `uid` and `gid` `1000`. From
the host the mounted data volumes will be shown as owned by _user:group_ `1000:1000`. This can be a problem if the host's id is different from `1000` or if files have too restrictive permissions. Specially the keys directory and its contents.

Also, the container processes seem to be executed as the host's user/group `1000`. To avoid this, the container can be configured to
map
the `uid` and `gid` to match host ids by passing the environment variables `PUID` and `PGID`. The following
command maps the ids to the current user and group on the host.

```sh
docker run --name salt_master -it --rm \
    --publish 4505:4505 --publish 4506:4506 \
    --env "PUID=$(id -u)" --env "PGID=$(id -g)" \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

### Git Fileserver

This image uses [PyGit2](https://www.pygit2.org) as gitfs backend to allow Salt to serve files from git repositories.

It can be enabled by adding `gitfs` to
the [`fileserver_backend`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#std:conf_master-fileserver_backend)
list (see [Available Configuration Parameters](#available-configuration-parameters)), and configuring one or more
repositories
in [`gitfs_remotes`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#std:conf_master-gitfs_remotes).

> [!NOTE]
> Sometimes, the `salt-master` process may restart automatically. If this happens while gitfs is updating repositories,
> lock files may remain undeleted, preventing gitfs from properly updating the repositories.
>
> The simple solution is to restart the container to clear the cache. However, if this happens frequently,
> and `salt-master` is not operating in _multimaster_ mode with shared cache (for example using Ceph, or nfs),
> then it may be useful to set these two configuration parameters to `False`:
>
> ```yaml
> gitfs_global_lock: False
> git_pillar_global_lock: False
> ```

#### PyGit2

You can create an ssh key for pygit2 with the following command:

```sh
ssh-keygen -t ed25519 -C  -f gitfs_ssh -C 'gitfs_ed25519@example.com'
```

Place it wherever you want inside the container and specify its path with the configuration parameters: `gitfs_pubkey`
and `gitfs_privkey` in your `gitfs.conf` file.

For example:

```yml
# config/gitfs.conf
gitfs_provider: pygit2
gitfs_privkey: /home/salt/data/keys/gitfs/gitfs_ssh
gitfs_pubkey: /home/salt/data/keys/gitfs/gitfs_ssh.pub
```

> [!WARNING]
> This image has been tested with an _ed25519_ ssh key.
>
> Alternately, you may create a new RSA key with SHA2 hashing like so:
>
> ```sh
> ssh-keygen -t rsa-sha2-512 -b 4096 -f gitfs_ssh -C 'gitfs_rsa4096@example.com'
> ```

### GPG Keys for Renderers

Salt can use GPG keys to decrypt pillar data. This image is ready to import your GPG keys from the `gpgkeys` directory
inside the `keys` directory.

The private key must be named `private.key` and the public key `pubkey.gpg`.

If you want to provide these keys via secrets, you can set `SALT_GPG_PRIVATE_KEY_FILE` and `SALT_GPG_PUBLIC_KEY_FILE`
env variables to specify the path to the files inside the container.

For example:

```yml
# compose.yml
services:
  salt-master:
    ...
    env:
      SALT_GPG_PRIVATE_KEY_FILE: /run/secrets/private.key
      SALT_GPG_PUBLIC_KEY_FILE: /run/secrets/pubkey.gpg
```

In this case, keys will be symlinked to the `gpgkeys` directory.

It is important that the private key doesn't have passphrase in order to be imported by salt.

To generate a GPG key and export the private/public pair you can use the following commands:

```sh
# Generate key - REMEMBER: Leave empty the passphrase!
gpg --gen-key

# Check GPG keys
gpg --list-secret-keys
gpg: checking the trustdb
gpg: marginals needed: 3  completes needed: 1  trust model: pgp
gpg: depth: 0  valid:   1  signed:   0  trust: 0-, 0q, 0n, 0m, 0f, 1u
gpg: next trustdb check due at 2024-11-09
/tmp/gpgkeys/pubring.kbx
--------------------
sec   rsa3072 2022-11-10 [SC] [expires: 2024-11-09]
      CB032BA54F21722945FDDE399CE3DB8AE37D28B7
uid           [ultimate] Carlos Alvaro <github@cdalvaro.io>
ssb   rsa3072 2022-11-10 [E] [expires: 2024-11-09]

KEY_ID=github@cdalvaro.io

# Stop advertising AEAD, so every client encrypts in the standard format (see below)
gpg --compliance=gnupg --edit-key "${KEY_ID}"
gpg> setpref AES256 AES192 AES SHA512 SHA384 SHA256 SHA224 ZLIB BZIP2 ZIP Uncompressed
gpg> save

# Export public and private keys
mkdir -p keys/gpgkeys
gpg --armor --export "${KEY_ID}" > keys/gpgkeys/pubkey.gpg
gpg --export-secret-keys --export-options export-backup -o keys/gpgkeys/private.key "${KEY_ID}"
```

GnuPG 2.3 and later mark new keys as AEAD capable. Builds of GnuPG without Debian's patches (Homebrew, Fedora, RHEL…)
then encrypt for that key in LibrePGP's OCB format instead of the standard one (SEIPD), and `--rfc4880` does not
change that. The image decrypts both formats, but each pillar would end up in the format of the machine that
encrypted it. Removing AEAD from the key preferences makes every client use the standard format. Debian and Ubuntu
only clear the AEAD feature flag with `--compliance=gnupg`. Afterwards,
`gpg --list-keys --list-options show-pref-verbose "${KEY_ID}"` shows `Features: MDC, Keyserver no-modify`.

For a key that is already in use, run the same `setpref` and export `pubkey.gpg` again. Every machine that encrypts
for it has to import the new public key once.

More information about this feature is available at the
[official documentation](https://docs.saltproject.io/en/latest/ref/renderers/all/salt.renderers.gpg.html).

#### How to Encrypt Data

You can encrypt strings using the following example:

```sh
echo -n 'Super secret pillar' | gpg --armor --batch --trust-model always --encrypt --recipient "${KEY_ID}"
```

Or you can encrypt files using the example below:

```sh
gpg --armor --batch --trust-model always --encrypt --recipient "${KEY_ID}" \
  --output /tmp/gpg_id_ed25519 ~/.ssh/id_ed25519
cat /tmp/gpg_id_ed25519
```

On macOS, you can pipe the output to `pbcopy` to copy the encrypted data to the clipboard. If you are using Linux, you
can use `xclip` or `xsel`.

### 3rd Party Formulas

You can add third party formulas to your configuration simply by adding them to your `gitfs_remotes`:

```yml
# fileserver.conf
fileserver_backend:
  - roots
  - gitfs

# gitfs.conf
gitfs_provider: pygit2
gitfs_remotes:
  - https://github.com/saltstack-formulas/apache-formula
  - https://github.com/aokiji/salt-formula-helm.git
```

This is
the [Salt recommended](https://docs.saltproject.io/en/latest/topics/development/conventions/formulas.html#adding-a-formula-as-a-gitfs-remote)
way of doing it, and you can go to the [Git Fileserver](#git-fileserver) section on this document if you need help
configuring the service.

You can find a great set of formulas on the following GitHub repositories:

- [Official Salt Formulas](https://github.com/saltstack-formulas)
- [Unofficial Salt Formulas](https://github.com/salt-formulas)

Although, as mention
in [Salt Project documentation](https://docs.saltproject.io/en/latest/topics/development/conventions/formulas.html#adding-a-formula-as-a-gitfs-remote)
, you are encouraged to fork desired formulas to avoid unexpected changes to your infrastructure.

However, sometimes you may need to load some formulas that are not available on a git repository, and you want to have
them separated from your main `srv` directory.

For that case, you can mount a volume containing all your third party formulas separated in subdirectories
into `/home/salt/data/3pfs/`, and they will be automatically added to the master configuration when your container
starts.

```sh
# 3pfs directory content
3pfs
├── custom-formula
├── golang-formula
└── vim-formula
```

```sh
docker run --name salt_master -it --rm \
    --publish 4505:4505 --publish 4506:4506 \
    --env "PUID=$(id -u)" --env "PGID=$(id -g)" \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/3pfs/:/home/salt/data/3pfs/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

If you need to add more third party formulas, you can restart the container, or you can type the following command:

```sh
docker exec -it salt_master /sbin/entrypoint.sh app:reload-3rd-formulas
```

`file_roots` base configuration file will be updated with current existing formulas and `salt-master` service will be
restarted to reload the new configuration.

### Python Extra Packages

Some formulas may depend on Python packages that are not included in the default Salt installation. You can add these packages by setting the `PYTHON_PACKAGES_FILE` environment variable with an absolute path pointing to a `requirements.txt` file inside the container.

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 \
    --env SALT_LOG_LEVEL="info" \
    --env PYTHON_PACKAGES_FILE=/home/salt/data/other/requirements.txt \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    --volume $(pwd)/requirements.txt:/home/salt/data/other/requirements.txt \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

This will install the packages listed in the `requirements.txt` file into the container
before `salt-master` starts.

Alternatively, you can set the `PYTHON_PACKAGES` environment variable with a list of Python packages to be installed.

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 \
    --env SALT_LOG_LEVEL="info" \
    --env PYTHON_PACKAGES="docker==7.0.0 redis" \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

Although both methods are supported, they are mutually exclusive. If both are set, `PYTHON_PACKAGES_FILE` will take precedence.

### Logs

`salt-master` output is streamed directly to the container's `stdout` and `stderr`. However, they are also written inside `/home/salt/data/logs/`.

Inside the directory you can find `supervisor/` logs and `salt/` logs.

You can access all logs by mounting the volume: `/home/salt/data/logs/`. Salt log files have mode
`0640`, so read them from the host with the user set in `PUID`.

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 \
    --env 'SALT_LOG_LEVEL=info' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

Check [Available Configuration Parameters](#available-configuration-parameters) section for configuring logrotate.

### Healthcheck

This image includes a [health check](https://docs.docker.com/engine/reference/builder/#healthcheck)
script: `/usr/local/sbin/healthcheck` (although it is disabled by default). It is useful to check if the `salt-master`
service is alive and responding.

If you are running this image under k8s, you can define a _liveness command_ as
explained [here](https://kubernetes.io/docs/tasks/configure-pod-container/configure-liveness-readiness-startup-probes/#define-a-liveness-command)
.

If you use `docker-compose` as your container orchestrator, you can add the following entries to your compose file:

```yml
services:
  master:
    container_name: salt_master
    image: ghcr.io/cdalvaro/docker-salt-master:latest
    healthcheck:
      test: ["CMD", "/usr/local/sbin/healthcheck"]
      interval: 5m
      timeout: 30s
      retries: 3
      start_period: 1m
      start_interval: 30s
```

(More info available at [compose file](https://docs.docker.com/compose/compose-file/#healthcheck) official
documentation)

Or, if you launch your container [with docker](https://docs.docker.com/engine/reference/run/#healthcheck):

```sh
docker run --name salt_master --detach \
    --publish 4505:4505 --publish 4506:4506 \
    --health-cmd='/usr/local/sbin/healthcheck' \
    --health-start-period=30s \
    --env 'SALT_LOG_LEVEL=info' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

Then you can manually check this info by running the following command:

```sh
docker inspect --format "{{json .State.Health }}" salt_master | jq
```

Then, the output will be something similar to this:

```json
{
  "Status": "healthy",
  "FailingStreak": 0,
  "Log": [
    {
      "Start": "2020-05-23T16:47:55.1046568Z",
      "End": "2020-05-23T16:48:02.3381442Z",
      "ExitCode": 0,
      "Output": ""
    }
  ]
}
```

The script sends a request to `salt-master` and waits for its response. Nothing is sent to the minions. If the default
timeout (`20s`) is not sufficient for your configuration, you can change it by setting the environment variable
`SALT_HEALTHCHECK_TIMEOUT_JOBS_ACTIVE` to a value that best fits your needs.

#### Autoheal

If you run your _docker-salt-master_ instance with healthcheck enabled, you can
use [willfarrell/autoheal](https://github.com/willfarrell/docker-autoheal) image to restart your service when
healthcheck fails:

```sh
docker run -d \
  --name autoheal \
  --restart=always \
  -e AUTOHEAL_CONTAINER_LABEL=all \
  -v /var/run/docker.sock:/var/run/docker.sock \
  willfarrell/autoheal
```

This container will watch your containers and restart your failing instances.

### SaltGUI

There is a set of dedicated images tagged with `-gui` that include built-in support for [SaltGUI](https://github.com/erwindon/SaltGUI) `1.35.1`.

These images have `salt-api` enabled by default. However, it's up to you to define the [permissions](https://docs.saltproject.io/en/latest/topics/eauth/access_control.html) granted to the `salt-api` user. There is more information about permissions in the [SaltGUI documentation](https://github.com/erwindon/SaltGUI/blob/master/docs/PERMISSIONS.md).

If you are running your salt instance behind a reverse proxy, you may want to disable SSL by setting the environment variable `SALT_API_DISABLE_SSL` to `True`.

Below is an example of how to run a container with SaltGUI enabled.

#### Create a Salt API Configuration File

First, create a configuration file for `salt-api`. You can use the following example as a starting point:

```yml
# config/salt_api.conf
netapi_enable_clients:
  - local
  - local_async
  - local_batch
  - local_subset
  - runner
  - runner_async

external_auth:
  pam:
    saltgui:
      - .*
      - "@runner"
      - "@wheel"
      - "@jobs"
      - "@events"
```

> [!NOTE]
> Since Salt `3008.6` and `3007.18`, SaltGUI needs `@events` in its `external_auth` ACL to receive live events from the salt-api `/events` stream ([CVE-2026-41865](https://saltproject.io/blog/advisory-3006-31-3007-18-3008-6/#cve-2026-41865)).

#### Run the Container

Once your configuration is ready, start the container with the following command:

```bash
docker run --name salt_master_gui --detach \
    --publish 4505:4505 --publish 4506:4506 --publish 8000:8000 \
    --env 'SALT_API_USER=saltgui' \
    --env 'SALT_API_USER_PASS=4wesome-Pass0rd' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/config/:/home/salt/data/config/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    ghcr.io/cdalvaro/docker-salt-master:latest-gui
```

> [!NOTE]
> The username used in the `external_auth.pam` section (`saltgui`) must match the value of the `SALT_API_USER` environment variable.

If you plan to use an LDAP authentication backend, refer to the [External Authentication](#external-authentication) section.

#### Access SaltGUI

Once the container is running, you can access the SaltGUI interface at: https://localhost:8000

### Available Configuration Parameters

Please refer the docker run command options for the `--env-file` flag where you can specify all required environment
variables in a single file. This will save you from writing a potentially long docker run command. Alternatively you can
use docker-compose.

Below you can find a list with the available options that can be used to customize your `docker-salt-master`
installation.

| Parameter                                                                                                                             | Description                                                                                                                                                                                                                                                                                                                                                           |
| :------------------------------------------------------------------------------------------------------------------------------------ | :-------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------------- |
| `DEBUG`                                                                                                                               | Set this to `True` to enable entrypoint debugging.                                                                                                                                                                                                                                                                                                                    |
| `TIMEZONE` / `TZ`                                                                                                                     | Set the container timezone. Defaults to `UTC`. Values are expected to be in Canonical format. Example: `Europe/Madrid`. See the list of [acceptable values](https://en.wikipedia.org/wiki/List_of_tz_database_time_zones).                                                                                                                                            |
| `PUID`                                                                                                                                | Sets the uid for user `salt` to the specified uid. Default: `1000`.                                                                                                                                                                                                                                                                                                   |
| `PGID`                                                                                                                                | Sets the gid for user `salt` to the specified gid. Default: `1000`.                                                                                                                                                                                                                                                                                                   |
| `PYTHON_PACKAGES`                                                                                                                     | Contains a list of Python packages to be installed. Default: _Unset_.                                                                                                                                                                                                                                                                                                 |
| `PYTHON_PACKAGES_FILE`                                                                                                                | An absolute path inside the container pointing to a requirements.txt file for installing Python extra packages. Takes preference over: `PYTHON_PACKAGES`. Default: _Unset_                                                                                                                                                                                            |
| `SALT_RESTART_MASTER_ON_CONFIG_CHANGE`                                                                                                | Set this to `True` to restart `salt-master` service when configuration files change. Default: `False`.                                                                                                                                                                                                                                                                |
| [`SALT_LOG_LEVEL`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#log-level)                                     | The level of messages to send to the console. One of 'garbage', 'trace', 'debug', info', 'warning', 'error', 'critical'. Default: `warning`.                                                                                                                                                                                                                          |
| `SALT_LOG_ROTATE_FREQUENCY`                                                                                                           | Logrotate frequency for salt logs. Available options are 'daily', 'weekly', 'monthly', and 'yearly'. Default: `weekly`.                                                                                                                                                                                                                                               |
| `SALT_LOG_ROTATE_RETENTION`                                                                                                           | Keep x files before deleting old log files. Defaults: `52`.                                                                                                                                                                                                                                                                                                           |
| [`SALT_LEVEL_LOGFILE`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#log-level-logfile)                         | The level of messages to send to the log file. One of 'garbage', 'trace', 'debug', info', 'warning', 'error', 'critical'. Default: `SALT_LOG_LEVEL`.                                                                                                                                                                                                                  |
| `SALT_MASTER_KEY_FILE`                                                                                                                | The path to the master-key-pair {pem,pub} files without suffixes. Keys will be copied into the `pki` directory. Useful to load the password from secrets. _Unset_ by default.                                                                                                                                                                                         |
| [`SALT_API_ENABLED`](https://docs.saltproject.io/en/latest/ref/cli/salt-api.html)                                                     | Enable `salt-api` service. Default: `False`.                                                                                                                                                                                                                                                                                                                          |
| `SALT_API_USER`                                                                                                                       | Set username for `salt-api` service. Default: `salt_api`.                                                                                                                                                                                                                                                                                                             |
| `SALT_API_USER_PASS_FILE`                                                                                                             | `SALT_API_USER` password file path. Use this variable to set the path of a file containing the password for the `SALT_API_USER`. Useful to load the password from secrets. Has priority over `SALT_API_USER_PASS`. _Unset_ by default.                                                                                                                                |
| `SALT_API_USER_PASS`                                                                                                                  | `SALT_API_USER` password. Required if `SALT_API_ENABLED` is `True`, `SALT_API_USER` is not empty and `SALT_API_USER_PASS_FILE` is unset. _Unset_ by default.                                                                                                                                                                                                          |
| `SALT_API_CERT_CN`                                                                                                                    | Common name in the request. Default: `localhost`.                                                                                                                                                                                                                                                                                                                     |
| `SALT_API_DISABLE_SSL`                                                                                                                | Disable SSL for the Cherrypy server. **Warning!** When `True`, your salt authentication credentials will be sent in the clear. Default: `False`.                                                                                                                                                                                                                      |
| [`SALT_EXPORTER_ENABLED`](https://kpetremann.github.io/salt-exporter/)                                                                | Enable `salt-exporter` service. Default: `False`.                                                                                                                                                                                                                                                                                                                     |
| `SALT_EXPORTER_DIR`                                                                                                                   | Directory where the `config.yml` file for the `salt-exporter` configuration is looked for. Default: `/home/salt/data/salt-exporter`.                                                                                                                                                                                                                                  |
| [`SALT_EXPORTER_LOG_LEVEL`](https://kpetremann.github.io/salt-exporter/salt-exporter/configuration/#global-parameters)                | The level of `salt-exporter` messages. One of 'debug', 'info', 'warn', 'error', 'fatal', 'panic', 'disabled'. Default: `warn`.                                                                                                                                                                                                                                        |
| `SALT_MINION_ENABLED`                                                                                                                 | Enable `salt-minion` service. Default: `False`.                                                                                                                                                                                                                                                                                                                       |
| `SALT_MINION_ID`                                                                                                                      | Set the id of the `salt-minion` service. Default: `builtin.minion`.                                                                                                                                                                                                                                                                                                   |
| [`SALT_MASTER_SIGN_PUBKEY`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#master-sign-pubkey)                   | Sign the master auth-replies with a cryptographic signature of the master's public key. Possible values: `True` or `False`. Default: `False`.                                                                                                                                                                                                                         |
| [`SALT_MASTER_USE_PUBKEY_SIGNATURE`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#master-use-pubkey-signature) | Instead of computing the signature for each auth-reply, use a pre-calculated signature. This option requires `SALT_MASTER_SIGN_PUBKEY` set to `True`. Possible values: `True` or `False`. Default: `False`.                                                                                                                                                           |
| [`SALT_MASTER_SIGN_KEY_NAME`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#master-sign-key-name)               | The customizable name of the signing-key-pair without suffix. Default: `master_sign`.                                                                                                                                                                                                                                                                                 |
| `SALT_MASTER_SIGN_KEY_FILE`                                                                                                           | The path to the signing-key-pair {pem,pub} without suffixes. The pair will be copied into the pki directory if they don't exists previously. Useful to load the password from secrets. _Unset_ by default.                                                                                                                                                            |
| [`SALT_MASTER_PUBKEY_SIGNATURE`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#master-pubkey-signature)         | The name of the file in the master's `pki` directory that holds the pre-calculated signature of the master's public-key. Default: `master_pubkey_signature`.                                                                                                                                                                                                          |
| `SALT_MASTER_PUBKEY_SIGNATURE_FILE`                                                                                                   | The path of the salt-master public key file with the pre-calculated signature. It will be copied inside the `pki` directory if a file with name `SALT_MASTER_PUBKEY_SIGNATURE` doesn't exist. Useful to load the password from secrets. _Unset_ by default.                                                                                                           |
| `SALT_GPG_PRIVATE_KEY_FILE`                                                                                                           | The path to the GPG private key for GPG renderers. Useful to load the key from secrets. _Unset_ by default.                                                                                                                                                                                                                                                           |
| `SALT_GPG_PUBLIC_KEY_FILE`                                                                                                            | The path to the GPG public key for GPG renderers. Useful to load the key from secrets. _Unset_ by default.                                                                                                                                                                                                                                                            |
| [`SALT_REACTOR_WORKER_THREADS`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#reactor-worker-threads)           | The number of workers for the runner/wheel in the reactor. Default: `10`.                                                                                                                                                                                                                                                                                             |
| [`SALT_WORKER_THREADS`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#worker-threads)                           | The number of threads to start for receiving commands and replies from minions. Default: `5`.                                                                                                                                                                                                                                                                         |
| [`SALT_BASE_DIR`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#file-roots)                                     | The `base` path in `file_roots` to look for `salt` and `pillar` directories. Default: `/home/salt/data/srv`.                                                                                                                                                                                                                                                          |
| [`SALT_CONFS_DIR`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#std-conf_master-default_include)               | The master will automatically include all config files from this directory. Default: `/home/salt/data/config`. When set to something different than the default value, a symlink is created from `SALT_CONFS_DIR` to `/home/salt/data/config`. This is done to simplify the configuration files allowing to use the same configuration files in different containers. |
| [`SALT_SSH_DIR`](https://docs.saltproject.io/en/latest/ref/configuration/master.html#std-conf_master-roster_file)                     | Directory with the `salt-ssh` roster file (`roster`) and the additional roster files used by `salt-api` (`roster.d/`). Default: `/home/salt/data/salt-ssh`.                                                                                                                                                                                                           |
| `SALT_SSH_PYTHON_VERSIONS`                                                                                                            | Space-separated list of Python versions (`MAJOR.MINOR` or `MAJOR.MINOR.PATCH`) to install with `uv` for `salt-ssh` `ssh_ext_alternatives`. See [Targets with Other Python Versions](#targets-with-other-python-versions). Default: _Unset_.                                                                                                                           |

Any parameter not listed in the above table and available in the
following [link](https://docs.saltproject.io/en/latest/ref/configuration/examples.html#configuration-examples-master),
can be set by creating the directory `config` and adding into it a `.conf` file with the desired parameters:

```sh
mkdir config
cat > config/ports.conf << EOF
# The tcp port used by the publisher:
publish_port: 3505
# The port used by the communication interface.
ret_port: 3506
EOF

docker run --name salt_master -d \
    --publish 3505:3505 --publish 3506:3506 \
    --env 'SALT_LOG_LEVEL=info' \
    --volume $(pwd)/roots/:/home/salt/data/srv/ \
    --volume $(pwd)/keys/:/home/salt/data/keys/ \
    --volume $(pwd)/logs/:/home/salt/data/logs/ \
    --volume $(pwd)/config/:/home/salt/data/config/ \
    ghcr.io/cdalvaro/docker-salt-master:latest
```

## 🧑‍🚀 Usage

To test which salt minions are listening the following command can be executed directly from the host machine:

```sh
docker exec -it salt_master salt '*' test.ping
```

Then, you can apply salt states to your minions:

```sh
docker exec -it salt_master salt '*' state.apply [state]
```

## 🧰 Shell Access

For debugging and maintenance purposes you may want to access the container's shell.
If you are using docker version 1.3.0 or higher you can access a running container shell using docker exec command.

```sh
docker exec -it salt_master bash
```

## 💀 Restart Services

You can restart containers services by running the following command:

```sh
docker exec -it salt_master entrypoint.sh app:restart [salt-service]
```

Where `salt-service` is one of: `salt-master` or `salt-api` (if `SALT_API_ENABLED` is set to `True`).

## 🔨 Contributing

Everyone is welcome to contribute to this project, and I really appreciate your support. So don't be shy!

Before you start making changes, read carefully the following notes in order to avoid issues.

> [!WARNING]
> Some tests start and stop a _**non-isolated**_ `salt-minion` instance. So don't run tests locally.
> Tests are automatically executed on GitHub when you push commits to your PR.

## 👏 Credits

Many thanks to:

- [The SaltProject](https://saltproject.io) team for the excellent [salt](https://github.com/saltstack/salt) project.
- [Erwin Dondorp](https://github.com/erwindon) for [SaltGUI](https://github.com/erwindon/SaltGUI), the web interface
  included in the `-gui` images.
- [Kevin Petremann](https://github.com/kpetremann) for [salt-exporter](https://github.com/kpetremann/salt-exporter),
  the Prometheus exporter for Salt events.
- [JetBrains](https://www.jetbrains.com) for their free [OpenSource](https://jb.gg/OpenSourceSupport) license.
- [The Contributors](https://github.com/cdalvaro/docker-salt-master/graphs/contributors) for all the smart code and
  suggestions merged in the project.
- [The Stargazers](https://github.com/cdalvaro/docker-salt-master/stargazers) for showing their support.

<a href="https://www.star-history.com/?repos=cdalvaro%2Fdocker-salt-master&type=date&legend=top-left">
 <picture>
   <source media="(prefers-color-scheme: dark)" srcset="https://api.star-history.com/chart?repos=cdalvaro/docker-salt-master&type=date&theme=dark&legend=top-left&sealed_token=ncXR9Hj8Xj66N25hEeDcXBcgUiTB7lPaJIAaWCZrfXZOGn2uTvYfOdSLLUqOWUalorCe25R2aNgZqCJwCN9u0_UxPd_vxyqMz9yHSpTQ9rgrPmVDZcf_YlTktlUxgg06IrfOU0TCX7J0GcW6EvNUtRB_9Zsfnz6zNyIpKtizpqCyJIdW6kvB0u3UUabE" />
   <source media="(prefers-color-scheme: light)" srcset="https://api.star-history.com/chart?repos=cdalvaro/docker-salt-master&type=date&legend=top-left&sealed_token=ncXR9Hj8Xj66N25hEeDcXBcgUiTB7lPaJIAaWCZrfXZOGn2uTvYfOdSLLUqOWUalorCe25R2aNgZqCJwCN9u0_UxPd_vxyqMz9yHSpTQ9rgrPmVDZcf_YlTktlUxgg06IrfOU0TCX7J0GcW6EvNUtRB_9Zsfnz6zNyIpKtizpqCyJIdW6kvB0u3UUabE" />
   <img alt="Star History Chart" src="https://api.star-history.com/chart?repos=cdalvaro/docker-salt-master&type=date&legend=top-left&sealed_token=ncXR9Hj8Xj66N25hEeDcXBcgUiTB7lPaJIAaWCZrfXZOGn2uTvYfOdSLLUqOWUalorCe25R2aNgZqCJwCN9u0_UxPd_vxyqMz9yHSpTQ9rgrPmVDZcf_YlTktlUxgg06IrfOU0TCX7J0GcW6EvNUtRB_9Zsfnz6zNyIpKtizpqCyJIdW6kvB0u3UUabE" />
 </picture>
</a>

## 📖 References

[![StackOverflow Community][stackoverflow_badge]][stackoverflow_community]
[![Slack Community][slack_badge]][slack_community]
[![Reddit channel][reddit_badge]][subreddit]

- [SaltStack Get Started](https://docs.saltproject.io/en/getstarted/)
- [Salt Table of Contents](https://docs.saltproject.io/en/latest/contents.html)

[reddit_badge]: https://img.shields.io/badge/reddit-saltstack-orange?logo=reddit&logoColor=FF4500&color=FF4500
[subreddit]: https://www.reddit.com/r/saltstack/
[stackoverflow_badge]: https://img.shields.io/badge/stackoverflow-community-orange?logo=stackoverflow&color=FE7A16
[stackoverflow_community]: https://stackoverflow.com/tags/salt-stack
[slack_badge]: https://img.shields.io/badge/slack-@saltstackcommunity-blue.svg?logo=slack&logoColor=4A154B&color=4A154B
[slack_community]: https://saltstackcommunity.herokuapp.com

## 📃 License

This project is available as open source under the terms of the [MIT License](https://opensource.org/licenses/MIT).
