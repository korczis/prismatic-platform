# Environment Variable Naming Scheme

Standardized naming convention for all Prismatic Platform configuration environment variables.

## Core Principles

1. **UPPERCASE_WITH_UNDERSCORES** - Follow Unix convention
2. **Semantic naming** - Name describes what the value does, not its type
3. **Hierarchical prefixes** - Group related variables
4. **Version-agnostic** - Same naming across all release versions
5. **Sensitive indication** - Convention for secrets (no prefix, but documented)

## Naming Patterns

### Pattern 1: Database Connection

```
DB_HOST              # Hostname or IP
DB_PORT              # Port number
DB_USER              # Username
DB_PASSWORD          # Password (sensitive)
DB_NAME              # Database name
DATABASE_URL         # Alternative: full URL
```

### Pattern 2: Connection Pooling

```
DB_POOL_SIZE         # Number of connections in pool
DB_QUEUE_TARGET      # Queue target in ms
DB_QUEUE_INTERVAL    # Health check interval in ms
```

### Pattern 3: Timeouts and Performance

```
DB_TIMEOUT           # Query timeout (ms)
DB_STATEMENT_TIMEOUT # PG statement timeout (ms)
REDIS_TIMEOUT        # Redis operation timeout (ms)
```

### Pattern 4: Feature Flags

```
ECTO_IPV6            # Enable IPv6 socket support
DB_STACKTRACE        # Enable database stacktraces
DB_LOG               # Enable database query logging
```

### Pattern 5: Service Endpoints

```
REDIS_HOST           # Redis hostname
REDIS_PORT           # Redis port
MEILISEARCH_HOST     # Search engine URL
OLLAMA_BASE_URL      # Local LLM endpoint
```

### Pattern 6: API Keys and Credentials

```
ANTHROPIC_API_KEY    # Claude API key (sensitive)
OPENAI_API_KEY       # GPT API key (sensitive)
STRIPE_SECRET_KEY    # Stripe API key (sensitive)
GITHUB_TOKEN         # GitHub PAT (sensitive)
MCP_JWT_SECRET       # JWT signing key (sensitive)
SECRET_KEY_BASE      # Phoenix secret (sensitive)
```

### Pattern 7: Service Configuration

```
{SERVICE}_HOST       # e.g., REDIS_HOST, POSTGRES_HOST
{SERVICE}_PORT       # e.g., REDIS_PORT, POSTGRES_PORT
{SERVICE}_URL        # e.g., DATABASE_URL, REDIS_URL
{SERVICE}_TIMEOUT    # e.g., REDIS_TIMEOUT
{SERVICE}_PASSWORD   # e.g., REDIS_PASSWORD
{SERVICE}_SSL        # e.g., REDIS_SSL (boolean)
{SERVICE}_DATABASE   # e.g., REDIS_DATABASE (numeric)
{SERVICE}_POOL_SIZE  # e.g., DB_POOL_SIZE, REDIS_POOL_SIZE
```

### Pattern 8: Provider Selection

```
LLM_DEFAULT_PROVIDER      # Which LLM to use by default
CALENDAR_PROVIDER         # google_calendar or calendly
MEETING_PROVIDER          # google_meet, zoom, teams
```

### Pattern 9: Feature Toggles

```
{FEATURE}_ENABLED         # e.g., TELEMETRY_ENABLED
{FEATURE}_DISABLED        # e.g., HTML_MINIFY_DISABLED
FORCE_SSL                 # Force HTTPS redirect
MCP_ENABLED               # Enable MCP endpoints
```

### Pattern 10: Logging and Observability

```
LOG_LEVEL                 # debug, info, warn, error
LOG_FORMAT                # text or json
TELEMETRY_ENABLED         # Enable metrics
PROMETHEUS_PORT           # Metrics endpoint port
TRACE_SAMPLE_RATE         # 0.0-1.0 sampling
```

## Prefixes by Service

### Database
```
DB_*              # PostgreSQL configuration
ECTO_*            # Ecto-specific options
DATABASE_URL      # Alternative URL format
```

### Caching & Sessions
```
REDIS_*           # Redis configuration
CACHE_*           # Cache-specific settings
SESSION_*         # Session storage config
```

### Search
```
MEILISEARCH_*     # Meilisearch configuration
SEARCH_*          # Search-specific settings
```

### Web & API
```
PHX_*             # Phoenix framework config
PORT              # HTTP server port
URL_SCHEME        # http or https
SECRET_KEY_BASE   # Session/cookie signing
LIVE_VIEW_SIGNING_SALT  # LiveView signing
```

### Authentication
```
JWT_*             # JWT configuration
MCP_JWT_SECRET    # MCP token signing
```

