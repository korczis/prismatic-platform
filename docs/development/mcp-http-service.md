# MCP HTTP Service — kanonický local workflow

> 🇨🇿 **Účel**: jak spustit Prismatic Platform jako reálnou lokální MCP/API službu, vystavit MCP HTTP API přes `prismatic_api`, vygenerovat `.mcp.json` pro Claude Code a sledovat skutečné zdraví prostřednictvím `mix prismatic.mcp.doctor`.
>
> Tato verze pokrývá Fázi 1–7 mise *Productize MCP/API service* (ARCHER SUPREME 2026-05-12).

## TL;DR

```bash
# 1. doctor — co máme, co chybí
mix prismatic.mcp.doctor

# 2. install — vygenerovat .mcp.json (HTTP mode, read_only profile)
mix prismatic.mcp.install --mode http --profile read_only

# 3. start API se zapnutým MCP HTTP surface
START_PRISMATIC_API=true API_SERVICE_ENABLED=true mix phx.server

# 4. ověřit, že server je živý
curl http://127.0.0.1:4004/.well-known/mcp
curl http://127.0.0.1:4004/api/mcp/describe
curl http://127.0.0.1:4004/api/openapi  | jq '.paths | keys | map(select(test("mcp")))'
```

## HTTP surface (`prismatic_api`)

Všechny routy registruje `PrismaticApi.Controllers.McpController`. Pipeline `:mcp` aplikuje token-bearer auth, pokud je nastavena env proměnná `PRISMATIC_MCP_TOKEN` (jinak no-op pro loopback dev).

| Metoda | Cesta | Účel |
|--------|-------|------|
| `GET`  | `/api/mcp/describe` | Server info, protokolová verze, capability map, endpoint catalog, auth descriptor |
| `GET`  | `/api/mcp/health`   | Stav daemonu, executoru, audit-logu, počet tools (HTTP 200/206/503) |
| `GET`  | `/api/mcp/tools`    | Tool catalog. Query: `?category=<atom>&read_only=true` |
| `POST` | `/api/mcp/exec`     | Spuštění jednoho toolu. Body: `{"tool": "<name>", "arguments": {...}}` |
| `POST` | `/api/mcp/jsonrpc`  | JSON-RPC 2.0 passthrough do `Prismatic.MCP.Server.handle_request/1` |
| `GET`  | `/api/mcp/events`   | SSE stream — zatím není zapojen; vrací `501` s `canonical_alternatives` |
| `GET`  | `/.well-known/mcp`  | Discovery manifest s absolutními URL pro každý transport |
| `GET`  | `/mcp.json`         | Připravený MCP klient config (HTTP server entry) |
| `GET`  | `/api/openapi`      | Plná OpenAPI 3.0 specifikace včetně všech `/api/mcp/*` cest |
| `GET`  | `/api/swaggerui`    | Interaktivní Swagger UI vč. MCP operací (tag: `mcp`) |

## Mix tasky (`prismatic_mcp`)

| Task | Co dělá |
|------|---------|
| `mix prismatic.mcp.doctor` | 12 kontrol: moduly, tool registry, daemon, PID file, env vars, token, profile, `.mcp.json`, router. Exit non-zero při FAIL. Vyšel `--json` pro CI. |
| `mix prismatic.mcp.generate_config` | Vytvoří `.mcp.json` (stdio nebo http transport). Flagy: `--mode`, `--profile`, `--base-url`, `--token`, `--cwd`, `--service-name`, `--output`, `--stdout`, `--force`, `--env-pass`. |
| `mix prismatic.mcp.install` | Orchestrátor: zavolá `generate_config` + volitelně OS service (`--service launchd|systemd|none`) + finální `doctor`. |
| `mix mcp.stdio` | Stdio transport (Claude Code spawne tento mix task přímo). NEZMĚNĚNO touto misí. |
| `mix mcp.daemon {start|stop|status|...}` | Lifecycle existujícího daemonu. NEZMĚNĚNO touto misí. |

## Env switche

