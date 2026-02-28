# Prismatic Perimeter — Local Real MVP Alpine Plan (Synchronous Discovery, PostgreSQL)

**Version**: Alpine 2.0 - Synchronous truthful system
**Target**: STANDALONE local MVP with synchronous discovery and PostgreSQL persistence
**Constraints**: NO Fly.io, NO platform dependencies, NO external API keys required

## MVP Runtime Contract

**Synchronous Discovery**: POST /asset-discovery blocks until discovery completes or fails (max 30s timeout). No "running" status exists. Response contains either completed data or error.

**Error Code Mapping**:
| Code | Meaning | When Returned |
|------|---------|---------------|
| 400 | Bad Request | Malformed input, invalid domain format |
| 404 | Not Found | Resource doesn't exist (GET only) |
| 428 | Precondition Required | No discovery data exists for requested operation |
| 424 | Failed Dependency | Discovery failed due to target unreachability |
| 501 | Not Implemented | Feature not yet available |
| 503 | Service Unavailable | System not ready, DB unavailable |
| 500 | Internal Server Error | Unexpected failure |

**Persistence Guarantees**: All data stored in PostgreSQL. Data survives application restart. No in-memory state for primary data.

**Determinism Rules**: Same domain input produces identical discovery attempt. Ratings computed deterministically from discovery data. No randomization in core logic.

**Canonical Endpoints**:
- `GET /api/v1/health` - Health check (always works)
- `POST /api/v1/asset-discovery` - Start synchronous discovery
- `GET /api/v1/asset-discovery/:id` - Retrieve discovery result
- `GET /api/v1/assets` - List discovered assets
- `POST /api/v1/security-ratings` - Compute rating from discovery
- `GET /api/v1/security-ratings/:domain` - Retrieve existing rating
- `GET /api/openapi` - OpenAPI 3.0 specification
- `GET /api/swaggerui` - Interactive Swagger UI

## Architecture Decisions

1. **STANDALONE Phoenix app** - runs on port 4001 independently
2. **PostgreSQL ONLY** - no ETS for primary data, no GenServer state (except supervision)
3. **Controllers call CORE modules** - PrismaticPerimeterCore.*, not Web.*
4. **Maximum 3 tables**: discoveries, assets, ratings
5. **Built-in Elixir only**: :inet, :ssl, :crypto, Req (for HTTP headers)

## Database Schema (Minimal)

```sql
-- discoveries table
CREATE TABLE discoveries (
  id UUID PRIMARY KEY,
  target VARCHAR(255) NOT NULL,
  status VARCHAR(50) NOT NULL DEFAULT 'completed', -- completed or failed ONLY
  error_message TEXT,
  started_at TIMESTAMP NOT NULL,
  completed_at TIMESTAMP NOT NULL, -- always set (even on failure)
  created_at TIMESTAMP NOT NULL,
  updated_at TIMESTAMP NOT NULL
);

-- assets table
CREATE TABLE assets (
  id UUID PRIMARY KEY,
  discovery_id UUID REFERENCES discoveries(id),
  type VARCHAR(50) NOT NULL, -- dns_record, ip_address, tls_cert, http_header
  value TEXT NOT NULL,
  metadata JSONB,
  discovered_at TIMESTAMP NOT NULL,
  created_at TIMESTAMP NOT NULL,
  updated_at TIMESTAMP NOT NULL
);

-- ratings table
CREATE TABLE ratings (
  id UUID PRIMARY KEY,
  domain VARCHAR(255) NOT NULL,
  discovery_id UUID REFERENCES discoveries(id),
  grade VARCHAR(2), -- A, B, C, D, F
  score INTEGER, -- 300-900
  factors JSONB,
  computed_at TIMESTAMP NOT NULL,
  created_at TIMESTAMP NOT NULL,
  updated_at TIMESTAMP NOT NULL
);
```

## Phase 1: API Truthfulness (P0) - 2 hours

**Goal**: Remove all fake responses, implement explicit failure semantics

### Tasks