### LLM Providers
```
ANTHROPIC_API_KEY # Claude
OPENAI_API_KEY    # GPT
GEMINI_API_KEY    # Gemini
GROQ_API_KEY      # Groq
MISTRAL_API_KEY   # Mistral
OLLAMA_BASE_URL   # Ollama
LLM_DEFAULT_PROVIDER  # Default provider
```

### Payments
```
STRIPE_SECRET_KEY # Stripe API key (sensitive)
STRIPE_PUBLIC_KEY # Stripe publishable key
STRIPE_WEBHOOK_SECRET # Webhook signing (sensitive)
STRIPE_TRIAL_DAYS # Trial configuration
```

### OAuth
```
GOOGLE_CLIENT_ID  # OAuth client ID
GOOGLE_CLIENT_SECRET  # OAuth secret (sensitive)
GITHUB_CLIENT_ID  # GitHub OAuth
GITHUB_CLIENT_SECRET  # GitHub secret (sensitive)
MICROSOFT_CLIENT_ID   # Microsoft OAuth
MICROSOFT_CLIENT_SECRET   # Microsoft secret (sensitive)
```

### Secrets Management
```
VAULT_ADDR        # Vault server address
VAULT_TOKEN       # Vault auth token (sensitive)
VAULT_PATH        # Vault secret path
DOPPLER_TOKEN     # Doppler API token (sensitive)
```

## Type Conventions

### Numeric Values
```
{OPTION}_PORT         # Always numeric (5432, not "5432")
{OPTION}_SIZE         # Always numeric (10, not "10")
{OPTION}_TIMEOUT      # Always milliseconds (5000)
{OPTION}_HOURS        # Always hours (1, 24)
{OPTION}_RATE         # Float 0.0-1.0 (0.1, 1.0)
```

### Boolean Flags
```
{OPTION}_ENABLED      # true/false
{OPTION}_DISABLED     # true/false
FORCE_SSL             # true/false
{SERVICE}_SSL         # true/false
```

### Enum Values
```
LOG_LEVEL             # debug|info|warn|error (lowercase)
LOG_FORMAT            # text|json
URL_SCHEME            # http|https
JWT_ALGORITHM         # hs256|rs256
LLM_DEFAULT_PROVIDER  # anthropic|openai|gemini|groq|mistral|ollama
```

### Paths and URLs
```
DATABASE_URL          # Full Postgres URL
REDIS_URL             # Full Redis URL
VAULT_ADDR            # Full Vault server address
MEILISEARCH_HOST      # Full Meilisearch URL
OLLAMA_BASE_URL       # Full Ollama URL
```

## Sensitive Variables

Variables containing secrets are documented but never have special prefix:

```
# ✓ Correct: No special prefix
DB_PASSWORD
ANTHROPIC_API_KEY
STRIPE_SECRET_KEY
GITHUB_TOKEN
MCP_JWT_SECRET
SECRET_KEY_BASE
```

Mark as sensitive in code:

```elixir
# In schema.exs
%{
  name: :password,
  env_var: "DB_PASSWORD",
  type: :string,
  sensitive: true,  # ← Indicates this shouldn't be logged
  description: "..."
}
```

Sensitive fields are redacted in:
- Application logs
- Error messages
- Configuration dumps
- Audit logs

## Complete Reference

### Database
| Variable | Type | Default | Required | Notes |
|----------|------|---------|----------|-------|
| DB_HOST | string | localhost | dev only | Hostname or IP |
| DB_PORT | integer | 5432 | dev only | 1-65535 |
| DB_USER | string | postgres | dev only | Database user |
| DB_PASSWORD | string | — | prod | Sensitive |
| DB_NAME | string | prismatic_env | dev only | Database name |
| DB_POOL_SIZE | integer | 10 (dev) / 20 (prod) | — | 5-200 |
| DB_TIMEOUT | integer | 5000 (dev) / 15000 (prod) | — | Milliseconds |
| DB_STATEMENT_TIMEOUT | integer | 5000 (dev) / 15000 (prod) | — | Milliseconds |
| ECTO_IPV6 | boolean | false | — | Enable IPv6 |
| DB_PREPARE | enum | named | — | named, unnamed |
| DB_STACKTRACE | boolean | true (dev) / false (prod) | — | — |
| DB_LOG | boolean | true (dev) / false (prod) | — | — |
| DATABASE_URL | string | — | staging | Alternative URL format |

