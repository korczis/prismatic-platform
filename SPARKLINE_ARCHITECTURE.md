# SPARKLINE MVP - Backend Architecture Specification

**Version**: 1.0.0
**Date**: 2025-12-29
**Type**: Standalone Phoenix Application
**Mission**: Epistemic Virality Analysis Engine with Deterministic & AI-Enhanced Modes

---

## Executive Summary

SPARKLINE is a standalone Phoenix application that analyzes social media content (Instagram, LinkedIn, X, TikTok) to predict virality potential using epistemic analysis patterns. The system operates in two modes:
- **Lite Mode**: Fast, deterministic analysis using pattern matching
- **Pro Mode**: AI-enhanced analysis with Claude integration for deeper insights

---

## 1. Project Directory Structure

```
sparkline/
├── config/
│   ├── config.exs                 # Base configuration
│   ├── dev.exs                    # Development environment
│   ├── test.exs                   # Test environment
│   ├── runtime.exs                # Runtime configuration (env vars)
│   └── prod.exs                   # Production environment
│
├── lib/
│   ├── sparkline/
│   │   ├── application.ex         # OTP application
│   │   ├── repo.ex               # Ecto repository
│   │   │
│   │   ├── accounts/             # User management domain
│   │   │   ├── user.ex           # User schema
│   │   │   ├── workspace.ex      # Workspace schema
│   │   │   ├── auth.ex           # Authentication logic
│   │   │   └── permissions.ex    # Authorization logic
│   │   │
│   │   ├── billing/              # Dodo Payments integration
│   │   │   ├── subscription.ex   # Subscription schema
│   │   │   ├── usage.ex         # Usage tracking
│   │   │   ├── dodo_client.ex   # Dodo API client
│   │   │   └── entitlements.ex  # Feature gating
│   │   │
│   │   ├── analysis/             # Core analysis engine
│   │   │   ├── content.ex       # Content schema
│   │   │   ├── result.ex        # Analysis result schema
│   │   │   ├── lite_engine.ex   # Deterministic analyzer
│   │   │   ├── pro_engine.ex    # Claude-enhanced analyzer
│   │   │   └── pipeline.ex      # Analysis pipeline coordinator
│   │   │
│   │   ├── platforms/            # Platform-specific adapters
│   │   │   ├── instagram.ex     # Instagram analyzer
│   │   │   ├── linkedin.ex      # LinkedIn analyzer
│   │   │   ├── x.ex            # X/Twitter analyzer
│   │   │   └── tiktok.ex       # TikTok analyzer
│   │   │
│   │   ├── epistemic/           # Epistemic analysis core
│   │   │   ├── patterns.ex     # Pattern library
│   │   │   ├── signals.ex      # Signal detection
│   │   │   ├── scoring.ex      # Virality scoring
│   │   │   └── trends.ex       # Trend analysis
│   │   │
│   │   ├── claude/              # Claude AI integration
│   │   │   ├── client.ex       # Anthropic API client
│   │   │   ├── prompts.ex      # Prompt templates
│   │   │   ├── rate_limiter.ex # Rate limiting
│   │   │   └── fallback.ex     # Graceful degradation
│   │   │
│   │   └── telemetry/          # Observability
│   │       ├── metrics.ex      # Metrics collection
│   │       ├── logger.ex       # Structured logging
│   │       └── reporter.ex     # Telemetry reporter
│   │
│   └── sparkline_web/
│       ├── endpoint.ex         # Phoenix endpoint
│       ├── router.ex          # API routes
│       ├── telemetry.ex      # Web telemetry
│       │
│       ├── controllers/
│       │   └── api/
│       │       └── v1/        # Versioned API
│       │           ├── auth_controller.ex
│       │           ├── analysis_controller.ex
│       │           ├── workspace_controller.ex
│       │           ├── subscription_controller.ex
│       │           └── health_controller.ex
│       │
│       ├── plugs/
│       │   ├── api_auth.ex    # API authentication
│       │   ├── rate_limit.ex  # Request rate limiting
│       │   └── workspace.ex   # Workspace context
│       │
│       └── views/
│           └── api/
│               └── v1/
│                   ├── analysis_view.ex
│                   ├── error_view.ex
│                   └── subscription_view.ex
│
├── priv/
│   ├── repo/
│   │   ├── migrations/        # Database migrations
│   │   ├── seeds.exs         # Seed data
│   │   └── structure.sql     # DB structure
│   │
│   └── static/                # Static assets (if any)
│
├── test/
│   ├── sparkline/
│   │   ├── accounts_test.exs
│   │   ├── billing_test.exs
│   │   ├── analysis_test.exs
│   │   └── epistemic_test.exs
│   │
│   ├── sparkline_web/
│   │   └── controllers/
│   │       └── api/
│   │           └── v1/
│   │
│   ├── integration/           # Integration tests
│   ├── benchmark/            # Performance benchmarks
│   └── support/              # Test helpers
│
├── .formatter.exs            # Code formatter config
├── .gitignore
├── mix.exs                   # Project definition
├── mix.lock                  # Dependency lock file
└── README.md                 # Project documentation
```

