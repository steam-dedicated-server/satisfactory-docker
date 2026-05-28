<p align="center">
  <img src="satisfactory-logo.jpg" alt="Satisfactory" width="460" />
</p>

# Satisfactory Dedicated Server

High-performance, container-first dedicated server for [Satisfactory](https://www.satisfactorygame.com/).

- Multi-stage Docker image (Ubuntu 24.04, lean runtime layer)
- Pre-warmed `steamcmd` → first `install` only pays for the game `app_update`
- `tini` as PID 1 → clean signal forwarding, no zombies, real graceful shutdown
- Anonymous Steam download — no account, no 2FA, no realm keys
- HTTPS API healthcheck → catches "process up, API frozen" (pure-stdlib Python)
- Single modular `sat` CLI (`install` / `update` / `run` / `backup` / `health` / `settings`)
- INI files generated from env vars on every start (`Engine` / `Game` / `GameUserSettings` / `Scalability` / `ServerSettings`)
- Production-tuned Docker Compose for a beefy host (6 vCPU / 16 GB RAM)
- Kustomize-based Kubernetes bundle (single-node tested)
- `public` / `experimental` branch toggle via one env var

> Derived from [`indifferentbroccoli/satisfactory-server-docker`](https://github.com/indifferentbroccoli/satisfactory-server-docker)
> (GPL-3.0) — the upstream project's INI templates and CLI flag selection
> were the starting point. The container layout, `sat` CLI, healthcheck
> protocol, and Kubernetes bundle follow the blueprint extracted from
> [`steam-dedicated-server/last-oasis-docker`](https://github.com/steam-dedicated-server/last-oasis-docker).
>
> Not affiliated with Coffee Stain Studios. Use at your own risk.

---

## Quick start — Docker Compose (single server)

```bash
# 1. Grab the compose file
curl -fLO https://raw.githubusercontent.com/steam-dedicated-server/satisfactory-docker/main/compose/docker-compose.yml

# 2. Optional — tune MAX_PLAYERS / BRANCH / ports in the `environment` block
$EDITOR docker-compose.yml

# 3. Download game files (anonymous Steam — no account needed)
docker compose --profile maintenance run --rm install

# 4. Start the server
docker compose up -d server

# Day-to-day
docker compose ps                                    # health
docker compose logs -f server                        # tail
docker compose --profile maintenance run --rm update # update game
docker compose --profile maintenance run --rm backup # tar.gz of save data
docker compose down                                  # stop
```

Or use the bundled `Makefile`:

```bash
make install   # download / install
make up        # start
make logs      # tail
make backup    # backup
make down      # stop
```

First connection from the in-game **Server Manager** asks for an admin
password — set it there, not in env. Your save data, blueprints, and
the password live on the persistent volume.

---

## Repo layout

```
.
├── docker/
│   ├── Dockerfile             # multi-stage Ubuntu 24.04
│   └── healthcheck.py         # HTTPS /api/v1 HealthCheck (pure Python)
├── scripts/
│   ├── sat                    # main CLI dispatcher
│   └── lib/
│       ├── common.sh          # logging, retry, traps
│       ├── config.sh          # env loading / validation
│       ├── steam.sh           # steamcmd wrappers (+ branch handling)
│       ├── server.sh          # server lifecycle
│       ├── settings.sh        # INI generation from env (envsubst)
│       └── backup.sh          # save backup
├── config/
│   ├── defaults.env           # baked-in defaults
│   ├── server.example.env     # user config template
│   └── templates/             # 5 INI templates (envsubst'd at start)
├── compose/
│   ├── docker-compose.yml         # single-server (primary)
│   └── docker-compose.multi.yml   # multi-server skeleton
├── k8s/                       # kustomize bundle (see k8s/README.md)
│   ├── kustomization.yaml
│   ├── pvc.yaml
│   ├── install-job.yaml
│   ├── deployment.yaml
│   ├── backup-cronjob.yaml
│   └── secret.example.yaml
├── .github/workflows/
│   ├── ci.yml                 # shellcheck + hadolint + yamllint + build smoke test
│   └── release.yml            # GHCR publish on v*.*.* tags
├── Makefile
├── LICENSE                    # GPL-3.0 (matches upstream)
└── README.md
```

---

## Configuration

Every key has a default — there are **no required env vars**. Tune
the ones you care about and ignore the rest.

### Common knobs

| Variable               | Default                       | Purpose                                                              |
|------------------------|-------------------------------|----------------------------------------------------------------------|
| `BRANCH`               | `public`                      | `public` or `experimental` (passed as `app_update -beta`)            |
| `MAX_PLAYERS`          | `4`                           | Player slot cap                                                      |
| `GAME_PORT`            | `7777`                        | UDP game + TCP HTTPS API                                             |
| `RELIABLE_PORT`        | `7778`                        | TCP reliable-messaging channel                                       |
| `SERVER_IP`            | `0.0.0.0`                     | Bind address inside the container                                    |
| `STEAM_USER`           | `anonymous`                   | Satisfactory works fine anonymously                                  |
| `GENERATE_SETTINGS`    | `true`                        | If `false`, keep hand-edited INI files (MAX_PLAYERS still applied)   |
| `AUTO_PAUSE`           | `True`                        | Pause when no players connected                                      |
| `AUTO_SAVE_ON_DISCONNECT` | `True`                     | Save when the last player disconnects                                |
| `INSTALL_DIR`          | `/mnt/steam/satisfactory`     | Install path inside the volume                                       |
| `BACKUP_DIR`           | `/mnt/steam/backups`          | Tarball destination                                                  |
| `HEALTHCHECK_TIMEOUT`  | `5`                           | Seconds for the HTTPS probe                                          |
| `SAT_LOG_LEVEL`        | `info`                        | `debug` for verbose                                                  |
| `SAT_MIN_MEMORY_GB`    | `12`                          | Soft-warn threshold at server start                                  |

### Advanced INI tunables

Engine / Game / Scalability bandwidth and timing knobs are exposed as
env vars too — see [`config/server.example.env`](config/server.example.env)
for the full list with sensible defaults. Most operators never touch them.

Sources of values, in increasing precedence:

1. `config/defaults.env` (baked into image)
2. `config/server.env` or `$SAT_CONFIG_FILE` (if present)
3. Compose `environment:` block / K8s `Secret` / shell env

---

## Performance tuning at a glance

| Knob                          | Where                          | Effect                                                |
|-------------------------------|--------------------------------|-------------------------------------------------------|
| `seccomp:unconfined`          | compose `security_opt`         | mandatory — steamcmd uses blocked syscalls            |
| `cap_add: SYS_NICE`           | compose `cap_add`              | renice -5 wins scheduler conflicts on busy hosts      |
| `nofile=1048576`              | compose `ulimits`              | high-FD UE5 server + Steam SDK                        |
| `tmpfs /tmp:512m`             | compose `tmpfs`                | UE5 caches in /tmp; tmpfs avoids volume IO            |
| `cpus`, `memory` limits       | compose `deploy.resources`     | caps a runaway server, keeps host responsive          |
| Pre-warmed steamcmd           | `Dockerfile` build stage       | first runtime `install` is much faster                |
| Multi-stage build             | `Dockerfile`                   | lean runtime layer, fast rebuilds                     |
| BuildKit cache mounts         | `Dockerfile`                   | re-builds skip apt + steamcmd download                |
| HTTPS API healthcheck         | `docker/healthcheck.py`        | catches "process up, API frozen" failures             |
| `tini` as PID 1               | `Dockerfile` ENTRYPOINT        | proper signal forwarding, no zombies                  |
| `stop_grace_period: 60s`      | compose                        | flush saves before SIGKILL                            |

Recommended host: **6 vCPU / 16 GB RAM / 40 GB SSD / 100 Mbps**.

UE5 cold-boot can take 2–4 minutes — the Compose healthcheck and the
K8s `startupProbe` both budget for it (`start_period: 300s`,
`failureThreshold: 60`).

---

## Healthcheck

[`docker/healthcheck.py`](docker/healthcheck.py) POSTs the unauthenticated
`HealthCheck` function to the server's HTTPS management API on
`HEALTHCHECK_HOST:GAME_PORT` (default `127.0.0.1:7777`) with a 5-second
timeout. Self-signed TLS, so verification is disabled — we're asserting
the API responds, not the cert's identity.

The container is marked **unhealthy** after three consecutive failures —
paired with `restart: unless-stopped`, Docker recycles a hung server
automatically.

---

## Settings generation

By default the server compiles five INI files into
`FactoryGame/Saved/Config/LinuxServer/` on every start from templates in
[`config/templates/`](config/templates/), using `envsubst` to substitute
env vars. Files generated:

| File                       | Purpose                                                    |
|----------------------------|------------------------------------------------------------|
| `Engine.ini`               | UE5 plugin paths + network rate caps                       |
| `Game.ini`                 | GameNetworkManager bandwidth + GameSession timeouts        |
| `GameUserSettings.ini`     | FactoryGame user settings + scalability groups             |
| `Scalability.ini`          | NetworkQuality@3 bandwidth                                 |
| `ServerSettings.ini`       | mAutoPause + mAutoSaveOnDisconnect                         |

To preserve hand-edits, set `GENERATE_SETTINGS=false`. `MAX_PLAYERS` is
still applied in-place to `Game.ini` either way, so player-cap changes
don't need a full re-generate.

Re-render manually without restarting: `docker compose exec server sat settings`.

---

## Multi-server on one host

Use [`compose/docker-compose.multi.yml`](compose/docker-compose.multi.yml)
as a starting point. Each `server-NN` runs on a distinct port pair AND a
distinct volume — Satisfactory writes saves to a fixed path under `$HOME`,
so sharing a volume between servers would clobber worlds. Per-server
volumes cost extra disk (game files duplicated) but keep saves isolated.

Each Satisfactory server wants 12–16 GB RAM, so two servers ≈ 32 GB host.

---

## Kubernetes

```bash
# 1. Create the namespace
kubectl create namespace satisfactory

# 2. Render your Secret from the template (optional — every key
#    has a default in defaults.env)
cp k8s/secret.example.yaml k8s/secret.yaml
$EDITOR k8s/secret.yaml
kubectl -n satisfactory apply -f k8s/secret.yaml

# 3. Apply the bundle
kubectl -n satisfactory apply -k k8s/

# 4. Watch
kubectl -n satisfactory logs -f job/satisfactory-install
kubectl -n satisfactory get pods -w
kubectl -n satisfactory logs -f deploy/satisfactory-server
```

`Deployment` runs with `hostNetwork: true` so the game ports come
straight off the node's IP. Startup / liveness / readiness probes all
use the same HTTPS healthcheck.

See [`k8s/README.md`](k8s/README.md) for the full guide (day-2 ops,
branch switching, multi-realm layouts, teardown).

---

## Releases

Cut a SemVer release and `release.yml` publishes to GHCR:

```bash
git tag v0.1.0
git push origin v0.1.0
```

Published tags: `0.1.0`, `0.1`, `latest`. Images include SBOM and SLSA
provenance attestation.

---

## Credits

Built on the shoulders of [`indifferentbroccoli/satisfactory-server-docker`](https://github.com/indifferentbroccoli/satisfactory-server-docker)
— the upstream project that figured out the Satisfactory INI key list,
template substitution flow, MaxPlayers patcher, and the `FactoryServer.sh`
CLI flag set. This repo is a structural rewrite onto the
[`last-oasis-docker`](https://github.com/steam-dedicated-server/last-oasis-docker)
blueprint (sat CLI, multi-stage Dockerfile, K8s bundle); the underlying
Satisfactory knowledge and INI conventions are theirs.

## License

GPL-3.0 — see [LICENSE](LICENSE).
Original work © indifferentbroccoli and contributors, also under GPL-3.0.
