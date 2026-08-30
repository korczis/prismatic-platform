# Colima — Local Docker Daemon Backend

> 🇨🇿 **Tento dokument popisuje, jak lokálně provozovat Docker daemon přes Colima místo Docker
> Desktop.** Colima běží lehkou Lima VM a vystavuje standardní `docker`-kompatibilní socket/context
> — všechny existující `docker`/`docker-compose` příkazy v tomto repozitáři fungují beze změny.

**Status**: Recommended local Docker backend for this repository
**Replaces**: Docker Desktop (and, on Linux, a native `dockerd` install if you prefer a
sandboxed/rootless setup)
**Does NOT replace**: the `docker` / `docker-compose` CLI — every `docker-compose*.yml` and
`Dockerfile` in this repo is used exactly as before

---

## Why Colima

Docker Desktop is a heavyweight GUI application with licensing terms that don't fit every use
case, a slower cold start, and macOS-specific quirks (menu-bar app lifecycle, Rosetta toggle)
that this repo's scripts used to special-case. Colima is a small CLI that:

- Starts a Lima-managed Linux VM and runs `dockerd` inside it
- Automatically creates and activates a `colima` Docker CLI context — `docker`/`docker-compose`
  keep working unmodified, pointed at Colima's socket instead of Docker Desktop's
- Is scriptable (`colima start`/`stop`/`status`/`delete`), so there's no GUI app to babysit
- Supports the same knobs teams actually need: CPU/memory/disk sizing, `--vm-type=vz` (Apple
  Silicon native virtualization) with `--vz-rosetta` for x86/amd64 emulation, Kubernetes, and
  multiple named profiles

## Install

```bash
# macOS
brew install colima docker docker-compose docker-buildx

# Linux (Debian/Ubuntu example)
sudo apt-get install docker.io docker-compose-v2
brew install colima   # Homebrew on Linux, or see https://github.com/abiosoft/colima#installation
```

## Start / stop

```bash
colima start                              # default profile, sane defaults
colima start --cpu 4 --memory 8 --disk 60 # tune resources
colima start --vm-type=vz --vz-rosetta    # Apple Silicon: native VM + x86 emulation

colima status                             # is it running?
colima stop                               # stop the VM (state preserved)
colima delete                             # nuke the VM (fresh start next time)
```

`just colima-start` / `just colima-stop` / `just colima-status` wrap the same commands. Service
recipes that talk to `docker-compose` (`just services-start`, `just wt-*` service helpers,
`scripts/start-services.sh`) call a shared `ensure_colima` preflight first (see
`scripts/lib/common.sh`), so Colima is started automatically if it's installed but not running.

## Verifying the switch

```bash
docker context ls        # `colima` context should be active (marked with *)
docker info               # should succeed once Colima is running
docker-compose up -d postgres redis meilisearch   # unchanged from before
```

## Known friction points to watch for

These are the specific things that behaved differently under Docker Desktop and are worth a
quick smoke test if something that used to work stops working:

- **`host.docker.internal`** — used by `docker-compose.observability.yml`'s Prometheus scrape
  config to reach the host from inside a container. Recent Colima/Lima versions resolve this out
  of the box; if it doesn't resolve, use the VM's gateway IP instead (`colima ssh -- ip route`)
  or pass `--dns-host` at `colima start`.
- **`/var/run/docker.sock`** — mounted by the falco/watchtower/cadvisor containers in
  `docker-compose.observability.yml` / `docker-compose.monitoring.yml`, and by
  `.gitlab-ci/container-security.yml`'s `DOCKER_HOST`. Colima activates a `docker` CLI context
  rather than always symlinking `/var/run/docker.sock`; if a tool hardcodes that path instead of
  respecting the active context, point it at Colima's real socket:
  `docker context inspect colima -f '{{.Endpoints.docker.Host}}'`.
- **BuildKit cache mounts** — `Dockerfile` and `Dockerfile.production` rely on BuildKit
  `--mount=type=cache`. Colima's `dockerd` supports BuildKit the same as Docker Desktop; no
  changes needed, but if a build looks like it isn't using the cache, confirm
  `DOCKER_BUILDKIT=1` (default in recent Docker CLI versions).

## What was NOT changed

- **CI/CD** (`.gitlab-ci.yml`, `.gitlab-ci/container-security.yml`, `.github/workflows/*`) runs
  on GitLab SaaS / GitHub-hosted runners with their own Docker-in-Docker — unrelated to a
  developer's local backend, so nothing there changed for this migration.
- Every `docker-compose*.yml` and `Dockerfile` in the repo — they only ever talked to "whatever
  `docker` CLI/daemon is active," which is exactly what Colima provides.

## References

- Local scripts updated for this migration: `scripts/lib/common.sh` (`ensure_colima`/
  `require_colima`), `scripts/ci/local-ci-doctor.sh`, `scripts/start-services.sh`,
  `scripts/setup.sh`, `scripts/deploy/docker-local.sh`, `scripts/setup-local-gitlab-runner.sh`,
  `perimeter_standalone/scripts/start-db.sh`
- [docs/ci/LOCAL_RUNNER.md](../ci/LOCAL_RUNNER.md) — local GitLab Runner config, now Colima-aware
- [Colima project](https://github.com/abiosoft/colima)