---

## 2. Core Application Architecture

### 2.1 Layered Architecture

```
┌─────────────────────────────────────────────────────┐
│                   API Layer (REST)                  │
│              /api/v1/* versioned endpoints          │
├─────────────────────────────────────────────────────┤
│                  Business Logic                     │
│         Analysis Pipeline | Billing | Auth          │
├─────────────────────────────────────────────────────┤
│                  Domain Services                    │
│    Epistemic Engine | Platform Adapters | Claude   │
├─────────────────────────────────────────────────────┤
│                 Infrastructure                      │
│         PostgreSQL | Redis | External APIs          │
└─────────────────────────────────────────────────────┘
```

### 2.2 Analysis Pipeline Architecture

```elixir
# Parallel analysis pipeline
defmodule Sparkline.Analysis.Pipeline do
  def analyze(content, mode, opts \\ []) do
    content
    |> validate_input()
    |> detect_platform()
    |> parallel_analyze(mode)
    |> aggregate_results()
    |> calculate_virality_score()
    |> enhance_if_pro(mode)
    |> format_response()
  end

  defp parallel_analyze(content, mode) do
    tasks = [
      Task.async(fn -> analyze_linguistic_patterns(content) end),
      Task.async(fn -> analyze_temporal_signals(content) end),
      Task.async(fn -> analyze_engagement_patterns(content) end),
      Task.async(fn -> analyze_epistemic_markers(content) end)
    ]

    Task.await_many(tasks, timeout: 5000)
  end
end
```

### 2.3 Mode Selection Strategy

```elixir
# Graceful fallback Pro → Lite
defmodule Sparkline.Analysis.ModeSelector do
  def select_engine(requested_mode, user) do
    cond do
      requested_mode == :lite ->
        {:ok, Sparkline.Analysis.LiteEngine}

      requested_mode == :pro && has_pro_access?(user) ->
        case check_claude_availability() do
          :available -> {:ok, Sparkline.Analysis.ProEngine}
          :rate_limited -> {:fallback, Sparkline.Analysis.LiteEngine, :rate_limited}
          :unavailable -> {:fallback, Sparkline.Analysis.LiteEngine, :service_unavailable}
        end

      true ->
        {:error, :unauthorized}
    end
  end
end
```

---

## 3. Database Schema Design

### 3.1 Core Tables

