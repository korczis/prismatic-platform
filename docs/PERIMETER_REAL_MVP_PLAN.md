# Prismatic Perimeter - Real MVP Execution Plan (No Mocks)

**Generated**: 2026-02-02
**Principle**: Truth > Prettiness, Explicit Failure > Fake Success
**Target**: Standalone Fly.io Deployment with REAL Functionality

---

## Phase 0: Truth & Wiring Readiness Assessment (Day 1)

### 0.1 Identify Minimum Real Pipeline

**Discovery Path Requirements**:
- DNS resolution (via Elixir's `:inet` or `PrismaticOsintNetwork.DNS`)
- Basic port scanning (TCP connect scan minimum)
- SSL certificate fetching (via `:ssl` module)
- HTTP header analysis (via `Req` or `HTTPoison`)

**Rating Path Requirements**:
- Asset inventory from discovery
- Risk scoring based on real findings
- Persistence for historical comparison

### 0.2 Identify Minimum Persistence

**Critical State to Persist**:
```elixir
# Discovery State
%{
  discovery_id => %{
    domain: String.t(),
    started_at: DateTime.t(),
    status: :pending | :running | :completed | :failed,
    assets: map(),
    error: nil | term()
  }
}

# Rating State
%{
  {domain, timestamp} => %{
    score: integer(),
    grade: atom(),
    factors: map()
  }
}

# Monitor Registry
%{
  monitor_id => %{
    domain: String.t(),
    pid: pid() | nil,
    last_check: DateTime.t()
  }
}
```

### 0.3 Blocking Dependencies Audit

| Dependency | Required For | Can Work Without? | Fallback Strategy |
|------------|--------------|-------------------|-------------------|
| DNS Resolution | Asset Discovery | NO | Use Elixir `:inet` |
| OSINT API Keys | Threat Intel | YES | Return explicit "no API key" error |
| PostgreSQL | Long-term Storage | YES | ETS for MVP |
| Redis | Caching | YES | GenServer state |
| Meilisearch | Search | YES | Not needed for MVP |

### 0.4 Explicit Failure Points

Define where system MUST fail explicitly instead of returning fake data:

1. **No DNS resolution**: `{:error, :dns_resolution_failed}`
2. **No API keys**: `{:error, :missing_api_key, service}`
3. **Storage unavailable**: `{:error, :storage_unavailable}`
4. **Service timeout**: `{:error, :service_timeout, service}`

---

## Phase 1: Minimal REAL Backbone (Days 2-3)

### 1.1 Wire ONE Discovery Path End-to-End

**File**: `apps/prismatic_perimeter_web/lib/perimeter_web/controllers/asset_discovery_controller.ex`

```elixir
defmodule PrismaticPerimeterWeb.AssetDiscoveryController do
  alias PrismaticPerimeterWeb.AttackSurface.Monitor
  alias PrismaticPerimeterWeb.Storage.DiscoveryStore  # New ETS wrapper

  def create(conn, %{"target" => target} = params) do
    # REAL discovery with explicit failure
    case Monitor.discover(target, params) do
      {:ok, surface} ->
        discovery_id = generate_discovery_id()

        # Persist to ETS
        :ok = DiscoveryStore.save(discovery_id, %{
          target: target,
          status: "completed",
          surface: surface,
          started_at: DateTime.utc_now()
        })

        conn
        |> put_status(:created)
        |> json(%{
          discovery_id: discovery_id,
          target: target,
          status: "completed",
          assets_found: count_assets(surface),
          assets: format_assets(surface)
        })

      {:error, reason} ->
        # EXPLICIT FAILURE - no fake data
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          error: "Discovery failed",
          reason: inspect(reason),
          target: target
        })
    end
  end

  def show(conn, %{"discovery_id" => discovery_id}) do
    # REAL lookup with explicit not found
    case DiscoveryStore.get(discovery_id) do
      {:ok, discovery} ->
        conn
        |> put_status(:ok)
        |> json(format_discovery(discovery))

      {:error, :not_found} ->
        conn
        |> put_status(:not_found)
        |> json(%{error: "Discovery not found", discovery_id: discovery_id})
    end
  end
end
```

### 1.2 Wire ONE Rating Path End-to-End

**File**: `apps/prismatic_perimeter_web/lib/perimeter_web/controllers/security_rating_controller.ex`

```elixir
defmodule PrismaticPerimeterWeb.SecurityRatingController do
  alias PrismaticPerimeterWeb.Reporting.SecurityRating
  alias PrismaticPerimeterWeb.Storage.RatingStore

  def create(conn, %{"domain" => domain} = params) do
    # REAL rating calculation
    case SecurityRating.calculate(domain, params) do
      {:ok, rating} ->
        # Persist for history
        :ok = RatingStore.save(domain, rating)

        conn
        |> put_status(:ok)
        |> json(format_rating(rating))

      {:error, :no_surface_data} ->
        # Must discover first
        conn
        |> put_status(:precondition_required)
        |> json(%{
          error: "No attack surface data available",
          domain: domain,
          action_required: "Run asset discovery first"
        })

      {:error, reason} ->
        conn
        |> put_status(:service_unavailable)
        |> json(%{
          error: "Rating calculation failed",
          reason: inspect(reason)
        })
    end
  end
end
```

### 1.3 Minimal Storage Layer (ETS)

**File**: `apps/prismatic_perimeter_web/lib/prismatic_perimeter/storage/discovery_store.ex`

```elixir
defmodule PrismaticPerimeterWeb.Storage.DiscoveryStore do
  @moduledoc "Minimal ETS-based storage for discoveries"

  use GenServer

  @table_name :discovery_store

  def start_link(_opts) do
    GenServer.start_link(__MODULE__, [], name: __MODULE__)
  end

  def init(_) do
    # Create ETS table - survives process crashes
    :ets.new(@table_name, [
      :set,
      :public,
      :named_table,
      read_concurrency: true,
      write_concurrency: true
    ])

    {:ok, %{}}
  end

  def save(discovery_id, data) do
    :ets.insert(@table_name, {discovery_id, data, DateTime.utc_now()})
    :ok
  end

  def get(discovery_id) do
    case :ets.lookup(@table_name, discovery_id) do
      [{^discovery_id, data, _timestamp}] -> {:ok, data}
      [] -> {:error, :not_found}
    end
  end

  def list(limit \\ 100) do
    @table_name
    |> :ets.tab2list()
    |> Enum.take(limit)
    |> Enum.map(fn {id, data, ts} ->
      Map.merge(data, %{discovery_id: id, stored_at: ts})
    end)
  end
end
```

### 1.4 Explicit Failure Semantics

**Update all controllers to follow this pattern**:

```elixir
# GOOD - Explicit failure
case real_service_call() do
  {:ok, result} -> json(conn, result)
  {:error, reason} ->
    conn
    |> put_status(appropriate_http_status(reason))
    |> json(%{error: humanize_error(reason)})
end

# BAD - Hidden failure
result = fake_successful_response()
json(conn, result)
```

---

## Phase 2: Expand Coverage (Days 4-5)

### 2.1 Additional Endpoints (Only After Phase 1 Works)

Priority order for wiring:

1. ✅ Asset Discovery (Phase 1)
2. ✅ Security Rating (Phase 1)
3. ⬜ Compliance Assessment
4. ⬜ Risk Scoring
5. ⬜ Vulnerabilities

### 2.2 Environment Configuration

**File**: `config/runtime.exs`

```elixir
config :prismatic_perimeter_web,
  # DNS fallback when OSINT not available
  dns_resolver: System.get_env("DNS_RESOLVER", "8.8.8.8"),

  # API keys (optional for MVP, explicit failure if missing)
  virustotal_api_key: System.get_env("VIRUSTOTAL_API_KEY"),
  shodan_api_key: System.get_env("SHODAN_API_KEY"),

  # Storage (ETS for MVP, PostgreSQL later)
  storage_backend: :ets,

  # Explicit failure mode
  fail_on_missing_deps: true
```

### 2.3 Health Check with Real Status

```elixir
def health(conn, _params) do
  health_status = %{
    status: "healthy",
    services: %{
      discovery: check_discovery_service(),
      rating: check_rating_service(),
      storage: check_storage_backend(),
      external_apis: check_external_apis()
    },
    warnings: collect_warnings()
  }

  status_code = if all_healthy?(health_status), do: :ok, else: :service_unavailable

  conn
  |> put_status(status_code)
  |> json(health_status)
end

defp check_external_apis do
  %{
    virustotal: has_api_key?(:virustotal),
    shodan: has_api_key?(:shodan),
    # Show what's actually configured
  }
end
```

---

## Phase 3: Deployment Preparation (Day 6)

### 3.1 Dockerfile for Standalone Deployment

```dockerfile
FROM elixir:1.15-alpine AS builder

# No need for Node.js if we're API-only
RUN apk add --no-cache build-base git

WORKDIR /app

# Copy only what's needed
COPY mix.exs mix.lock ./
COPY config config
COPY apps/prismatic_perimeter_web apps/prismatic_perimeter_web

# Explicitly exclude apps we don't need for MVP
RUN mix deps.get --only prod
RUN MIX_ENV=prod mix compile
RUN MIX_ENV=prod mix release perimeter

FROM alpine:3.18

RUN apk add --no-cache libstdc++ openssl ncurses-libs

WORKDIR /app

COPY --from=builder /app/_build/prod/rel/perimeter ./

EXPOSE 4000

CMD ["bin/perimeter", "start"]
```

### 3.2 Fly.toml Configuration

```toml
app = "prismatic-perimeter"
primary_region = "iad"

[build]
  dockerfile = "Dockerfile.perimeter"

[env]
  PHX_HOST = "prismatic-perimeter.fly.dev"
  PORT = "4000"
  FAIL_ON_MISSING_DEPS = "true"

[http_service]
  internal_port = 4000
  force_https = true

  [http_service.concurrency]
    type = "connections"
    hard_limit = 25
    soft_limit = 20

[[services]]
  protocol = "tcp"
  internal_port = 4000

  [[services.ports]]
    port = 80
    handlers = ["http"]

  [[services.ports]]
    port = 443
    handlers = ["tls", "http"]

[deploy]
  release_command = "bin/perimeter eval 'PrismaticPerimeterWeb.Release.migrate'"
```

### 3.3 Deployment Checklist

```bash
# Pre-deployment verification
mix test --only integration
mix credo --strict
mix dialyzer

# Check explicit failure paths
curl http://localhost:4000/api/v1/asset-discovery \
  -X POST \
  -H "Content-Type: application/json" \
  -d '{"target": "example.com"}'
# Should return REAL data or EXPLICIT error

# Deploy
fly deploy --app prismatic-perimeter

# Verify deployment
fly logs --app prismatic-perimeter
curl https://prismatic-perimeter.fly.dev/api/health
```

---

## Success Criteria

### Phase 0 (Day 1)
- [x] All fake responses identified
- [x] Minimum dependencies documented
- [x] Failure points defined

### Phase 1 (Days 2-3)
- [ ] Asset discovery returns REAL DNS data or explicit error
- [ ] Security rating calculates from REAL data or explicit error
- [ ] ETS storage persists discovery results
- [ ] No hardcoded responses remain in wired endpoints

### Phase 2 (Days 4-5)
- [ ] Additional endpoints wired (no mocks)
- [ ] Environment configuration complete
- [ ] Health check reflects real service status

### Phase 3 (Day 6)
- [ ] Deploys to Fly.io successfully
- [ ] Returns real data for configured services
- [ ] Returns explicit errors for missing dependencies
- [ ] Swagger UI reflects actual behavior

---

## Anti-Patterns to Avoid

❌ **DO NOT**:
- Return successful responses with fake data
- Hide service failures behind mock responses
- Use MockScanner for production endpoints
- Implement "temporary" fake responses
- Create elaborate mock data generators

✅ **ALWAYS**:
- Return real data or explicit failure
- Make dependencies visible in health checks
- Fail fast when services unavailable
- Use ETS/PostgreSQL for real persistence
- Deploy only what actually works

---

## Notes

This plan prioritizes TRUTH over appearance. The system will:

1. Work with minimal real functionality rather than extensive fake functionality
2. Explicitly report what's not working rather than pretending everything works
3. Build incrementally on real foundations rather than replacing mocks later
4. Deploy to Fly.io with honest capabilities rather than a demo facade

The MVP will be less feature-complete but 100% real. This is the correct trade-off for production deployment.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
