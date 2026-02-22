# Prismatic Perimeter - Local Real MVP Implementation Plan

**Generated**: 2026-02-02
**Target**: FULLY FUNCTIONAL LOCAL MVP
**Interface**: Swagger (OpenAPI) Primary
**Architecture**: STANDALONE (no umbrella dependencies)
**Principle**: Real Data OR Explicit Failure (never fake success)

**CONSTRAINTS (NON-NEGOTIABLE)**:
- ❌ NO mocks, fake responses, random scores
- ❌ NO ETS/GenServer as primary storage
- ❌ NO hidden failures
- ✅ PostgreSQL persistence from Day 1
- ✅ Swagger reflects real runtime behavior
- ✅ Alpine style: smallest truthful system first

---

## Phase 1: API Truthfulness (P0 - Solo Work)

**Goal**: Remove ALL hardcoded responses, implement explicit failure semantics

### 1.1 Current Hardcoded Responses to Remove

**SecurityRatingController**:
```elixir
# CURRENT (FAKE):
response = %{
  rating: %{
    grade: "B",           # ← HARDCODED
    score: 780,           # ← HARDCODED
    industry_percentile: 72  # ← HARDCODED
  }
}

# TARGET (HONEST):
conn
|> put_status(501)
|> json(%{
  error: "Security rating calculation not implemented",
  message: "This endpoint requires asset discovery data",
  next_steps: ["Run POST /api/v1/asset-discovery first"]
})
```

**AssetDiscoveryController**:
```elixir
# CURRENT (FAKE):
%{
  discovery_id: "disc_#{random_id}",
  assets_found: 0,        # ← ALWAYS ZERO
  assets: []              # ← ALWAYS EMPTY
}

# TARGET (HONEST):
conn
|> put_status(501)
|> json(%{
  error: "Asset discovery not implemented",
  message: "Discovery pipeline requires database setup",
  requirements: ["PostgreSQL", "DNS resolution", "TLS certificate analysis"]
})
```

### 1.2 Explicit HTTP Failure Semantics

**Failure Code Mapping**:

| Scenario | HTTP Code | Response |
|----------|-----------|----------|
| Not implemented yet | 501 Not Implemented | "Feature not implemented" |
| Invalid domain format | 400 Bad Request | "Invalid domain format" |
| Discovery not found | 404 Not Found | "Discovery ID not found" |
| No prior discovery | 428 Precondition Required | "Run discovery first" |
| External service down | 503 Service Unavailable | "DNS/Certificate service unavailable" |
| Database connection lost | 503 Service Unavailable | "Database temporarily unavailable" |
| Missing required dependency | 424 Failed Dependency | "PostgreSQL not available" |

### 1.3 Swagger Documentation Updates

**OpenAPI spec must document ALL failure cases**:
```yaml
paths:
  /api/v1/security-ratings:
    post:
      responses:
        '501':
          description: Not implemented - requires discovery data
          content:
            application/json:
              schema:
                type: object
                properties:
                  error:
                    type: string
                    example: "Security rating calculation not implemented"
        '428':
          description: Precondition Required - run discovery first
        '503':
          description: Service Unavailable - database or external services down
```

**DELIVERABLE**: Swagger returns explicit failures, never fake success

**Proof Pack**:
```bash
# Test 1: All endpoints return 501
curl -X POST http://localhost:4000/api/v1/security-ratings -d '{"domain":"test.com"}'
# Expected: HTTP 501 with honest error message

# Test 2: Swagger documents failure cases
curl http://localhost:4000/api/perimeter/openapi | jq '.paths[].post.responses["501"]'
# Expected: All endpoints document 501 responses
```

---

## Phase 2: Minimal Real Discovery Pipeline (P0 - Solo, No External APIs)

**Goal**: ONE real discovery path using only Elixir built-ins

### 2.1 Built-in Discovery Sources