```sql
-- Users table
CREATE TABLE users (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  email VARCHAR(255) UNIQUE NOT NULL,
  encrypted_password VARCHAR(255) NOT NULL,
  name VARCHAR(255),
  confirmed_at TIMESTAMP,
  created_at TIMESTAMP NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMP NOT NULL DEFAULT NOW()
);

-- Workspaces table
CREATE TABLE workspaces (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  name VARCHAR(255) NOT NULL,
  owner_id UUID NOT NULL REFERENCES users(id),
  settings JSONB DEFAULT '{}',
  created_at TIMESTAMP NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMP NOT NULL DEFAULT NOW()
);

-- Workspace members
CREATE TABLE workspace_members (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  workspace_id UUID NOT NULL REFERENCES workspaces(id),
  user_id UUID NOT NULL REFERENCES users(id),
  role VARCHAR(50) NOT NULL DEFAULT 'member',
  created_at TIMESTAMP NOT NULL DEFAULT NOW(),
  UNIQUE(workspace_id, user_id)
);

-- Subscriptions (Dodo integration)
CREATE TABLE subscriptions (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  workspace_id UUID NOT NULL REFERENCES workspaces(id),
  dodo_subscription_id VARCHAR(255) UNIQUE,
  plan VARCHAR(50) NOT NULL DEFAULT 'free',
  status VARCHAR(50) NOT NULL DEFAULT 'active',
  current_period_start TIMESTAMP,
  current_period_end TIMESTAMP,
  metadata JSONB DEFAULT '{}',
  created_at TIMESTAMP NOT NULL DEFAULT NOW(),
  updated_at TIMESTAMP NOT NULL DEFAULT NOW()
);

-- Analysis requests
CREATE TABLE analysis_requests (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  workspace_id UUID NOT NULL REFERENCES workspaces(id),
  user_id UUID NOT NULL REFERENCES users(id),
  platform VARCHAR(50) NOT NULL,
  mode VARCHAR(20) NOT NULL DEFAULT 'lite',
  content_hash VARCHAR(64) NOT NULL,
  input_data JSONB NOT NULL,
  created_at TIMESTAMP NOT NULL DEFAULT NOW(),
  INDEX idx_workspace_created (workspace_id, created_at DESC),
  INDEX idx_content_hash (content_hash)
);

-- Analysis results
CREATE TABLE analysis_results (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  request_id UUID NOT NULL REFERENCES analysis_requests(id),
  virality_score DECIMAL(5,4) NOT NULL,
  confidence DECIMAL(5,4) NOT NULL,
  signals JSONB NOT NULL,
  recommendations JSONB,
  processing_time_ms INTEGER,
  claude_used BOOLEAN DEFAULT FALSE,
  created_at TIMESTAMP NOT NULL DEFAULT NOW(),
  INDEX idx_request_id (request_id)
);

-- Usage tracking
CREATE TABLE usage_events (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  workspace_id UUID NOT NULL REFERENCES workspaces(id),
  event_type VARCHAR(50) NOT NULL,
  credits_used INTEGER DEFAULT 0,
  metadata JSONB DEFAULT '{}',
  created_at TIMESTAMP NOT NULL DEFAULT NOW(),
  INDEX idx_workspace_created (workspace_id, created_at DESC)
);

-- API keys
CREATE TABLE api_keys (
  id UUID PRIMARY KEY DEFAULT gen_random_uuid(),
  workspace_id UUID NOT NULL REFERENCES workspaces(id),
  name VARCHAR(255) NOT NULL,
  key_hash VARCHAR(255) NOT NULL UNIQUE,
  last_used_at TIMESTAMP,
  expires_at TIMESTAMP,
  scopes TEXT[] DEFAULT ARRAY['read', 'write'],
  created_at TIMESTAMP NOT NULL DEFAULT NOW(),
  revoked_at TIMESTAMP,
  INDEX idx_key_hash (key_hash)
);
```

### 3.2 Indexes Strategy

```sql
-- Performance indexes
CREATE INDEX idx_users_email ON users(email);
CREATE INDEX idx_users_confirmed ON users(confirmed_at) WHERE confirmed_at IS NOT NULL;
CREATE INDEX idx_analysis_workspace_platform ON analysis_requests(workspace_id, platform, created_at DESC);
CREATE INDEX idx_usage_workspace_type ON usage_events(workspace_id, event_type, created_at DESC);
CREATE INDEX idx_api_keys_active ON api_keys(key_hash) WHERE revoked_at IS NULL AND (expires_at IS NULL OR expires_at > NOW());
```

---

## 4. API Contract Specification

### 4.1 Authentication Endpoints

```yaml
POST /api/v1/auth/register:
  request:
    email: string
    password: string
    name: string?
  response:
    user: User
    token: string

POST /api/v1/auth/login:
  request:
    email: string
    password: string
  response:
    user: User
    token: string
    workspace: Workspace

POST /api/v1/auth/refresh:
  headers:
    Authorization: Bearer {refresh_token}
  response:
    token: string
```