| Env | Default | Význam |
|-----|---------|--------|
| `PRISMATIC_MCP_TOKEN` | (unset) | Pokud nastaven, `/api/mcp/*` vyžaduje `Authorization: Bearer <token>`. Konstantní srovnání (`Plug.Crypto.secure_compare/2`). |
| `PRISMATIC_MCP_PROFILE` | `read_only` | `read_only` blokuje mutating/dangerous tooly na úrovni controlleru (HTTP 403 `PROFILE_READ_ONLY`). `full_access` povolí všechny tooly v rámci scope. |
| `PRISMATIC_MCP_BIND` | `127.0.0.1` | Sdíleno mezi `derive_base_url/0` v mix taskech a generate_config defaultem. |
| `PRISMATIC_MCP_ALLOW_EXTERNAL` | (unset) | Default = vynucené loopback-only. `=true` nebo `=1` povolí non-loopback klienty (zaloguje warning při každém requestu). Enforced by `McpLoopbackGuard` plug. |
| `PRISMATIC_MCP_RATE_LIMIT` | (unset = enabled) | `=false` nebo `=0` vypne rate limit plug (test mód). |
| `PRISMATIC_MCP_RATE_LIMIT_PER_MIN` | `100` | Per-klient token bucket budget za minutu. |
| `PRISMATIC_MCP_PORT` | `4004` (přes `API_PORT`) | HTTP port pro generated mcp.json baseUrl. |
| `PRISMATIC_MCP_PID_FILE` | `/tmp/prismatic-mcp.pid` | PID file daemonu (doctor kontroluje, zda je živý). |
| `PRISMATIC_MCP_ENABLED` | (unset) | Plánovaný master switch pro daemon (existující kód jen sleduje `MCP_DISABLED`). |
| `START_PRISMATIC_API` | (unset) | Zapne supervision tree `prismatic_api` (jinak prázdný stub). Existující flag, ne nový. |
| `API_SERVICE_ENABLED` | (unset) | Doplňující flag — viz `apps/prismatic_api/lib/prismatic_api/application.ex`. |

## Security model

Pipeline `:mcp` aplikuje **tři vrstvy** v tomto pořadí (`apps/prismatic_api/lib/prismatic_api/router.ex`):

1. **`McpLoopbackGuard`** — odmítne každý request z non-loopback IP, pokud není `PRISMATIC_MCP_ALLOW_EXTERNAL=true`. Loopback = `127.0.0.0/8` nebo `::1`. HTTP 403 `EXTERNAL_BIND_DENIED`.
2. **`McpTokenAuth`** — no-op pokud `PRISMATIC_MCP_TOKEN` není nastaven (loopback dev). Jinak vyžaduje `Authorization: Bearer <token>`. HTTP 401 `MISSING_BEARER` nebo `INVALID_TOKEN`. Konstantní srovnání přes `Plug.Crypto.secure_compare/2`.
3. **`McpRateLimit`** — per-IP (nebo per-token-hash pokud auth aktivní) token bucket přes existující `PrismaticApi.Security.RateLimiter`. Default 100 req/min. Fail-open pokud RateLimiter GenServer není naživu. HTTP 429 `RATE_LIMITED` s `Retry-After` hlavičkou.

Defense-in-depth chování:

- **Default (no env vars)**: loopback-only + no token + read_only profile → bezpečný pro lokální dev.
- **Production**: nastavit `PRISMATIC_MCP_TOKEN` + `PRISMATIC_MCP_PROFILE=full_access` POUZE u plně důvěryhodných klientů. Klient musí poslat `Authorization: Bearer <token>`.
- **Externí přístup**: `PRISMATIC_MCP_ALLOW_EXTERNAL=true` MUSÍ být nastaveno explicitně — žádný silent default.
- **Profile gate**: i s `full_access` profilem může executor stále odmítnout `dangerous?: true` tool, pokud `source != :internal` (viz `apps/prismatic_mcp/lib/prismatic/mcp/executor.ex`).
- **Discovery vs. auth**: `/.well-known/mcp` a `/mcp.json` zůstávají bez auth záměrně — klient potřebuje zjistit, KDE auth je, než ho použije.

## Daemon lifecycle (single-instance lock)