1. **Update all controllers** to return proper HTTP status codes per MVP Runtime Contract

2. **Remove ALL hardcoded responses**:
   ```elixir
   # BEFORE (unacceptable)
   def show(conn, %{"discovery_id" => id}) do
     json(conn, %{status: "completed", assets_found: 15})
   end

   # AFTER (Phase 1 acceptable)
   def show(conn, %{"discovery_id" => id}) do
     conn |> put_status(404) |> json(%{error: "Discovery not found"})
   end
   ```

3. **Update OpenAPI spec** to document all failure cases

### Proof Pack

```bash
# All return honest failures
curl -X POST localhost:4001/api/v1/asset-discovery -d '{"target":"test.com"}'
# Expected: 501 {"error": "Not Implemented"}

curl localhost:4001/api/v1/asset-discovery/fake-id
# Expected: 404 {"error": "Not Found"}

curl -X POST localhost:4001/api/v1/security-ratings -d '{"domain":"test.com"}'
# Expected: 428 {"error": "Precondition Required"}
```

### Deliverable

Every endpoint returns explicit failure code. NO fake success.

## Phase 2: Real Discovery Pipeline (P0) - 4 hours

**Goal**: ONE real SYNCHRONOUS discovery path using Elixir built-ins only

### Implementation

```elixir
defmodule PrismaticPerimeterCore.Discovery.Real do
  @doc """
  Performs REAL SYNCHRONOUS discovery using only Elixir built-ins.
  Blocks until complete. NO external API keys required.
  """
  def discover_sync(target) do
    with {:ok, dns_records} <- discover_dns(target),
         {:ok, ips} <- extract_ips(dns_records),
         {:ok, tls_info} <- discover_tls(target),
         {:ok, http_headers} <- discover_http_headers(target) do
      {:ok, %{
        dns: dns_records,
        ips: ips,
        tls: tls_info,
        headers: http_headers,
        status: "completed"
      }}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  defp discover_dns(domain) do
    types = [:a, :aaaa, :mx, :txt, :ns, :cname]

    records = Enum.flat_map(types, fn type ->
      case :inet_res.lookup(String.to_charlist(domain), :in, type) do
        [] -> []
        results -> Enum.map(results, &{type, &1})
      end
    end)

    {:ok, records}
  end

  defp discover_tls(domain) do
    opts = [
      :binary,
      packet: :raw,
      active: false,
      verify: :verify_none
    ]

    with {:ok, socket} <- :ssl.connect(String.to_charlist(domain), 443, opts, 5000),
         {:ok, cert} <- :ssl.peercert(socket),
         :ok <- :ssl.close(socket) do
      {:ok, parse_certificate(cert)}
    else
      _ -> {:ok, nil}  # TLS not available, not an error
    end
  end

  defp discover_http_headers(domain) do
    case Req.head("https://#{domain}", receive_timeout: 5000) do
      {:ok, %{headers: headers}} -> {:ok, headers}
      _ -> {:ok, %{}}  # HTTP not available, not an error
    end
  end
end
```

### Controller Integration (SYNCHRONOUS)

```elixir
def create(conn, %{"target" => target}) do
  # Start discovery record
  discovery = %Discovery{
    id: Ecto.UUID.generate(),
    target: target,
    started_at: DateTime.utc_now()
  }

  # Perform SYNCHRONOUS discovery (blocks here)
  case PrismaticPerimeterCore.Discovery.Real.discover_sync(target) do
    {:ok, results} ->
      # Save completed discovery
      discovery = %{discovery |
        status: "completed",
        completed_at: DateTime.utc_now()
      }

      {:ok, saved} = Repo.insert(discovery)

      # Save assets
      Enum.each(results.dns, fn {type, value} ->
        Repo.insert(%Asset{
          discovery_id: saved.id,
          type: "dns_record",
          value: to_string(value),
          metadata: %{record_type: type}
        })
      end)

      # Return completed discovery WITH assets
      conn
      |> put_status(201)
      |> json(%{
        discovery_id: saved.id,
        status: "completed",
        target: target,
        assets: format_assets(saved.id)
      })

    {:error, reason} ->
      # Save failed discovery
      discovery = %{discovery |
        status: "failed",
        error_message: to_string(reason),
        completed_at: DateTime.utc_now()
      }

      {:ok, saved} = Repo.insert(discovery)

      conn
      |> put_status(424)
      |> json(%{
        error: "Failed Dependency",
        message: "Discovery failed: #{reason}",
        discovery_id: saved.id
      })
  end
end
```