### 4.2 Analysis Endpoints

```yaml
POST /api/v1/analysis:
  headers:
    Authorization: Bearer {token}
    X-Workspace-ID: uuid
  request:
    platform: instagram|linkedin|x|tiktok
    mode: lite|pro
    content:
      text: string?
      hashtags: string[]?
      media_type: text|image|video|carousel?
      metadata: object?
  response:
    id: uuid
    virality_score: float (0.0-1.0)
    confidence: float (0.0-1.0)
    signals:
      linguistic: object
      temporal: object
      engagement: object
      epistemic: object
    recommendations: string[]?
    mode_used: lite|pro
    processing_time_ms: integer

GET /api/v1/analysis/{id}:
  headers:
    Authorization: Bearer {token}
  response:
    # Same as POST response

GET /api/v1/analysis/history:
  headers:
    Authorization: Bearer {token}
    X-Workspace-ID: uuid
  query:
    page: integer
    limit: integer
    platform: string?
    mode: string?
    from_date: datetime?
    to_date: datetime?
  response:
    analyses: Analysis[]
    pagination:
      total: integer
      page: integer
      pages: integer
```

### 4.3 Subscription Endpoints

```yaml
GET /api/v1/subscription:
  headers:
    Authorization: Bearer {token}
    X-Workspace-ID: uuid
  response:
    plan: free|starter|pro|enterprise
    status: active|past_due|cancelled
    current_period_end: datetime
    usage:
      lite_analyses: integer
      pro_analyses: integer
      credits_remaining: integer

POST /api/v1/subscription/upgrade:
  headers:
    Authorization: Bearer {token}
    X-Workspace-ID: uuid
  request:
    plan: starter|pro|enterprise
    payment_method_id: string?
  response:
    subscription: Subscription
    checkout_url: string?
```

### 4.4 Health & Metrics

```yaml
GET /api/v1/health:
  response:
    status: healthy|degraded|unhealthy
    version: string
    services:
      database: healthy|unhealthy
      redis: healthy|unhealthy
      claude: available|rate_limited|unavailable

GET /api/v1/metrics:
  headers:
    Authorization: Bearer {admin_token}
  response:
    requests_per_minute: integer
    average_response_time_ms: float
    claude_availability: float (0.0-1.0)
    error_rate: float (0.0-1.0)
```

---

## 5. Integration Patterns

### 5.1 Dodo Payments Integration

```elixir
defmodule Sparkline.Billing.DodoClient do
  @base_url "https://api.dodopayments.com/v1"

  def create_subscription(workspace_id, plan, payment_method) do
    with {:ok, customer} <- find_or_create_customer(workspace_id),
         {:ok, subscription} <- create_dodo_subscription(customer, plan, payment_method) do
      {:ok, subscription}
    end
  end

  def handle_webhook(payload, signature) do
    with :ok <- verify_signature(payload, signature),
         {:ok, event} <- parse_event(payload) do
      process_event(event)
    end
  end

  defp process_event(%{"type" => "subscription.updated"} = event) do
    # Update local subscription state
  end
end
```

### 5.2 Claude Integration with Fallback

```elixir
defmodule Sparkline.Claude.Client do
  @max_retries 3
  @timeout 30_000

  def analyze_content(content, opts \\ []) do
    prompt = build_analysis_prompt(content, opts)

    case call_claude_api(prompt, opts) do
      {:ok, response} ->
        parse_claude_response(response)

      {:error, :rate_limited} ->
        {:fallback, :rate_limited}

      {:error, _reason} ->
        {:fallback, :service_unavailable}
    end
  end

  defp call_claude_api(prompt, opts) do
    Tesla.post(
      client(),
      "/messages",
      %{
        model: "claude-3-haiku-20240307",
        messages: [%{role: "user", content: prompt}],
        max_tokens: opts[:max_tokens] || 1000
      },
      timeout: @timeout
    )
    |> handle_response()
  end
end
```

### 5.3 Platform Adapters

