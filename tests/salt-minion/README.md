# Salt Minion Tests

Checks:

- **Built-in minion running** - Starts the container with `SALT_MINION_ENABLED=True` and verifies that:
  - The `salt-minion` process is running inside the container.
  - The minion does not change the address of its master after starting. With `localhost` as its master, it started with `::1` where the container has IPv6, and it took about 50 seconds to connect.
  - `test.version` returns the expected Salt version for the minion.

- **Built-in minion with signed keys** - Starts the container with `SALT_MINION_ENABLED=True`, `SALT_MASTER_SIGN_PUBKEY=true` (in lowercase, as Docker Compose passes an unquoted `True`), `SALT_MASTER_USE_PUBKEY_SIGNATURE=True`, and a mounted empty keys directory, and verifies that:
  - The minion keys directory (`keys/<SALT_MINION_ID>/`) is created inside the mounted keys volume.
  - `test.ping` returns `True` for the built-in minion.

- **Built-in minion with custom configuration** - Starts the container reusing the previous keys and a mounted `minion_config` directory containing a custom `pyenv.conf`, and verifies that:
  - `test.ping` still returns `True` (keys are correctly reused).
  - The private key is still only readable by its owner, with an id that starts with `minions`.
  - `config.get pyenv.root` returns the custom path defined in `pyenv.conf`.

- **Built-in minion with keys from secrets** - Starts the container with `SALT_MINION_KEY_FILE` pointing to a key pair only readable by root, without mounting the keys directory, and verifies that:
  - The keys in `keys/<SALT_MINION_ID>/` match the secret.
  - `test.ping` returns `True` for the built-in minion.

- **Reserved ids** - Starts the container with ids that are the name of a file or a directory that the master keeps in the keys directory (`minions`, `ssh`, `generated`, `master.pem`, `master_sign.pub` and `master_pubkey_signature`), and verifies that:
  - The container exits with an error that says the id is reserved.
