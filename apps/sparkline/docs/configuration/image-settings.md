# Image Analysis Configuration Guide

## Overview

This guide covers all configuration options for the Sparkline image analysis feature, including security settings, performance tuning, and provider configuration.

## Configuration Files

Image analysis settings are configured in the following files:

1. **Runtime Configuration**: `config/runtime.exs` - Production settings
2. **Development Config**: `config/dev.exs` - Local development
3. **Test Config**: `config/test.exs` - Test environment
4. **Environment Variables**: `.env` files for secrets

## Core Configuration Options

### Image Processing Limits

Configure size and dimension limits for image processing:

```elixir
# config/runtime.exs
config :sparkline,
  # Maximum file size in bytes (default: 10MB)
  max_image_bytes: System.get_env("MAX_IMAGE_BYTES", "10000000") |> String.to_integer(),

  # Maximum image dimensions
  max_image_width: System.get_env("MAX_IMAGE_WIDTH", "4096") |> String.to_integer(),
  max_image_height: System.get_env("MAX_IMAGE_HEIGHT", "4096") |> String.to_integer(),

  # Maximum total pixels (width * height)
  max_image_pixels: System.get_env("MAX_IMAGE_PIXELS", "16000000") |> String.to_integer(),

  # Processing timeout in milliseconds
  image_fetch_timeout_ms: System.get_env("IMAGE_FETCH_TIMEOUT_MS", "5000") |> String.to_integer()
```

### Allowed Image Formats

Control which image formats are accepted:

```elixir
# config/runtime.exs
config :sparkline,
  # Allowed MIME types for images
  allowed_image_mime_types: [
    "image/jpeg",
    "image/jpg",
    "image/png",
    "image/webp"
    # Note: GIF deliberately excluded for security
  ],

  # Allowed file extensions (for validation)
  allowed_image_extensions: [".jpg", ".jpeg", ".png", ".webp"],

  # Block specific formats explicitly
  blocked_image_mime_types: ["image/gif", "image/svg+xml", "image/bmp"]
```

### Security Settings

#### SSRF Protection

Configure Server-Side Request Forgery protection:

```elixir
# config/runtime.exs
config :sparkline,
  # Blocked IP ranges (CIDR notation)
  blocked_ip_ranges: [
    "127.0.0.0/8",      # Loopback
    "10.0.0.0/8",       # Private network
    "172.16.0.0/12",    # Private network
    "192.168.0.0/16",   # Private network
    "169.254.169.254/32", # AWS metadata endpoint
    "fd00:ec2::254/128"  # AWS metadata endpoint (IPv6)
  ],

  # Blocked hostnames
  blocked_hosts: [
    "localhost",
    "127.0.0.1",
    "0.0.0.0",
    "metadata.google.internal",
    "metadata.goog",
    "metadata.aws",
    "169.254.169.254"
  ],

  # Additional custom blocked domains (regex patterns)
  blocked_domain_patterns: [
    ~r/\.local$/,
    ~r/\.internal$/,
    ~r/^10\.\d+\.\d+\.\d+$/
  ]
```

#### URL Validation

```elixir
# config/runtime.exs
config :sparkline,
  # Require HTTPS for all image URLs
  require_https: true,

  # Maximum redirect follow depth (0 = no redirects)
  max_redirects: 0,

  # Validate SSL certificates
  verify_ssl: true,

  # SSL options for Hackney
  ssl_options: [
    verify: :verify_peer,
    depth: 3,
    cacerts: :public_key.cacerts_get()
  ]
```

### Vision Provider Configuration

#### OpenAI Vision Settings

```elixir
# config/runtime.exs
config :sparkline,
  vision_provider: :openai,

  # OpenAI API configuration
  openai_api_key: System.get_env("OPENAI_API_KEY"),
  openai_api_base: System.get_env("OPENAI_API_BASE", "https://api.openai.com/v1"),
  openai_model: System.get_env("OPENAI_VISION_MODEL", "gpt-4-vision-preview"),

  # Request settings
  openai_max_tokens: System.get_env("OPENAI_MAX_TOKENS", "500") |> String.to_integer(),
  openai_temperature: System.get_env("OPENAI_TEMPERATURE", "0.3") |> String.to_float(),

  # Retry configuration
  openai_max_retries: 3,
  openai_retry_delay_ms: 1000
```

#### Alternative Provider Support

```elixir
# config/runtime.exs
# Future support for multiple providers
config :sparkline,
  vision_providers: %{
    primary: :openai,
    fallback: :anthropic  # Future
  },

  # Provider-specific settings
  anthropic_api_key: System.get_env("ANTHROPIC_API_KEY"),
  anthropic_model: "claude-3-vision"
```

### Performance Tuning

#### Caching Configuration

```elixir
# config/runtime.exs
config :sparkline,
  # Enable vision result caching
  cache_vision_results: true,

  # Cache TTL in seconds (1 hour default)
  vision_cache_ttl: 3600,

  # Maximum cache size in MB
  vision_cache_max_size_mb: 100,

  # Cache implementation
  vision_cache_adapter: Sparkline.Cache.Redis,

  # Redis configuration for caching
  redis_url: System.get_env("REDIS_URL", "redis://localhost:6379")
```