```elixir
defmodule Sparkline.Platforms.Instagram do
  @behaviour Sparkline.Platforms.Adapter

  def extract_features(content) do
    %{
      hashtag_count: count_hashtags(content),
      emoji_density: calculate_emoji_density(content),
      call_to_action: detect_cta(content),
      story_arc: analyze_story_structure(content),
      visual_hook: detect_visual_hook_words(content)
    }
  end

  def platform_specific_signals(content) do
    %{
      reel_potential: analyze_reel_compatibility(content),
      carousel_optimization: check_carousel_structure(content),
      instagram_seo: analyze_searchability(content)
    }
  end
end
```

---

## 6. Risk Mitigation Strategies

### 6.1 Technical Risks

| Risk | Mitigation Strategy |
|------|-------------------|
| **Claude API Unavailable** | Graceful fallback to Lite mode with user notification |
| **Rate Limiting** | Token bucket algorithm, per-workspace limits, queue overflow to Lite |
| **Database Performance** | Read replicas, query optimization, caching layer (Redis) |
| **High Latency** | Request timeouts, circuit breakers, async processing for Pro mode |
| **Data Loss** | Database backups, WAL archiving, point-in-time recovery |

### 6.2 Business Risks

| Risk | Mitigation Strategy |
|------|-------------------|
| **Subscription Failures** | Webhook retry logic, grace periods, manual reconciliation |
| **Feature Abuse** | Rate limiting, usage quotas, anomaly detection |
| **Platform API Changes** | Adapter pattern, version detection, fallback parsers |
| **Compliance (GDPR/CCPA)** | Data minimization, user consent, deletion workflows |

### 6.3 Security Considerations

```elixir
defmodule Sparkline.Security do
  # API key hashing
  def hash_api_key(key) do
    Argon2.hash_pwd_salt(key)
  end

  # Rate limiting per workspace
  def check_rate_limit(workspace_id) do
    key = "rate_limit:#{workspace_id}"

    case Redix.command(:redix, ["INCR", key]) do
      {:ok, count} when count == 1 ->
        Redix.command(:redix, ["EXPIRE", key, 60])
        :ok

      {:ok, count} when count <= @max_requests_per_minute ->
        :ok

      {:ok, _count} ->
        {:error, :rate_limited}
    end
  end

  # Input sanitization
  def sanitize_content(content) do
    content
    |> strip_html()
    |> truncate_length(@max_content_length)
    |> remove_pii()
  end
end
```

---

## 7. Testing Strategy

### 7.1 Test Categories

```elixir
# Unit tests
test "lite engine calculates virality score" do
  content = %{text: "Breaking: Amazing discovery!", hashtags: ["breaking", "viral"]}
  assert {:ok, result} = LiteEngine.analyze(content)
  assert result.virality_score >= 0.7
end

# Integration tests
test "full analysis pipeline with Claude fallback" do
  mock_claude_unavailable()

  {:ok, result} = Pipeline.analyze(sample_content(), :pro)
  assert result.mode_used == :lite
  assert result.fallback_reason == :service_unavailable
end

# Property-based tests
property "virality score is always between 0 and 1" do
  check all content <- content_generator() do
    {:ok, result} = LiteEngine.analyze(content)
    assert result.virality_score >= 0.0
    assert result.virality_score <= 1.0
  end
end

# Benchmark tests
bench "lite analysis performance" do
  Benchee.run(%{
    "single analysis" => fn -> LiteEngine.analyze(@sample_content) end,
    "batch analysis" => fn -> Enum.map(@batch_content, &LiteEngine.analyze/1) end
  })
end
```

### 7.2 Test Coverage Requirements

- **Unit Tests**: 90% coverage minimum
- **Integration Tests**: All API endpoints
- **Performance Tests**: < 100ms for Lite, < 2s for Pro
- **Load Tests**: 1000 req/s for Lite, 100 req/s for Pro
- **Security Tests**: OWASP Top 10 coverage

---

## 8. Deployment Architecture

### 8.1 Infrastructure

