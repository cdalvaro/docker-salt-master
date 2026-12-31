# Healthcheck Tests

Checks:

- The container starts properly with Docker health check options configured (`--health-cmd`, `--health-start-period`, `--health-interval`, `--health-timeout`, `--health-retries`).
- Running `/usr/local/sbin/healthcheck` manually inside the container exits successfully.
- The container health status is `healthy` while `salt-master` is running.
- The health check does not publish any job to the minions.
- Running `/usr/local/sbin/healthcheck` fails when `salt-master` is running but does not respond.
- After stopping `salt-master` via `supervisorctl` and waiting for the health check to cycle, the container health status becomes `unhealthy`.