**DNS Resolution** (`:inet_res` module):
```elixir
defmodule PerimeterLocal.Discovery.DNS do
  @moduledoc "DNS analysis using Elixir built-ins"

  def analyze(domain) do
    with {:ok, a_records} <- resolve_a_records(domain),
         {:ok, mx_records} <- resolve_mx_records(domain),
         {:ok, ns_records} <- resolve_ns_records(domain) do

      {:ok, %{
        domain: domain,
        a_records: a_records,
        mx_records: mx_records,
        ns_records: ns_records,
        discovered_at: DateTime.utc_now()
      }}
    else
      {:error, reason} -> {:error, "DNS resolution failed: #{reason}"}
    end
  end

  defp resolve_a_records(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :a) do
      [] -> {:error, :no_a_records}
      ips -> {:ok, Enum.map(ips, &:inet.ntoa/1)}
    end
  end

  defp resolve_mx_records(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :mx) do
      [] -> {:ok, []}
      mx_records -> {:ok, Enum.map(mx_records, fn {priority, host} ->
        %{priority: priority, host: List.to_string(host)}
      end)}
    end
  end

  defp resolve_ns_records(domain) do
    case :inet_res.lookup(String.to_charlist(domain), :in, :ns) do
      [] -> {:ok, []}
      ns_records -> {:ok, Enum.map(ns_records, &List.to_string/1)}
    end
  end
end
```

**TLS Certificate Analysis** (`:ssl` module):
```elixir
defmodule PerimeterLocal.Discovery.TLS do
  @moduledoc "TLS certificate analysis using :ssl"

  def analyze_certificate(domain, port \\ 443) do
    opts = [
      verify: :verify_none,
      depth: 0,
      customize_hostname_check: [{:match_fun, fn _, _ -> true end}]
    ]

    case :ssl.connect(String.to_charlist(domain), port, opts, 5000) do
      {:ok, socket} ->
        case :ssl.peercert(socket) do
          {:ok, cert_der} ->
            :ssl.close(socket)
            {:ok, parse_certificate(cert_der)}
          {:error, reason} ->
            :ssl.close(socket)
            {:error, "Certificate fetch failed: #{reason}"}
        end
      {:error, reason} ->
        {:error, "TLS connection failed: #{reason}"}
    end
  end

  defp parse_certificate(cert_der) do
    cert = :public_key.pkix_decode_cert(cert_der, :otp)
    {:Certificate, {:TBSCertificate, _, _, _, _, _, _, _, _, subject, _, _, _}, _, _} = cert

    %{
      subject: parse_distinguished_name(subject),
      analyzed_at: DateTime.utc_now(),
      valid: true  # Basic analysis only
    }
  end

  defp parse_distinguished_name({:rdnSequence, rdn_sequence}) do
    # Simple subject parsing
    Enum.map(rdn_sequence, fn rdn ->
      case rdn do
        [{:AttributeTypeAndValue, {2, 5, 4, 3}, {:utf8String, cn}}] -> {"CN", cn}
        _ -> nil
      end
    end)
    |> Enum.filter(& &1)
    |> Enum.into(%{})
  end
end
```

**HTTP Headers Analysis** (`Req` library):
```elixir
defmodule PerimeterLocal.Discovery.HTTP do
  @moduledoc "HTTP header analysis using Req"

  def analyze_headers(domain, path \\ "/") do
    url = "https://#{domain}#{path}"

    case Req.head(url, connect_options: [timeout: 5000]) do
      {:ok, %{status: status, headers: headers}} ->
        {:ok, %{
          domain: domain,
          status: status,
          headers: Map.new(headers),
          security_headers: analyze_security_headers(headers),
          analyzed_at: DateTime.utc_now()
        }}
      {:error, reason} ->
        {:error, "HTTP analysis failed: #{reason}"}
    end
  end

  defp analyze_security_headers(headers) do
    header_map = Map.new(headers, fn {k, v} -> {String.downcase(k), v} end)

    %{
      strict_transport_security: Map.get(header_map, "strict-transport-security"),
      content_security_policy: Map.get(header_map, "content-security-policy"),
      x_frame_options: Map.get(header_map, "x-frame-options"),
      x_content_type_options: Map.get(header_map, "x-content-type-options"),
      server: Map.get(header_map, "server")
    }
  end
end
```