### Proof Pack

```bash
# Real synchronous discovery (blocks until done)
time curl -X POST localhost:4001/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"target": "google.com"}'

# Expected: 201 Created after 3-10 seconds
# {
#   "discovery_id": "550e8400-...",
#   "status": "completed",
#   "target": "google.com",
#   "assets": [
#     {"type": "dns_record", "value": "142.250.80.46"},
#     {"type": "tls_cert", "value": "CN=*.google.com"}
#   ]
# }
```

### Deliverable

POST /asset-discovery returns REAL discovery data after synchronous execution. No async, no "running" status.

## Phase 3: PostgreSQL Persistence (P0) - 3 hours

**Goal**: Add Ecto with PostgreSQL, data survives restart

### Tasks

1. **Add Ecto dependencies** to mix.exs:
   ```elixir
   {:ecto_sql, "~> 3.11"},
   {:postgrex, "~> 0.17"}
   ```

2. **Generate Repo**:
   ```bash
   mix ecto.gen.repo -r PrismaticPerimeterWeb.Repo
   ```

3. **Create migrations**:
   ```bash
   mix ecto.gen.migration create_discoveries
   mix ecto.gen.migration create_assets
   mix ecto.gen.migration create_ratings
   ```

4. **Define schemas** with proper relationships

5. **Wire controllers to Repo** for all operations

### Proof Pack

```bash
# Create discovery
curl -X POST localhost:4001/api/v1/asset-discovery -d '{"target":"test.com"}' | jq -r '.discovery_id'
# Save ID: 550e8400-...

# Stop server (Ctrl-C)
# Start server
iex -S mix phx.server

# Retrieve same discovery - MUST return same data
curl localhost:4001/api/v1/asset-discovery/550e8400-...
# Expected: 200 OK with IDENTICAL data from PostgreSQL
```

### Deliverable

Application restart → data persists in PostgreSQL and is retrievable

## Phase 4: Real Rating Path (P0) - 3 hours

**Goal**: Compute ratings ONLY from persisted discovery data

### Rating Logic

```elixir
defmodule PrismaticPerimeterCore.Rating.Real do
  @doc """
  Computes rating based ONLY on discovered assets.
  NO defaults, NO randomization.
  """
  def compute_rating(discovery_id) do
    case get_discovery_with_assets(discovery_id) do
      nil ->
        {:error, :no_discovery}

      %{status: "failed"} ->
        {:error, :discovery_failed}

      %{assets: []} ->
        {:error, :insufficient_data}

      discovery ->
        score = calculate_score(discovery.assets)
        grade = score_to_grade(score)

        {:ok, %{
          grade: grade,
          score: score,
          factors: analyze_factors(discovery.assets)
        }}
    end
  end

  defp calculate_score(assets) do
    # Real scoring based on actual discovered data
    base_score = 600

    # DNS records present: +50
    dns_score = if has_dns_records?(assets), do: 50, else: 0

    # Valid TLS cert: +100
    tls_score = if has_valid_tls?(assets), do: 100, else: -100

    # Security headers: +50 each (max 150)
    header_score = min(150, count_security_headers(assets) * 50)

    min(900, max(300, base_score + dns_score + tls_score + header_score))
  end

  defp score_to_grade(score) do
    cond do
      score >= 850 -> "A"
      score >= 750 -> "B"
      score >= 600 -> "C"
      score >= 450 -> "D"
      true -> "F"
    end
  end
end
```

### Controller Integration

