# Beatstore VPS deployment incident and recovery guide

**December 2, 2026 · Toronto time**

Codex restarted the PostgreSQL 18 `main` service directly on the production Hetzner VPS. The VPS itself had already rebooted. Codex also added a persistent systemd setting on the VPS so PostgreSQL starts after Docker during boot.

## Why a previously working deployment failed

PostgreSQL runs on the VPS, and Rails runs inside Docker. Rails reaches PostgreSQL at `172.17.0.1:5432`. That address belongs to the Docker bridge, a private network interface Docker creates on the VPS.

1. At **10:52 p.m.**, the VPS rebooted. During startup PostgreSQL tried to listen on `172.17.0.1` before Docker had created the address. PostgreSQL logged `Cannot assign requested address` and continued running with only its localhost listeners.
2. At **11:02 p.m.**, the new Rails container tried to connect during `db:prepare`. Nothing was listening at the address Rails used, so it received `Connection refused` and exited. Kamal reported a health-check timeout after the container failed to start.
3. At **11:05 p.m.**, Codex added the startup dependency and restarted PostgreSQL once Docker's bridge was available. PostgreSQL opened the listener at `172.17.0.1:5432`. The existing Rails release recovered on its next container restart.

The earlier Buildx error happened at a different step. The local SSH agent was empty, and the deployment key was passphrase-protected. Loading the key into a temporary agent let Buildx reach the remote builder. The subsequent deployment got past the build and reached Rails startup.

## What changed on the VPS

Codex created `/etc/systemd/system/postgresql@18-main.service.d/10-docker-bridge.conf` with the following contents.

```ini
[Unit]
Wants=docker.service
After=docker.service
```

`Wants=` asks systemd to start Docker when it starts this PostgreSQL cluster. `After=` makes systemd wait for Docker's startup before starting the cluster. Codex then ran `systemctl daemon-reload` to load the setting and `systemctl restart postgresql@18-main.service` to reopen the listener.

Rails successfully ran `SELECT 1` from the existing production container. The origin returned HTTP 200 for both `/up` and the homepage. The public command-line request received a Cloudflare challenge. The startup dependency was verified in systemd, and its behavior has yet to be checked on a subsequent VPS reboot. Release `447dea5` remained stopped at the end of the incident.

## What to check if it happens again

Run these commands on the VPS after connecting over SSH.

```bash
ip -4 -brief addr show docker0
sudo pg_lsclusters
sudo ss -ltn 'sport = :5432'
pg_isready -h 172.17.0.1 -p 5432
```

Expect `docker0` to show `172.17.0.1/16`, PostgreSQL's `18 main` cluster to show `online`, and `pg_isready` to report `accepting connections`. If the cluster is online and only localhost appears in the listener list, inspect the current boot's PostgreSQL logs.

```bash
sudo journalctl -b -u postgresql@18-main.service --no-pager
sudo tail -n 50 /var/log/postgresql/postgresql-18-main.log
systemctl show -p After -p Wants -p DropInPaths postgresql@18-main.service
```

If the logs show the same bind error and `docker0` now has the expected address, restart the cluster and recheck the listener. A restart briefly interrupts database connections.

```bash
sudo systemctl restart postgresql@18-main.service
pg_isready -h 172.17.0.1 -p 5432
```

Once PostgreSQL accepts connections, retry the intended release and check that Kamal marks it healthy. If you use `./bin/deploy` without options, it checks out `main` before deploying.

## How to remove the startup dependency

On the VPS, remove the file created during the incident and reload systemd.

```bash
sudo rm -- /etc/systemd/system/postgresql@18-main.service.d/10-docker-bridge.conf
sudo systemctl daemon-reload
```

This removes the startup ordering. PostgreSQL can continue using its current listeners until the service next starts.