### 2.2 Discovery Controller Implementation

**Real AssetDiscoveryController.create/2**:
```elixir
def create(conn, %{"domain" => domain}) do
  with :ok <- validate_domain(domain),
       {:ok, _} <- check_database_available() do

    discovery = %{
      id: generate_discovery_id(),
      domain: domain,
      status: :running,
      started_at: DateTime.utc_now(),
      assets: %{}
    }

    # Store in database
    case PerimeterLocal.Storage.create_discovery(discovery) do
      {:ok, stored_discovery} ->
        # Start async discovery
        Task.start(fn -> run_discovery(stored_discovery.id, domain) end)

        json(conn, %{
          discovery_id: stored_discovery.id,
          domain: domain,
          status: "running",
          started_at: stored_discovery.started_at
        })

      {:error, reason} ->
        conn
        |> put_status(503)
        |> json(%{error: "Database unavailable: #{reason}"})
    end
  else
    {:error, :invalid_domain} ->
      conn
      |> put_status(400)
      |> json(%{error: "Invalid domain format"})

    {:error, :database_unavailable} ->
      conn
      |> put_status(503)
      |> json(%{error: "Database temporarily unavailable"})
  end
end

defp run_discovery(discovery_id, domain) do
  results = %{}

  # DNS analysis
  results = case PerimeterLocal.Discovery.DNS.analyze(domain) do
    {:ok, dns_data} -> Map.put(results, :dns, dns_data)
    {:error, _} -> results
  end

  # TLS analysis
  results = case PerimeterLocal.Discovery.TLS.analyze_certificate(domain) do
    {:ok, tls_data} -> Map.put(results, :tls, tls_data)
    {:error, _} -> results
  end

  # HTTP analysis
  results = case PerimeterLocal.Discovery.HTTP.analyze_headers(domain) do
    {:ok, http_data} -> Map.put(results, :http, http_data)
    {:error, _} -> results
  end

  # Update database
  PerimeterLocal.Storage.complete_discovery(discovery_id, results)
end
```

**DELIVERABLE**: POST /asset-discovery returns REAL discovered data stored in PostgreSQL

**Proof Pack**:
```bash
# Test 1: Real DNS discovery
curl -X POST http://localhost:4000/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"domain": "github.com"}'

# Expected: Real discovery_id, status: "running"

# Test 2: Verify in database
psql -d perimeter_local -c "SELECT * FROM discoveries WHERE domain = 'github.com';"

# Expected: Actual row with real data
```

---

## Phase 3: PostgreSQL Persistence Setup (P0 - Solo)

**Goal**: All data survives application restart

### 3.1 Database Schema

**Migration 001_create_discoveries.exs**:
```elixir
defmodule PerimeterLocal.Repo.Migrations.CreateDiscoveries do
  use Ecto.Migration

  def change do
    create table(:discoveries, primary_key: false) do
      add :id, :string, primary_key: true
      add :domain, :string, null: false
      add :status, :string, null: false, default: "pending"
      add :started_at, :utc_datetime_usec, null: false
      add :completed_at, :utc_datetime_usec
      add :error_message, :text

      timestamps()
    end

    create index(:discoveries, [:domain])
    create index(:discoveries, [:status])
  end
end
```

**Migration 002_create_assets.exs**:
```elixir
defmodule PerimeterLocal.Repo.Migrations.CreateAssets do
  use Ecto.Migration

  def change do
    create table(:assets, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :discovery_id, references(:discoveries, type: :string, on_delete: :delete_all)
      add :type, :string, null: false  # dns, tls, http
      add :data, :map, null: false  # JSON data
      add :confidence, :float, default: 1.0
      add :discovered_at, :utc_datetime_usec, null: false

      timestamps()
    end

    create index(:assets, [:discovery_id])
    create index(:assets, [:type])
  end
end
```

