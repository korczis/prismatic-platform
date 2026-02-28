# auth/ - Authentication & Authorization

Production-grade security layer for the Prismatic Platform, covering JWT tokens, role-based access control, and rate limiting.

## Modules

| Module | Purpose |
|--------|---------|
| `jwt.ex` | RS256/HS256 JWT token generation, verification, and refresh with hot-swap support |
| `jwt_middleware.ex` | Plug-compatible middleware for JWT authentication in HTTP pipelines |
| `rbac.ex` | GenServer-based hierarchical RBAC with ETS-backed fast lookups |
| `rate_limiter.ex` | Sliding window rate limiter with per-user/per-IP/per-endpoint support |
| `rate_limiter_helpers.ex` | Helper functions for rate limiter integration |

## Role Hierarchy

```
super_admin
├── mcp_admin
│   ├── mcp_operator
│   └── mcp_viewer
├── system_admin
│   ├── system_operator
│   └── system_viewer
└── user
    └── guest
```

## Permission Model

Permissions follow `resource:action` pattern:

- `mcp:*` -- Full MCP access (super_admin only)
- `mcp:read` / `mcp:write` / `mcp:exec` / `mcp:events`
- `system:*` / `system:read` / `system:write`
- `agents:*` -- Agent management

## Rate Limiting

- **Algorithm**: Sliding window (more accurate than fixed windows)
- **Storage**: ETS with `read_concurrency: true`
- **Defaults**: 60 requests per 60-second window
- **Cleanup**: Automatic expiry sweep every 5 minutes
- **Feature flags**: Can be disabled globally via config

## Configuration

```elixir
config :prismatic_core, :jwt,
  algorithm: :rs256,
  issuer: "prismatic-platform",
  expiration_hours: 1
```