#### Concurrency Settings

```elixir
# config/runtime.exs
config :sparkline,
  # Maximum concurrent vision API requests
  max_concurrent_vision_requests: 10,

  # Vision processing pool size
  vision_pool_size: System.schedulers_online() * 2,

  # Queue settings
  vision_queue_max_size: 100,
  vision_queue_timeout_ms: 30_000
```

### Monitoring and Telemetry

```elixir
# config/runtime.exs
config :sparkline,
  # Enable detailed telemetry
  vision_telemetry_enabled: true,

  # Telemetry sampling rate (0.0 to 1.0)
  vision_telemetry_sample_rate: 1.0,

  # Log levels for vision operations
  vision_log_level: :info,
  vision_error_log_level: :error,

  # Metrics backend
  metrics_backend: Sparkline.Metrics.Prometheus,

  # Alert thresholds
  vision_error_rate_threshold: 0.1,  # 10% error rate
  vision_latency_p99_threshold_ms: 5000  # 5 seconds
```

## Environment-Specific Configuration

### Development Environment

```elixir
# config/dev.exs
config :sparkline,
  # Relaxed limits for development
  max_image_bytes: 20_000_000,  # 20MB
  image_fetch_timeout_ms: 10_000,  # 10 seconds

  # Disable some security checks for local testing
  require_https: false,
  verify_ssl: false,

  # Verbose logging
  vision_log_level: :debug,

  # Mock provider for testing
  vision_provider: :mock,
  mock_vision_response: %{
    confidence: 0.85,
    traits: ["professional", "technical"],
    visual_elements: ["screenshot", "text-heavy"]
  }
```

### Test Environment

```elixir
# config/test.exs
config :sparkline,
  # Fast timeouts for tests
  image_fetch_timeout_ms: 100,

  # Small limits for testing edge cases
  max_image_bytes: 1_000_000,  # 1MB

  # Use mock provider
  vision_provider: :mock,

  # Deterministic responses
  mock_vision_deterministic: true,
  mock_vision_seed: 12345
```

### Production Environment

```elixir
# config/prod.exs
import Config

# All settings in runtime.exs for production
# This file only contains compile-time settings

config :sparkline,
  # Compile-time optimizations
  vision_compile_mode: :production
```

## Environment Variables

### Required Variables

```bash
# .env.production
OPENAI_API_KEY=sk-...
REDIS_URL=redis://...
DATABASE_URL=postgres://...
```

### Optional Variables with Defaults

```bash
# Image limits
MAX_IMAGE_BYTES=10000000           # 10MB
MAX_IMAGE_WIDTH=4096                # pixels
MAX_IMAGE_HEIGHT=4096               # pixels
MAX_IMAGE_PIXELS=16000000           # total pixels
IMAGE_FETCH_TIMEOUT_MS=5000         # 5 seconds

# Vision provider
OPENAI_VISION_MODEL=gpt-4-vision-preview
OPENAI_MAX_TOKENS=500
OPENAI_TEMPERATURE=0.3

# Performance
VISION_CACHE_TTL=3600               # 1 hour
MAX_CONCURRENT_VISION_REQUESTS=10

# Monitoring
VISION_TELEMETRY_ENABLED=true
VISION_LOG_LEVEL=info
```

## Configuration Validation

### Startup Validation

The application validates configuration at startup:

```elixir
defmodule Sparkline.Config.Validator do
  def validate_image_config! do
    config = Application.get_all_env(:sparkline)

    # Validate required settings
    unless config[:openai_api_key] do
      raise "OPENAI_API_KEY is required for vision analysis"
    end

    # Validate limits
    max_bytes = config[:max_image_bytes]
    if max_bytes > 50_000_000 do  # 50MB
      Logger.warning("max_image_bytes is very high: #{max_bytes}")
    end

    # Validate security settings
    if config[:require_https] == false and Mix.env() == :prod do
      raise "HTTPS must be required in production"
    end

    :ok
  end
end
```

### Runtime Validation

```elixir
# Check configuration at runtime
Sparkline.Config.get(:max_image_bytes)
# => 10_000_000

Sparkline.Config.validate!(:vision_provider)
# => :openai or raises

Sparkline.Config.all(:vision)
# => %{provider: :openai, api_key: "...", ...}
```

## Best Practices

### 1. Security-First Configuration

```elixir
# Always in production
config :sparkline,
  require_https: true,
  verify_ssl: true,
  max_redirects: 0,
  blocked_ip_ranges: [...complete list...]
```

### 2. Progressive Limits

Start with conservative limits and increase as needed:

```elixir
# Initial deployment
max_image_bytes: 5_000_000  # 5MB

# After monitoring
max_image_bytes: 10_000_000  # 10MB

# High-volume customers
max_image_bytes: 20_000_000  # 20MB
```

### 3. Monitoring-Driven Tuning

```elixir
# Monitor these metrics
vision_p50_latency_ms: < 1000
vision_p95_latency_ms: < 3000
vision_p99_latency_ms: < 5000
vision_error_rate: < 0.01
vision_timeout_rate: < 0.001
```