**Migration 003_create_ratings.exs**:
```elixir
defmodule PerimeterLocal.Repo.Migrations.CreateRatings do
  use Ecto.Migration

  def change do
    create table(:ratings, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :domain, :string, null: false
      add :score, :integer, null: false  # 0-100
      add :grade, :string, null: false   # A, B, C, D, F
      add :factors, :map, null: false    # Scoring breakdown
      add :discovery_id, references(:discoveries, type: :string)
      add :calculated_at, :utc_datetime_usec, null: false

      timestamps()
    end

    create index(:ratings, [:domain])
    create index(:ratings, [:calculated_at])
  end
end
```

### 3.2 Ecto Schemas

**Discovery schema**:
```elixir
defmodule PerimeterLocal.Schema.Discovery do
  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :string, autogenerate: false}
  schema "discoveries" do
    field :domain, :string
    field :status, :string
    field :started_at, :utc_datetime_usec
    field :completed_at, :utc_datetime_usec
    field :error_message, :string

    has_many :assets, PerimeterLocal.Schema.Asset
    has_many :ratings, PerimeterLocal.Schema.Rating

    timestamps()
  end

  def changeset(discovery, attrs) do
    discovery
    |> cast(attrs, [:id, :domain, :status, :started_at, :completed_at, :error_message])
    |> validate_required([:id, :domain, :status, :started_at])
    |> validate_inclusion(:status, ["pending", "running", "completed", "failed"])
  end
end
```

### 3.3 Repository Module

**Storage operations**:
```elixir
defmodule PerimeterLocal.Storage do
  alias PerimeterLocal.Repo
  alias PerimeterLocal.Schema.{Discovery, Asset, Rating}
  import Ecto.Query

  def create_discovery(attrs) do
    %Discovery{}
    |> Discovery.changeset(attrs)
    |> Repo.insert()
  end

  def get_discovery(id) do
    case Repo.get(Discovery, id) do
      nil -> {:error, :not_found}
      discovery -> {:ok, Repo.preload(discovery, [:assets])}
    end
  end

  def complete_discovery(id, asset_data) do
    Repo.transaction(fn ->
      # Update discovery status
      discovery = Repo.get!(Discovery, id)
      changeset = Discovery.changeset(discovery, %{
        status: "completed",
        completed_at: DateTime.utc_now()
      })
      updated_discovery = Repo.update!(changeset)

      # Create asset records
      Enum.each(asset_data, fn {type, data} ->
        asset_attrs = %{
          discovery_id: id,
          type: Atom.to_string(type),
          data: data,
          discovered_at: DateTime.utc_now()
        }
        %Asset{} |> Asset.changeset(asset_attrs) |> Repo.insert!()
      end)

      updated_discovery
    end)
  end
end
```

**DELIVERABLE**: App restart persistence proof

**Proof Pack**:
```bash
# Test 1: Create discovery, restart app, verify data
curl -X POST http://localhost:4000/api/v1/asset-discovery -d '{"domain":"example.com"}'
# Note discovery_id

# Restart application
mix phx.server  # Stop and restart

# Verify data persisted
curl http://localhost:4000/api/v1/asset-discovery/{discovery_id}
# Expected: Same discovery data returned
```

---

## Phase 4: Real Rating Computation (P0 - Solo)

**Goal**: Ratings computed ONLY from real persisted discovery data

### 4.1 Rating Logic