```yaml
# Production topology
production:
  load_balancer:
    type: AWS ALB
    health_check: /api/v1/health

  app_servers:
    count: 3
    instance_type: t3.medium
    deployment: rolling

  database:
    type: AWS RDS PostgreSQL
    instance: db.t3.medium
    multi_az: true
    backup_retention: 7 days

  cache:
    type: AWS ElastiCache Redis
    node_type: cache.t3.micro

  monitoring:
    - CloudWatch
    - Datadog APM
    - Sentry error tracking
```

### 8.2 Environment Variables

```bash
# Application
SECRET_KEY_BASE=
PHX_HOST=api.sparkline.app

# Database
DATABASE_URL=postgresql://user:pass@host/sparkline_prod

# Redis
REDIS_URL=redis://host:6379

# Dodo Payments
DODO_API_KEY=
DODO_WEBHOOK_SECRET=

# Claude AI
ANTHROPIC_API_KEY=
CLAUDE_MAX_REQUESTS_PER_MINUTE=60

# Monitoring
SENTRY_DSN=
DATADOG_API_KEY=
```

---

## 9. Performance Requirements

### 9.1 Response Time SLAs

| Endpoint | p50 | p95 | p99 |
|----------|-----|-----|-----|
| Auth endpoints | 50ms | 100ms | 200ms |
| Lite analysis | 80ms | 150ms | 300ms |
| Pro analysis | 800ms | 1500ms | 2500ms |
| History queries | 100ms | 200ms | 500ms |

### 9.2 Throughput Targets

- **Lite Mode**: 1000 requests/second
- **Pro Mode**: 100 requests/second
- **Concurrent Users**: 10,000
- **Database Connections**: 100 pool size

---

## 10. Monitoring & Observability

### 10.1 Key Metrics

```elixir
defmodule Sparkline.Telemetry.Metrics do
  def metrics do
    [
      # Business metrics
      counter("analysis.requests.count", tags: [:platform, :mode]),
      summary("analysis.virality_score", tags: [:platform]),

      # Performance metrics
      summary("analysis.duration", unit: :millisecond, tags: [:mode]),
      summary("claude.response_time", unit: :millisecond),

      # System metrics
      last_value("vm.memory.total", unit: :byte),
      summary("db.query.duration", unit: :millisecond),

      # Error tracking
      counter("analysis.errors.count", tags: [:error_type]),
      counter("claude.fallbacks.count", tags: [:reason])
    ]
  end
end
```

### 10.2 Alerting Rules

| Alert | Condition | Action |
|-------|-----------|--------|
| High Error Rate | > 1% errors for 5 min | Page on-call |
| Claude Unavailable | 0% availability for 2 min | Notify team |
| Database Slow | p95 > 500ms for 10 min | Investigate |
| Memory High | > 80% for 15 min | Scale up |

---

## Implementation Priorities

### Phase 1: Foundation (Week 1-2)
1. Phoenix app setup with authentication
2. Database schema and migrations
3. Basic API structure
4. Lite analysis engine

### Phase 2: Core Features (Week 3-4)
1. Platform adapters (Instagram, LinkedIn)
2. Epistemic analysis patterns
3. Dodo Payments integration
4. Pro mode with Claude

### Phase 3: Production Ready (Week 5-6)
1. Comprehensive testing
2. Performance optimization
3. Monitoring setup
4. Deployment pipeline

### Phase 4: Enhancement (Week 7-8)
1. Additional platforms (X, TikTok)
2. Advanced analytics
3. Admin dashboard
4. API documentation

---

## Success Criteria

- ✅ Standalone Phoenix app running independently
- ✅ Dual-mode analysis (Lite/Pro) with graceful fallback
- ✅ < 100ms Lite mode response time
- ✅ Billing integration with Dodo Payments
- ✅ 90%+ test coverage
- ✅ Production deployment on AWS/Fly.io
- ✅ Comprehensive monitoring and alerting
- ✅ API documentation and client SDKs

---

**END OF ARCHITECTURE SPECIFICATION**

*Strategic Command Authority: SPARKLINE MVP Architecture Complete*
*Ready for tactical squad implementation*

---

**CONFIDENTIAL AND PROPRIETARY**
*Property of Prismatic Platform. Unauthorized distribution prohibited.*

[GHL License](docs/ghl/README.md)
