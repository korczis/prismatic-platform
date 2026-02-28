# CLAUDE.md - PrismaticSDK

## Overview

Production-ready Elixir SDK for the Prismatic Platform APIs. Provides type-safe access to EASM, OSINT (120+ sources), sandboxed labs, threat intelligence, and compliance assessment services. Includes built-in rate limiting, circuit breaker, WebSocket support, and multi-auth (API key, JWT, OAuth 2.0).

**Status**: Active
**Architecture**: Elixir/OTP (Finch HTTP client + Telemetry)

## Key Modules

- `PrismaticSDK` - Main facade (client creation, health check, version)
- `PrismaticSDK.Client` - HTTP client with auth, retries, and configuration
- `PrismaticSDK.Perimeter` - EASM: attack surface discovery, security ratings
- `PrismaticSDK.OSINT` - Open source intelligence investigations
- `PrismaticSDK.Labs` - Sandboxed execution environment sessions
- `PrismaticSDK.RateLimit` - Token bucket rate limiting with burst support
- `PrismaticSDK.CircuitBreaker` - Fault tolerance for downstream services

## Usage

```elixir
client = PrismaticSDK.new(api_key: "pk_live_...")
{:ok, surface} = PrismaticSDK.Perimeter.discover(client, "example.com")
{:ok, rating} = PrismaticSDK.Perimeter.security_rating(client, "example.com")
```

## Testing

```bash
mix test --app prismatic_sdk
```

## Related

- [Main Project](../../CLAUDE.md)
- [PrismaticAPI](../prismatic_api/CLAUDE.md)
- [PrismaticPerimeter](../prismatic_perimeter/CLAUDE.md)