`Prismatic.MCP.Daemon.init/1` (`apps/prismatic_mcp/lib/prismatic/mcp/daemon.ex`) volá `acquire_pid_lock/1`:

- **PID file neexistuje** → vytvořit + zapsat aktuální OS PID.
- **PID file existuje, ukazuje na živý proces** → `init/1` vrací `{:stop, {:already_running, pid}}` — druhý daemon se odmítne spustit.
- **PID file existuje, ale proces je mrtvý (stale)** → log warning, smazat starý soubor, znovu vzít lock.
- **PID file existuje s nečitelným obsahem** → log warning, smazat, znovu vzít lock.

Liveness check používá `kill -0 <pid>` (OS-level signal probe, nezasáhne proces). Test coverage v `apps/prismatic_mcp/test/integration/daemon_integration_test.exs` (stale PID + unreadable content).

## OpenAPI integrace

Cesty `/api/mcp/*`, `/.well-known/mcp`, `/mcp.json` jsou definovány v `PrismaticApi.Spec.McpPaths` a slučují se s auto-discovered cestami v `PrismaticApi.Spec.ApiSpec.build_paths/1`. MCP-specific component schemas (9× `Mcp*`) jsou napojeny v `build_common_schemas/0`. Operace nesou tag `"mcp"`.

## Co tato mise NEZMĚNILA

- `mix mcp.stdio` (stdio transport): netknuto — Claude Code pojede dál bez úprav configu.
- `mix mcp.daemon`: netknuto — install/start/stop/status fungují stejně.
- `Prismatic.MCP.Server.handle_request/1`: netknuto — JSON-RPC passthrough z HTTP routy používá stejnou stateless funkci jako stdio loop.
- `Prismatic.MCP.Executor.execute/3`: netknuto — kontrolér mu předává jen `source: :http` + `caller`.
- Orphan reaper, parent watchdog, audit log: beze změny.

## Otevřené stopy (post-mise backlog)

- `/api/mcp/events` SSE transport (vrací 501 + canonical alternatives) — zapojit přes `Plug.Conn.chunk/2` až bude PubSub topic ustálený.
- 10 pre-existujících daemon integration tests timeout in `on_exit` (async race; `GenServer.stop` dvakrát). Vyžaduje `async: false` v `apps/prismatic_mcp/test/integration/daemon_integration_test.exs:14`.
- `prismatic_osint_core` PubSub double-boot bug — momentálně řešeno `auto_start: false` v `config/test.auto_start.exs`. Properly fix: aplikovat conditional guard pattern z `prismatic/application.ex:386` na `prismatic_osint_core/application.ex:62`.

## Reference

- Controller: `apps/prismatic_api/lib/prismatic_api/controllers/mcp_controller.ex`
- Security plugs:
  - `apps/prismatic_api/lib/prismatic_api/plugs/mcp_loopback_guard.ex`
  - `apps/prismatic_api/lib/prismatic_api/plugs/mcp_token_auth.ex`
  - `apps/prismatic_api/lib/prismatic_api/plugs/mcp_rate_limit.ex`
- OpenAPI paths: `apps/prismatic_api/lib/prismatic_api/spec/mcp_paths.ex`
- Config generator: `apps/prismatic_mcp/lib/prismatic/mcp/config_generator.ex`
- Mix tasks: `apps/prismatic_mcp/lib/mix/tasks/prismatic.mcp.{doctor,generate_config,install}.ex`
- Daemon lock: `apps/prismatic_mcp/lib/prismatic/mcp/daemon.ex` (`acquire_pid_lock/1`)
- Router scope: `apps/prismatic_api/lib/prismatic_api/router.ex` (scope `/api/mcp`, pipeline `:mcp`)
- Tests:
  - `apps/prismatic_api/test/prismatic_api/controllers/mcp_controller_test.exs` (15)
  - `apps/prismatic_api/test/prismatic_api/plugs/mcp_security_test.exs` (11)
  - `apps/prismatic_mcp/test/prismatic_mcp/config_generator_test.exs` (13)
  - `apps/prismatic_mcp/test/integration/daemon_integration_test.exs` (stale-PID + unreadable)
