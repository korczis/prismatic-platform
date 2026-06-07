# Integration Configuration Guide

This document describes configuration for external service integrations and feature flags for the Prismatic Platform.

## 📋 Table of Contents

- [Environment Variables](#environment-variables)
- [Feature Flags](#feature-flags)
- [Provider Integrations](#provider-integrations)
- [Monitoring & Metrics](#monitoring--metrics)
- [Development Setup](#development-setup)
- [Production Configuration](#production-configuration)

## 🔧 Environment Variables

### Core Application

```bash
# Core secrets (REQUIRED in production)
export SECRET_KEY_BASE="your-generated-secret"
export JWT_SECRET="your-generated-secret"
export MCP_TOKEN="your-generated-token"

# Database
export DATABASE_URL="postgresql://user:pass@localhost/prismatic_dev"
export REDIS_URL="redis://localhost:6379"

# External URLs
export PHX_HOST="localhost"
export PORT="4000"
```

### Payment Processing (PLAT-2035)

```bash
# Stripe Integration
export STRIPE_SECRET_KEY="sk_live_..." # Production
export STRIPE_SECRET_KEY="sk_test_..." # Development
export STRIPE_PUBLIC_KEY="pk_live_..." # Production
export STRIPE_PUBLIC_KEY="pk_test_..." # Development
export STRIPE_WEBHOOK_SECRET="whsec_..." # Webhook verification
```

### LLM Providers (PLAT-318)

```bash
# OpenAI
export OPENAI_API_KEY="sk-..."
export OPENAI_ORGANIZATION="org-..."

# Anthropic
export ANTHROPIC_API_KEY="sk-ant-..."

# Local LLM Servers
export OLLAMA_BASE_URL="http://localhost:11434"
export LM_STUDIO_BASE_URL="http://localhost:1234"
```

### Metrics & Monitoring (PLAT-2038)

```bash
# Prometheus Exporter
export PROM_EXPORTER_ENABLED="true"        # Enable/disable metrics export
export PROM_EXPORTER_BIND="0.0.0.0:9568"  # Bind address for metrics endpoint

# Cost Calculation (PLAT-318)
export COSTING_RATE_REFRESH_CRON="@hourly" # Rate refresh schedule
export COSTING_ENABLED="true"              # Enable cost calculation
```

## 🚩 Feature Flags

### Runtime Configuration

Configure in `config/runtime.exs` or via environment variables:

```elixir
# Prometheus metrics exporter
config :prismatic_web, :prometheus_exporter,
  enabled: System.get_env("PROM_EXPORTER_ENABLED", "false") == "true",
  bind_address: System.get_env("PROM_EXPORTER_BIND", "127.0.0.1:9568")

# LLM cost calculation
config :prismatic_web, :llm_costing,
  enabled: System.get_env("COSTING_ENABLED", "true") == "true",
  rate_refresh_cron: System.get_env("COSTING_RATE_REFRESH_CRON", "@hourly")

# Conversation history persistence
config :prismatic_web, :conversation_history,
  enabled: true,  # Always enabled
  retention_days: String.to_integer(System.get_env("CONVERSATION_RETENTION_DAYS", "90"))

# MCP database persistence
config :prismatic_web, :mcp_persistence,
  enabled: System.get_env("MCP_PERSISTENCE_ENABLED", "true") == "true",
  retention_days: String.to_integer(System.get_env("MCP_RETENTION_DAYS", "30"))

# Blackboard async messaging
config :prismatic_web, :blackboard_messaging,
  enabled: true,  # Always enabled
  max_message_size: String.to_integer(System.get_env("BB_MAX_MESSAGE_SIZE", "1048576")),
  consumer_concurrency: String.to_integer(System.get_env("BB_CONSUMER_CONCURRENCY", "4"))
```

### Development Flags

```elixir
# Development/Testing only
config :prismatic_web, :development_features,
  llm_stub_simulate_errors: System.get_env("LLM_STUB_SIMULATE_ERRORS", "false") == "true",
  enable_debug_routes: System.get_env("ENABLE_DEBUG_ROUTES", "false") == "true"
```

## 🔌 Provider Integrations

### Stripe Payment Processing

**Setup**:
1. Create Stripe account at https://stripe.com
2. Get API keys from dashboard
3. Configure webhook endpoints:
   - `POST /webhooks/stripe` - Payment events
   - Events: `checkout.session.completed`, `invoice.payment_succeeded`

**Testing**:
```bash
# Test card numbers (test mode only)
# Success: 4242424242424242
# Decline: 4000000000000002

curl -X POST http://localhost:4000/api/billing/checkout \
  -H "Content-Type: application/json" \
  -d '{"price_id": "price_1234", "quantity": 1}'
```

### LLM Provider APIs

**OpenAI**:
- Sign up at https://platform.openai.com
- Generate API key in dashboard
- Models: gpt-4, gpt-3.5-turbo, gpt-4-turbo

**Anthropic**:
- Sign up at https://console.anthropic.com
- Generate API key in dashboard
- Models: claude-3-5-sonnet, claude-3-opus, claude-3-haiku

**Local Servers**:
- Ollama: Install and run models locally
- LM Studio: GUI for local LLM serving

### Monitoring Integrations

**Prometheus**:
- Metrics exposed at `/metrics` (when enabled)
- Default labels: `instance`, `job`, `provider`, `model`
- Custom metrics for conversations, billing, MCP operations

**Example Prometheus scrape config**:
```yaml
scrape_configs:
  - job_name: 'prismatic'
    static_configs:
      - targets: ['localhost:9568']
    scrape_interval: 15s
    metrics_path: '/metrics'
```

## 📊 Monitoring & Metrics

### Telemetry Events

The platform emits telemetry events for all major operations:

```elixir
# Conversation events
[:prismatic, :conversations, :message, :persisted]
[:prismatic, :conversations, :conversation, :created]

# Billing events
[:prismatic, :billing, :usage, :recorded]
[:prismatic, :billing, :cost, :calculated]

# MCP events
[:prismatic, :mcp, :run, :started]
[:prismatic, :mcp, :run, :completed]
[:prismatic, :mcp, :tool, :executed]

# Blackboard events
[:prismatic, :blackboard, :message, :dispatched]
[:prismatic, :blackboard, :message, :received]
```

### Prometheus Metrics

When enabled, the following metrics are exported:

```
# Counters
prismatic_conversations_messages_total{role="user|assistant|system"}
prismatic_billing_usage_total{provider="openai", model="gpt-4"}
prismatic_billing_cost_usd_total{provider="openai", model="gpt-4"}
prismatic_mcp_runs_total{tool="blackboard.put", status="success|error"}
prismatic_blackboard_messages_total{thread_id="abc123"}

# Histograms
prismatic_operation_duration_ms{operation="message_persist", subsystem="conversations"}
prismatic_llm_request_duration_ms{provider="openai", model="gpt-4"}
prismatic_mcp_tool_duration_ms{tool="blackboard.put"}

# Gauges
prismatic_blackboard_active_consumers
prismatic_conversations_active_total
prismatic_mcp_active_runs
```

## 🛠 Development Setup

### Local Environment

1. **Clone and setup**:
   ```bash
   git clone <repository>
   cd prismatic-platform
   mix deps.get
   mix ecto.setup
   ```

2. **Environment file** (`.env`):
   ```bash
   # Copy example and customize
   cp .env.example .env
   # Edit with your API keys
   ```

3. **Database setup**:
   ```bash
   # Start services
   docker-compose up -d postgres redis

   # Run migrations
   mix ecto.migrate
   ```

4. **Start development server**:
   ```bash
   mix phx.server
   # Visit http://localhost:4000
   ```

### Testing Integrations

```bash
# Test Stripe integration
mix test test/prismatic_web/billing/

# Test LLM cost calculation
mix test test/prismatic_web/llm/costing/

# Test conversation persistence
mix test test/prismatic_web/conversations/

# Test MCP persistence
mix test test/prismatic_web/mcp/persistence/

# Test blackboard messaging
mix test test/prismatic_web/blackboard/
```

## 🚀 Production Configuration

### Required Environment Variables

**Security** (CRITICAL):
```bash
export SECRET_KEY_BASE="$(mix phx.gen.secret 64)"
export JWT_SECRET="$(mix phx.gen.secret 64)"
export MCP_TOKEN="$(mix phx.gen.secret 48)"
```

**Database** (REQUIRED):
```bash
export DATABASE_URL="postgresql://user:pass@host:5432/prismatic_prod"
export REDIS_URL="redis://host:6379"
```

**Monitoring** (RECOMMENDED):
```bash
export PROM_EXPORTER_ENABLED="true"
export PROM_EXPORTER_BIND="0.0.0.0:9568"
```

### Feature Flag Recommendations

**Production**:
- ✅ Enable: `conversation_history`, `mcp_persistence`, `blackboard_messaging`
- ✅ Enable: `prometheus_exporter` (with proper network security)
- ✅ Enable: `llm_costing` (for billing accuracy)
- ❌ Disable: All development/debug features

**Staging**:
- ✅ Enable: All production features
- ✅ Enable: `llm_stub_simulate_errors` (for error testing)
- ✅ Enable: `enable_debug_routes` (for troubleshooting)

### Security Considerations

1. **API Keys**: Store in secure key management (HashiCorp Vault, AWS Secrets Manager)
2. **Network**: Restrict Prometheus endpoint access to monitoring networks only
3. **Database**: Use connection pooling and read replicas for high traffic
4. **Rate Limiting**: Configure appropriate rate limits for external API calls

### Performance Tuning

```elixir
# Production configuration
config :prismatic_web, PrismaticWeb.Endpoint,
  cache_static_manifest: "priv/static/cache_manifest.json",
  check_origin: ["https://yourdomain.com"],
  force_ssl: [rewrite_on: [:x_forwarded_proto]]

# Database connection pooling
config :prismatic_web, PrismaticWeb.Repo,
  pool_size: String.to_integer(System.get_env("POOL_SIZE", "20"))

# Background job concurrency
config :prismatic_web, Oban,
  repo: PrismaticWeb.Repo,
  plugins: [
    Oban.Plugins.Pruner,
    {Oban.Plugins.Cron, crontab: [
      {"0 * * * *", PrismaticWeb.Jobs.CostCalculation},
      {"0 2 * * *", PrismaticWeb.Jobs.ConversationCleanup}
    ]}
  ],
  queues: [
    default: 10,
    billing: 5,
    mcp: 20,
    blackboard: 15
  ]
```

## 📚 Additional Resources

- [Configuration Reference](./config/runtime.exs) - Complete configuration options
- [API Documentation](./docs/api/) - REST API and GraphQL schemas
- [Monitoring Guide](../sites/promo/content/glossary/monitoring.md) - Comprehensive monitoring setup
- [Security Guide](applications/sectors/security.md) - Security best practices and audit checklist

---

**Last Updated**: November 7, 2025
**Version**: 1.0.0

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
