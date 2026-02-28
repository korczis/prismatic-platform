# CLAUDE.md - Sparkline

## Overview

**Sparkline** is a production-ready content analysis SaaS platform providing sophisticated virality analysis, engagement scoring, security risk assessment, and business intelligence with multi-tenant support, comprehensive billing integration, and API-first architecture.

**Status**: Production Ready (Port 4002)
**Version**: 1.0.0
**Architecture**: Phoenix Umbrella App with LiveView
**Statistics**: 192 core modules | 405 tests | 70+ controllers/LiveViews | 78K LOC

## Purpose

Content virality and engagement analysis platform with:

- **Epistemic Analysis Engine** - Hybrid algorithmic + ML virality scoring
- **Monte Carlo Simulations** - Confidence intervals (90%, 95%, 99% CI)
- **Vision Analysis Pipeline** - Multi-provider image classification
- **Multi-Tenant Architecture** - Workspace isolation with RBAC
- **Multi-Provider Billing** - Stripe, LemonSqueezy, Dodo
- **Security Perimeter** - Risk assessment, CVE tracking, compliance

## Architecture

### Directory Structure

```
apps/sparkline/
├── lib/sparkline/              # 192 core modules (~78K LOC)
│   ├── analysis/               # 47 analysis modules (epistemic engine)
│   ├── billing/                # 21 modules (multi-provider payment)
│   ├── core/                   # 12 modules (orchestration, safety)
│   ├── auth/                   # Authentication & API keys
│   ├── perimeter/              # Risk assessment, security
│   ├── vision/                 # Image analysis pipeline
│   └── workspace/              # Multi-tenancy
├── lib/sparkline_web/          # Web layer
│   ├── controllers/            # 40+ API controllers
│   ├── live/                   # 10 LiveView components
│   └── plugs/                  # 19 middleware components
├── test/                       # 405 test files
└── priv/schemas/               # JSON Schema contracts
```

### Core Domains

| Domain | Path | Modules | Purpose |
|--------|------|---------|---------|
| Analysis | `analysis/` | 47 | Epistemic virality analysis engine |
| Billing | `billing/` | 21 | Multi-provider payment processing |
| Vision | `vision/` | 15+ | Image classification & safety |
| Core | `core/` | 12 | Orchestration, platform gates |
| Auth | `auth/` | 8 | JWT, API keys, Guardian |
| Perimeter | `perimeter/` | 7+ | Risk scoring, compliance |

## API Endpoints

### REST API v1 (`/api/v1/`)

#### Analysis
```
POST   /analysis               - Create analysis
GET    /analysis/:id           - Get analysis details
GET    /analysis/history       - List analysis history
POST   /analyze_jwt            - Single post analysis (JWT auth)
POST   /analyze_jwt_dual       - Dual comparison analysis
```

#### Authentication
```
POST   /auth/register          - User registration
POST   /auth/login             - Login (JWT)
POST   /auth/refresh           - Refresh token
GET    /auth/verify            - Verify JWT
```

#### Billing
```
GET    /billing/subscription   - Get subscription
POST   /billing/subscription   - Create subscription
GET    /billing/invoices       - List invoices
GET    /credits/balance        - Get credit balance
```

#### Workspace
```
GET    /workspaces             - List workspaces
POST   /workspaces             - Create workspace
POST   /workspaces/:id/api-keys - Create API key
```

### Contract Enforcement

All API controllers use OpenAPI specifications with runtime validation:
- `priv/schemas/v1/analysis.schema.json`
- `priv/schemas/v1/billing.schema.json`
- `priv/schemas/v1/credits.schema.json`

## Analysis Engine

### Epistemic Framework

```elixir
# Key modules
Sparkline.Analysis.Analyzer          # Main entry point
Sparkline.Analysis.EpistemicFramework # Uncertainty quantification
Sparkline.Analysis.ViralityScorerV2  # Algorithm-based scoring
Sparkline.Analysis.MonteCarloEngine  # Confidence intervals
Sparkline.Analysis.DecisionLayerV2   # Final decision making
```

### Analysis Modes

| Mode | Description | Use Case |
|------|-------------|----------|
| Lite | Fast algorithmic scoring | High-volume, real-time |
| Pro | Full ML + Monte Carlo | Detailed analysis |
| Dual | A/B comparison | Post comparison |

### Features

- Hybrid algorithmic + ML analysis
- Epistemic uncertainty quantification
- Counterfactual scenario analysis
- Interpretation generation with evidence
- Confidence scoring with Monte Carlo

