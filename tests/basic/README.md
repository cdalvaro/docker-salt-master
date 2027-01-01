# Basic Tests

Checks performed by `tests/basic/test.sh`:

- **container started** - Verifies that the container starts with a custom `PUID` and a read-only volume with files that belong to the user `1000`.
- **salt-master configuration placeholders** - Verifies that `/etc/salt/master` does not contain unrendered `{{...}}` placeholders.
- **salt-minion configuration placeholders** - Verifies that `/etc/salt/minion` does not contain unrendered `{{...}}` placeholders.
- **3rd-party formulas** - Verifies that formula directories are added to `file_roots` in alphabetical order, that special characters in their names are escaped, and that names with control characters are ignored and can not modify the master configuration.
- **salt-master version** - Verifies that the installed `salt-master` version matches the expected `SALT_VERSION`.
- **salt-minion version** - Verifies that the installed `salt-minion` version matches the expected `SALT_VERSION`.
- Version checks preserve RC numbers and packaging revisions such as `3008.3-1`. For an RC, only zero-distance Git metadata (`-0-g<hash>` or `+0.g<hash>`) is ignored; a different RC, revision, or later development build is rejected.
- **salt-minion not running by default** - Confirms that `salt-minion` is not started automatically inside the container.
- **salt-exporter not running by default** - Confirms that `salt-exporter` is not started automatically inside the container.
- **salt-minion connectivity** - Starts an external `salt-minion` and verifies it can ping the master (`test.ping`).
- **salt home permissions** - Checks that the `${SALT_HOME}` directory is owned by the `salt` user and group.
- **salt home files owner** - Checks that the files that the image creates in `${SALT_HOME}` (`.profile`, `.bashrc` and `.bash_logout`) are owned by the `salt` user and group with a custom `PUID`.
- **salt user id** - Verifies that the UID of the `salt` user inside the container matches the host `PUID`.
- **salt group id** - Verifies that the GID of the `salt` group inside the container matches the host `PGID`.
- **log files permissions** - Verifies that the existing and new log files in `logs/salt` have mode `640`.
- **no ubuntu user inside the container** - Confirms that the `ubuntu` system user is not present inside the container.
- **no ubuntu group inside the container** - Confirms that the `ubuntu` system group is not present inside the container.
