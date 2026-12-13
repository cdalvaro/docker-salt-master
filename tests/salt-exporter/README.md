# Salt Exporter Tests

Checks:

- **salt-exporter with default configuration** - Starts the container with `SALT_EXPORTER_ENABLED=True`, the built-in minion enabled, and a mounted `roots` directory with a `top.sls` that applies a single successful state, and verifies that:
  - supervisord reports `salt-exporter` as `RUNNING`.
  - The metrics endpoint responds on port `2112`.
  - `salt_health_minions_total` is `1` once the built-in minion is accepted (the keys directory is read through `pki-dir`).
  - `salt_new_job_total` includes the `test.ping` job, and `salt_responses_total` includes a successful response from the built-in minion (the event bus is read through `ipc-file`).
  - `salt_function_status` is `1` for the built-in minion after a successful `state.highstate` (the highstate results are parsed).

- **salt-exporter with custom configuration** - Starts the container with a mounted `salt-exporter/config.yml` that sets `listen-port: 2113` and with `SALT_EXPORTER_LOG_LEVEL=info`, and verifies that:
  - supervisord reports `salt-exporter` as `RUNNING`.
  - The metrics endpoint responds on port `2113`.
  - The `salt-exporter` log contains the `info` message `exposing metrics on :2113/metrics`.