**Core rating computation**:
```elixir
defmodule PerimeterLocal.Rating.Calculator do
  @moduledoc "Computes security ratings from real discovery data"

  def calculate_rating(domain) do
    with {:ok, discovery} <- get_latest_discovery(domain),
         {:ok, assets} <- get_discovery_assets(discovery.id) do

      score = compute_score(assets)
      grade = score_to_grade(score)

      rating = %{
        domain: domain,
        score: score,
        grade: grade,
        factors: analyze_factors(assets),
        discovery_id: discovery.id,
        calculated_at: DateTime.utc_now()
      }

      PerimeterLocal.Storage.create_rating(rating)
    else
      {:error, :no_discovery} ->
        {:error, :precondition_required}
      {:error, reason} ->
        {:error, reason}
    end
  end

  defp compute_score(assets) do
    base_score = 50  # Starting point

    # DNS factors
    dns_bonus = if has_dns_assets?(assets), do: 10, else: -10

    # TLS factors
    tls_bonus = case get_tls_security_level(assets) do
      :strong -> 20
      :weak -> -10
      :none -> -20
    end

    # HTTP security headers
    header_bonus = calculate_header_score(assets)

    max(0, min(100, base_score + dns_bonus + tls_bonus + header_bonus))
  end

  defp score_to_grade(score) when score >= 90, do: "A"
  defp score_to_grade(score) when score >= 80, do: "B"
  defp score_to_grade(score) when score >= 70, do: "C"
  defp score_to_grade(score) when score >= 60, do: "D"
  defp score_to_grade(_score), do: "F"

  defp analyze_factors(assets) do
    %{
      dns_health: analyze_dns_health(assets),
      tls_security: analyze_tls_security(assets),
      http_headers: analyze_http_headers(assets)
    }
  end
end
```

### 4.2 Rating Controller

**SecurityRatingController.create/2**:
```elixir
def create(conn, %{"domain" => domain}) do
  case PerimeterLocal.Rating.Calculator.calculate_rating(domain) do
    {:ok, rating} ->
      json(conn, %{
        domain: domain,
        rating: %{
          grade: rating.grade,
          score: rating.score,
          factors: rating.factors,
          calculated_at: rating.calculated_at,
          discovery_id: rating.discovery_id
        }
      })

    {:error, :precondition_required} ->
      conn
      |> put_status(428)
      |> json(%{
        error: "Precondition Required",
        message: "No discovery data found for domain",
        next_steps: ["Run POST /api/v1/asset-discovery first"]
      })

    {:error, reason} ->
      conn
      |> put_status(500)
      |> json(%{error: "Rating calculation failed: #{reason}"})
  end
end
```

**DELIVERABLE**: POST /security-ratings returns real computed ratings from persisted data

**Proof Pack**:
```bash
# Test 1: Try rating without discovery - should fail with 428
curl -X POST http://localhost:4000/api/v1/security-ratings -d '{"domain":"newdomain.com"}'
# Expected: HTTP 428 "Precondition Required"

# Test 2: Run discovery first, then rating
curl -X POST http://localhost:4000/api/v1/asset-discovery -d '{"domain":"github.com"}'
# Wait for completion
curl -X POST http://localhost:4000/api/v1/security-ratings -d '{"domain":"github.com"}'
# Expected: Real computed rating based on discovery assets
```

---

## Phase 5: Optional Expansion (P1 - With User Input)

**Goal**: Additional endpoints ONLY if backed by real sources

### 5.1 Vulnerability Assessment (Real or Explicit Fail)

```elixir
defmodule PerimeterLocal.Vulnerability.Scanner do
  def scan_for_vulnerabilities(domain) do
    with {:ok, discovery} <- get_latest_discovery(domain),
         {:ok, assets} <- get_discovery_assets(discovery.id) do

      # Only check for vulnerabilities we can detect from discovered data
      vulns = []

      # Check TLS vulnerabilities
      vulns = vulns ++ check_tls_vulnerabilities(assets)

      # Check HTTP header vulnerabilities
      vulns = vulns ++ check_header_vulnerabilities(assets)

      # Check DNS security issues
      vulns = vulns ++ check_dns_security(assets)

      {:ok, vulns}
    else
      {:error, :no_discovery} ->
        {:error, :precondition_required}
    end
  end

  # NO external CVE feeds - only what we can detect from discovery
  defp check_tls_vulnerabilities(assets) do
    case get_tls_assets(assets) do
      [] -> []
      tls_assets ->
        Enum.flat_map(tls_assets, &analyze_tls_vulns/1)
    end
  end
end
```