### 4. Graceful Degradation

```elixir
config :sparkline,
  # Continue if vision fails
  vision_required: false,

  # Fallback behavior
  vision_failure_mode: :continue_without_vision,

  # Default confidence for failed vision
  vision_failure_confidence: 0.5
```

### 5. Cost Management

```elixir
config :sparkline,
  # Rate limiting for cost control
  vision_rate_limit_per_minute: 100,
  vision_rate_limit_per_hour: 1000,

  # Budget alerts
  vision_daily_budget_usd: 100,
  vision_monthly_budget_usd: 2000
```

## Configuration Templates

### Minimum Production Configuration

```elixir
# config/runtime.exs - Minimum viable production config
config :sparkline,
  # Required
  openai_api_key: System.fetch_env!("OPENAI_API_KEY"),

  # Security (non-negotiable)
  require_https: true,
  verify_ssl: true,
  blocked_ip_ranges: ["127.0.0.0/8", "10.0.0.0/8", "172.16.0.0/12", "192.168.0.0/16"],

  # Basic limits
  max_image_bytes: 10_000_000,
  image_fetch_timeout_ms: 5_000
```

### High-Performance Configuration

```elixir
# config/runtime.exs - Optimized for performance
config :sparkline,
  # Provider
  openai_api_key: System.fetch_env!("OPENAI_API_KEY"),
  openai_max_tokens: 300,  # Reduce for speed
  openai_temperature: 0.1,  # More deterministic

  # Caching
  cache_vision_results: true,
  vision_cache_ttl: 7200,  # 2 hours
  redis_url: System.fetch_env!("REDIS_URL"),

  # Concurrency
  max_concurrent_vision_requests: 20,
  vision_pool_size: 16,

  # Aggressive timeouts
  image_fetch_timeout_ms: 3_000,
  vision_queue_timeout_ms: 10_000
```

### High-Security Configuration

```elixir
# config/runtime.exs - Maximum security
config :sparkline,
  # Strict validation
  require_https: true,
  verify_ssl: true,
  max_redirects: 0,

  # Comprehensive blocking
  blocked_ip_ranges: [
    "127.0.0.0/8", "10.0.0.0/8", "172.16.0.0/12",
    "192.168.0.0/16", "169.254.169.254/32",
    "::1/128", "fc00::/7", "fe80::/10"
  ],
  blocked_hosts: [...comprehensive list...],
  blocked_domain_patterns: [...patterns...],

  # Strict limits
  max_image_bytes: 5_000_000,  # 5MB only
  max_image_width: 2048,
  max_image_height: 2048,

  # No caching of sensitive data
  cache_vision_results: false,

  # Detailed audit logging
  vision_audit_log: true,
  vision_log_pii: false
```

## Troubleshooting Configuration Issues

### Common Problems

| Issue | Symptom | Solution |
|-------|---------|----------|
| Missing API key | `api_key_missing` errors | Set `OPENAI_API_KEY` environment variable |
| Timeouts | Frequent timeout errors | Increase `image_fetch_timeout_ms` |
| Memory issues | OOM errors | Reduce `max_image_bytes` and `max_image_pixels` |
| SSL errors | Certificate validation failures | Check `cacerts` configuration |
| Rate limiting | 429 errors from provider | Reduce `max_concurrent_vision_requests` |
| SSRF blocks | Legitimate URLs blocked | Review `blocked_ip_ranges` settings |

### Configuration Debugging

```elixir
# Check current configuration
iex> Application.get_all_env(:sparkline) |> Keyword.take([:max_image_bytes, :vision_provider])
[max_image_bytes: 10000000, vision_provider: :openai]

# Validate specific setting
iex> Sparkline.Config.validate_image_size(5_000_000)
{:ok, 5000000}

# Test configuration
iex> Sparkline.Config.test_vision_provider()
{:ok, %{provider: :openai, status: :connected, latency_ms: 145}}
```

### Health Checks

```elixir
# Add to your health check endpoint
defmodule SparklineWeb.HealthController do
  def check_vision_config(conn, _params) do
    config_status = %{
      provider: Application.get_env(:sparkline, :vision_provider),
      max_image_bytes: Application.get_env(:sparkline, :max_image_bytes),
      cache_enabled: Application.get_env(:sparkline, :cache_vision_results),
      ssl_required: Application.get_env(:sparkline, :require_https)
    }

    json(conn, %{
      status: "healthy",
      vision_config: config_status
    })
  end
end
```

## Configuration Migration

### From 1.1.0 to 1.2.0

```elixir
# Old configuration (1.1.0)
config :sparkline,
  api_timeout: 10_000

# New configuration (1.2.0)
config :sparkline,
  api_timeout: 10_000,  # Keep existing
  # Add new image settings
  max_image_bytes: 10_000_000,
  vision_provider: :openai,
  openai_api_key: System.get_env("OPENAI_API_KEY")
```

## Support

For configuration support:
- Documentation: https://docs.sparkline.com/configuration
- Examples: https://github.com/sparkline/config-examples
- Support: config-support@sparkline.com

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