## Billing System

### Multi-Provider Support

```elixir
# Supported providers
Sparkline.Billing.Providers.Stripe       # Full SaaS payments
Sparkline.Billing.Providers.LemonSqueezy # Merchant of record
Sparkline.Billing.Providers.Dodo         # Alternative provider
```

### Credit System

```elixir
# Credit operations
LedgerIntegration.get_credit_balance(workspace_id)
LedgerIntegration.consume_credits!(workspace_id, tx_id, amount: 2)
LedgerIntegration.add_credits(workspace_id, amount, reason)
```

### Features

- Usage-based billing with ledger tracking
- Subscription management (upgrade/downgrade/cancel)
- Invoice generation
- Webhook signature verification
- Comprehensive audit logging

## Security Middleware

### Request Pipeline (Plugs)

| Plug | Purpose |
|------|---------|
| `ApiAuth` | API key validation |
| `JwtAuth` | JWT token verification |
| `RateLimiterPlug` | Rate limiting per key |
| `QuotaEnforcer` | Usage quota checking |
| `LoadWorkspace` | Workspace context injection |
| `AuditLogger` | Compliance logging |

### DEV Endpoint Guards

Compile-time guards prevent DEV endpoints in production:

```elixir
# apps/sparkline/lib/sparkline_web/guards/dev_endpoint_guard.ex
defmodule SparklineWeb.Guards.DevEndpointGuard do
  @moduledoc "Compile-time environment guards for DEV endpoints"

  defmacro dev_only(do: block) do
    if Mix.env() == :dev do
      block
    else
      quote do: {:error, :not_available}
    end
  end
end
```

## LiveView Components

| Component | Purpose |
|-----------|---------|
| `HomeLive` | Main dashboard |
| `BusinessDashboardLive` | Business metrics |
| `UsageLive` | Usage analytics |
| `SubscriptionLive` | Subscription management |
| `VisionDemoLive` | Vision API demo |
| `PerimeterLive/*` | Security monitoring |

## Configuration

### Environment Variables

```bash
GUARDIAN_SECRET_KEY       # JWT signing key
DATABASE_URL              # PostgreSQL connection
STRIPE_SECRET_KEY         # Stripe API key
LEMON_SQUEEZY_API_KEY     # LemonSqueezy API
DODO_API_KEY              # Dodo payment API
```

### Feature Configuration

```elixir
config :sparkline, :features,
  max_analysis_size_mb: 10,
  max_concurrent_analyses: 100,
  analysis_timeout_seconds: 300,
  rate_limit_per_minute: 60

config :sparkline, :billing,
  free_analyses_per_month: 100,
  free_api_calls_per_month: 1000,
  trial_duration_days: 14
```

## Testing

```bash
# Run all tests
mix test --app sparkline

# Integration tests only
mix test --app sparkline --only integration

# Coverage report
mix test --app sparkline --cover

# Contract tests
mix test --app sparkline --only contract
```

### Test Structure

- `test/sparkline/` - Domain logic tests
- `test/sparkline_web/api/v1/` - API endpoint tests
- `test/sparkline_web/live/` - LiveView tests
- `test/integration/` - End-to-end workflows

## Key Dependencies

| Package | Purpose |
|---------|---------|
| `phoenix` | Web framework |
| `phoenix_live_view` | Real-time UI |
| `guardian` | JWT authentication |
| `open_api_spex` | OpenAPI generation |
| `nebulex` | Distributed caching |
| `oban` | Background jobs |

## Integration Points

| Dependency | Purpose |
|------------|---------|
| `prismatic_core` | Core traits/protocols |
| `prismatic_compliance` | Compliance frameworks |
| `prismatic_perimeter` | Risk integration |
| `prismatic_osint_sources` | OSINT adapters |

## Quick Start

```bash
# Setup
cd apps/sparkline
mix deps.get
mix ecto.setup

# Run server (port 4002)
mix phx.server

# API testing
curl http://localhost:4002/health
curl http://localhost:4002/api/swagger
```

## Related Documentation

- [Main Project](../../CLAUDE.md)
- [Perimeter](../prismatic_perimeter/CLAUDE.md)
- [Compliance](../prismatic_compliance/CLAUDE.md)
- [OSINT Sources](../prismatic_osint_sources/CLAUDE.md)

---

**Built for content intelligence. Production ready.**

*Sparkline v1.0.0 | Port 4002*
*Last Updated: 2026-01-30*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