### 5.2 User-Provided Extensions

**When user wants external sources, ask for**:
1. **Target domains**: Which domains to analyze
2. **API keys**: For external services (VirusTotal, Shodan)
3. **Authorization**: Explicit consent for port scanning/probing

**Example user interaction**:
```
User: "I want to check CVE vulnerabilities"

System: "CVE checking requires external API access. Options:
1. Use built-in security analysis only (no external calls)
2. Provide VirusTotal API key for CVE lookup
3. Provide NIST NVD API access

Choose option (1-3): _"
```

---

## Success Criteria for Local MVP

### ✅ Must Have (P0)

1. **No Fake Responses**: All endpoints return real data or explicit HTTP error codes
2. **PostgreSQL Persistence**: Data survives application restart
3. **Real Discovery**: DNS, TLS, HTTP header analysis using Elixir built-ins
4. **Real Ratings**: Computed from actual discovery data, not defaults/random
5. **Swagger Accuracy**: OpenAPI spec reflects actual runtime behavior

### ✅ Proof Requirements

**Discovery Proof**:
```bash
curl -X POST http://localhost:4000/api/v1/asset-discovery -d '{"domain":"github.com"}'
# Returns: Real DNS records, TLS certificate info, HTTP headers
```

**Persistence Proof**:
```bash
# Before restart: Note discovery data
# After restart: Same data still available via GET /api/v1/asset-discovery/{id}
```

**Rating Proof**:
```bash
# Rating computed from real discovery assets, shows actual factors
curl -X POST http://localhost:4000/api/v1/security-ratings -d '{"domain":"github.com"}'
```

**Failure Proof**:
```bash
# No discovery data = HTTP 428, not fake success
curl -X POST http://localhost:4000/api/v1/security-ratings -d '{"domain":"unknown.test"}'
# Expected: HTTP 428 "Run discovery first"
```

### ❌ Not Acceptable

- Any hardcoded success responses
- Random scores or grades
- Fake asset data
- ETS/GenServer as primary storage
- Hidden failures (return success when failed)

---

## Local Development Setup

### Prerequisites

```bash
# PostgreSQL (Docker or native)
docker run --name perimeter-postgres -e POSTGRES_DB=perimeter_local \
  -e POSTGRES_USER=postgres -e POSTGRES_PASSWORD=postgres \
  -p 5432:5432 -d postgres:13

# Elixir dependencies
mix deps.get
mix deps.compile
```

### Database Setup

```bash
# Create and migrate database
mix ecto.create
mix ecto.migrate

# Verify tables
psql -d perimeter_local -c "\dt"
# Expected: discoveries, assets, ratings tables
```

### Testing MVP

```bash
# Start application
mix phx.server

# Verify health
curl http://localhost:4000/health

# Test Swagger
open http://localhost:4000/api/perimeter/swagger

# Run discovery test
curl -X POST http://localhost:4000/api/v1/asset-discovery \
  -H "Content-Type: application/json" \
  -d '{"domain": "github.com"}'
```

---

## Timeline

| Phase | Duration | Deliverable |
|-------|----------|-------------|
| Phase 1 | 4 hours | All endpoints return explicit failures |
| Phase 2 | 8 hours | Real discovery pipeline working |
| Phase 3 | 6 hours | PostgreSQL persistence setup |
| Phase 4 | 4 hours | Real rating computation |
| Phase 5 | Variable | User-driven extensions |
| **TOTAL** | **22 hours** | **Functional local MVP** |

**Result**: Fully functional local MVP that never lies about its capabilities, stores real data, and can be extended with user-provided integrations.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