### Redis
| Variable | Type | Default | Required | Notes |
|----------|------|---------|----------|-------|
| REDIS_HOST | string | localhost | — | Hostname or IP |
| REDIS_PORT | integer | 6379 | — | 1-65535 |
| REDIS_PASSWORD | string | — | — | Sensitive |
| REDIS_DATABASE | integer | 0 | — | 0-15 |
| REDIS_POOL_SIZE | integer | 10 | — | 5-100 |
| REDIS_TIMEOUT | integer | 5000 | — | Milliseconds |
| REDIS_SSL | boolean | false (dev) / true (prod) | — | — |
| REDIS_URL | string | — | — | Alternative URL format |

### JWT & Security
| Variable | Type | Default | Required | Notes |
|----------|------|---------|----------|-------|
| MCP_JWT_SECRET | string | — | prod | Min 32 bytes |
| SECRET_KEY_BASE | string | — | prod | Min 64 bytes |
| JWT_ALGORITHM | enum | hs256 (dev) / rs256 (prod) | — | hs256, hs512, rs256 |
| JWT_ISSUER | string | prismatic-platform | — | — |
| JWT_AUDIENCE | string | mcp-api | — | — |
| JWT_EXPIRATION_HOURS | integer | 1 | — | 1-24 |
| JWT_REFRESH_HOURS | integer | 24 | — | 1-720 |

### Web
| Variable | Type | Default | Required | Notes |
|----------|------|---------|----------|-------|
| PHX_HOST | string | localhost | — | Hostname for URL generation |
| PORT | integer | 4000 | — | 1024-65535 |
| URL_SCHEME | enum | http (dev) / https (prod) | — | http, https |
| FORCE_SSL | boolean | false (dev) / true (prod) | — | Redirect HTTP to HTTPS |
| LIVE_VIEW_SIGNING_SALT | string | phx_signing_salt | — | Salt for LiveView |

### LLM Providers
| Variable | Type | Default | Required | Notes |
|----------|------|---------|----------|-------|
| ANTHROPIC_API_KEY | string | — | prod | Sensitive |
| OPENAI_API_KEY | string | — | — | Optional |
| GEMINI_API_KEY | string | — | — | Optional |
| GROQ_API_KEY | string | — | — | Optional |
| MISTRAL_API_KEY | string | — | — | Optional |
| OLLAMA_BASE_URL | string | http://localhost:11434 | — | — |
| LLM_DEFAULT_PROVIDER | enum | anthropic | — | anthropic, openai, etc. |

### Logging
| Variable | Type | Default | Required | Notes |
|----------|------|---------|----------|-------|
| LOG_LEVEL | enum | debug (dev) / info (prod) | — | debug, info, warn, error |
| LOG_FORMAT | enum | text (dev) / json (prod) | — | text, json |
| TELEMETRY_ENABLED | boolean | true | — | — |
| PROMETHEUS_PORT | integer | 9568 | — | 1024-65535 |
| TRACE_SAMPLE_RATE | float | 1.0 (dev) / 0.1 (prod) | — | 0.0-1.0 |

## Examples

### Development (.env.local)
```bash
DB_HOST=localhost
DB_PORT=5432
DB_USER=postgres
DB_PASSWORD=postgres
DB_NAME=prismatic_dev
ANTHROPIC_API_KEY=sk-ant-dev-key
LOG_LEVEL=debug
PORT=4000
```

### Staging (.env.staging)
```bash
DB_HOST=staging-db.internal
DB_POOL_SIZE=15
REDIS_HOST=staging-redis.internal
LOG_LEVEL=info
LOG_FORMAT=json
TRACE_SAMPLE_RATE=0.5
URL_SCHEME=https
FORCE_SSL=true
```

### Production (via Doppler)
```bash
doppler secrets set DB_HOST=prod-db.internal
doppler secrets set DB_PASSWORD=xxxxx
doppler secrets set ANTHROPIC_API_KEY=sk-ant-prod-xxx
doppler secrets set STRIPE_SECRET_KEY=sk_live_xxx
doppler secrets set LOG_LEVEL=info
doppler secrets set TRACE_SAMPLE_RATE=0.1
```

## Validation Rules

### Type Coercion
- Integers: "5432" → 5432
- Booleans: "true", "yes", "1", "on" → true
- Enums: "prod" → :prod
- Lists: "a,b,c" or ["a","b","c"] → ["a", "b", "c"]

### Bounds Checking
```
PORT: 1024-65535
DB_POOL_SIZE: 5-200
TRACE_SAMPLE_RATE: 0.0-1.0
JWT_EXPIRATION_HOURS: 1-24
```

### Minimum Length
```
MCP_JWT_SECRET: minimum 32 bytes
SECRET_KEY_BASE: minimum 64 bytes
```

## Related Documentation

- [Configuration System Architecture](../architecture/configuration-system.md)
- [Configuration Deployment Guide](../operations/configuration-deployment-guide.md)