```elixir
def create(conn, %{"domain" => domain}) do
  # Check for existing completed discovery
  case Repo.get_by(Discovery, target: domain, status: "completed") do
    nil ->
      conn
      |> put_status(428)
      |> json(%{
        error: "Precondition Required",
        message: "No discovery data available. Run asset discovery first."
      })

    discovery ->
      case PrismaticPerimeterCore.Rating.Real.compute_rating(discovery.id) do
        {:ok, rating_data} ->
          # Save to DB
          rating = %Rating{
            domain: domain,
            discovery_id: discovery.id,
            grade: rating_data.grade,
            score: rating_data.score,
            factors: rating_data.factors,
            computed_at: DateTime.utc_now()
          }

          case Repo.insert(rating) do
            {:ok, rating} ->
              conn
              |> put_status(201)
              |> json(rating)
            {:error, _} ->
              conn
              |> put_status(503)
              |> json(%{error: "Service unavailable"})
          end

        {:error, :insufficient_data} ->
          conn
          |> put_status(424)
          |> json(%{
            error: "Failed Dependency",
            message: "Discovery completed but insufficient data for rating"
          })
      end
  end
end
```

### Proof Pack

```bash
# Without discovery
curl -X POST localhost:4001/api/v1/security-ratings -d '{"domain":"never-discovered.com"}'
# Expected: 428 {"error": "Precondition Required"}

# After discovery
curl -X POST localhost:4001/api/v1/asset-discovery -d '{"target":"github.com"}'
# Wait for completion (synchronous)

curl -X POST localhost:4001/api/v1/security-ratings -d '{"domain":"github.com"}'
# Expected: 201 with REAL computed rating based on discovered assets
```

### Deliverable

Security ratings computed ONLY from real discovered data. No discovery = 428 error.

## Phase 5: Optional External Integration (P1) - User-Assisted

Only after Phases 1-4 complete and tested:

1. **Vulnerability scanning** - integrate with NIST NVD API (requires API key)
2. **Threat intelligence** - integrate with AlienVault OTX (requires API key)
3. **Compliance mapping** - map discovered assets to NIS2 requirements
4. **Batch discovery** - accept list of domains
5. **Scheduled monitoring** - cron-based re-discovery

Each requires user-provided API keys and configuration.

## Success Criteria

1. ✅ NO hardcoded responses anywhere
2. ✅ ALL data comes from PostgreSQL
3. ✅ Explicit failure codes when data unavailable (per MVP Runtime Contract)
4. ✅ Real SYNCHRONOUS discovery using built-in Elixir
5. ✅ Data survives application restart
6. ✅ Swagger accurately reflects runtime behavior
7. ✅ Can run completely offline (no external deps for Phases 1-4)
8. ✅ POST /asset-discovery blocks until complete (no "running" status)
9. ✅ Deterministic rating computation from discovery data

## Anti-Patterns to Avoid

❌ Returning fake data to "look complete"
❌ Default values when data missing
❌ Random score generation
❌ In-memory state as primary storage
❌ Async discovery with "running" status (MVP is SYNCHRONOUS)
❌ Hiding failures behind success responses
❌ Task.start() or async patterns in MVP

## Testing Commands

```bash
# Phase 1: Truthfulness
curl -X POST localhost:4001/api/v1/asset-discovery -d '{"target":"test.com"}'
# Expected: 501 Not Implemented

# Phase 2: Real Discovery (synchronous)
curl -X POST localhost:4001/api/v1/asset-discovery -d '{"target":"google.com"}'
# Expected: 201 with completed discovery and assets[] after 3-10s

# Phase 3: Persistence
curl localhost:4001/api/v1/asset-discovery/{id}
# Restart server
curl localhost:4001/api/v1/asset-discovery/{id}
# Expected: Same data

# Phase 4: Real Ratings
curl -X POST localhost:4001/api/v1/security-ratings -d '{"domain":"google.com"}'
# Expected: 201 with computed rating from discovery data
```

See `LOCAL_SWAGGER_E2E_TESTS.md` for complete test suite.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
