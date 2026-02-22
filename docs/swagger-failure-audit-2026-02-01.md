# SWAGGER ACCESSIBILITY AUDIT REPORT

**Date**: 2026-02-01
**Status**: ❌ SWAGGER INACCESSIBLE
**Root Cause**: PRISMATIC_API NOT INCLUDED IN RELEASE/STARTUP

## Evidence Chain

| Evidence | Finding | Impact |
|----------|---------|--------|
| Process killed during compilation | Server crashed with SIGTERM when build lock was already held (process 58835) | No server listening on ANY port |
| `mix.exs:529-536` - Release config | `prismatic_api` NOT in application list for prismatic release | App never starts |
| `mix.exs:557-560` - Perimeter release | `prismatic_api` NOT in perimeter release either | Not started in perimeter mode |
| `apps/prismatic_kernel/lib/prismatic_kernel/product_config.ex:59-79` | `prismatic_api` NOT in disabled list for perimeter product | Not explicitly disabled but not enabled either |
| `apps/prismatic_api/config/dev.exs:7` | Configured to run on port 4004 | Port would be correct IF app was started |
| `apps/prismatic_api/lib/prismatic_api/router.ex:31,36-39` | References `PrismaticWeb.Plugs.APIAuth` and `PrismaticWeb.Plugs.RateLimiter` | Dependencies exist and compile |
| `apps/prismatic_api/lib/prismatic_api/router.ex:46-47` | Routes `/api/openapi` and `/api/swaggerui` properly defined | Routes configured correctly |
| `apps/prismatic_api/lib/prismatic_api/application.ex:8-13` | Application supervision tree properly defined | App structure is correct |
| `curl: (7) Failed to connect` | No server listening on ports 4000-4004 | Complete server failure |
| `netstat` output | No LISTEN sockets on expected ports | Server never started |

## Primary Failure Analysis

### Why Server Didn't Start

1. **Build Lock Contention**: Process 58835 was holding a build lock when SIGTERM was received, suggesting a compilation deadlock or resource exhaustion
2. **SIGTERM Signal**: Server process was forcefully terminated during compilation phase, before it could even start listening
3. **Missing Application Registration**: The fundamental issue is that `prismatic_api` is NOT registered in any release configuration:
   - Not in main `prismatic` release (lines 529-536 of umbrella mix.exs)
   - Not in `perimeter` release (lines 557-560)
   - Not in any product mode configuration

### Why Swagger Endpoint Not Accessible

1. **Application Never Started**: Since `prismatic_api` is not in the release applications list, it never starts
2. **No Supervisor Started**: Without app registration, `PrismaticApi.Application.start/2` is never called
3. **No Endpoint Started**: `PrismaticApi.Endpoint` (port 4004) never binds to socket
4. **No Routes Active**: Router with Swagger paths never gets mounted

## Required Fixes (Priority Order)

### 1. **P0 Critical**: Add prismatic_api to Release Configuration

**File**: `/Users/linhnguyen/dev/prismatic-platform/mix.exs`

```elixir
defp releases do
  [
    prismatic: [
      applications: [
        prismatic: :permanent,
        prismatic_web: :permanent,
        prismatic_api: :permanent,  # ADD THIS LINE
        prismatic_crawler: :permanent,
        # ... rest of apps
      ]
    ],
    perimeter: [
      applications: [
        prismatic_perimeter_core: :permanent,
        prismatic_perimeter: :permanent,
        prismatic_api: :permanent  # ADD THIS LINE (optional for perimeter)
      ]
    ]
  ]
end
```

### 2. **P1 Required**: Update Product Config for Perimeter Mode

**File**: `/Users/linhnguyen/dev/prismatic-platform/apps/prismatic_kernel/lib/prismatic_kernel/product_config.ex`

```elixir
perimeter: %{
  apps: %{
    core: [:prismatic_perimeter, :prismatic_perimeter_web],
    required: [
      :prismatic_kernel,
      :prismatic_perimeter_core
    ],
    optional: [
      :prismatic_api,  # ADD THIS LINE
      :prismatic_compliance,
      # ... rest
    ]
  }
}
```

### 3. **P2 Enhancement**: Add prismatic_api to Main Application Dependencies

**File**: `/Users/linhnguyen/dev/prismatic-platform/apps/prismatic/mix.exs`

```elixir
defp deps do
  [
    # ... existing deps
    {:prismatic_api, in_umbrella: true}  # ADD THIS LINE
  ]
end
```

## Verification Steps

After applying fixes:

- [ ] Run `mix deps.get` to ensure dependencies are resolved
- [ ] Run `mix compile --warnings-as-errors` to verify clean compilation
- [ ] Start server with `MIX_ENV=dev mix phx.server`
- [ ] Check port 4004 is listening: `netstat -an | grep 4004`
- [ ] Test health endpoint: `curl http://localhost:4004/api/v1/health`
- [ ] Access Swagger UI: `curl http://localhost:4004/api/swaggerui`
- [ ] Fetch OpenAPI spec: `curl http://localhost:4004/api/openapi`

## Expected Result After Fixes

- Server starts cleanly with log: `[info] Running PrismaticApi.Endpoint with Bandit 1.10.2 at 127.0.0.1:4004 (http)`
- Port 4004 shows in `netstat` as LISTEN state
- Swagger UI accessible at http://localhost:4004/api/swaggerui
- OpenAPI spec returns valid JSON at http://localhost:4004/api/openapi
- Health endpoint returns `{"status":"ok","registry_size":N}` at http://localhost:4004/api/v1/health
- Endpoints list available at http://localhost:4004/api/v1/endpoints

## Additional Notes

The `prismatic_api` application is fully implemented with:
- Proper supervision tree (PrismaticApi.Application)
- Phoenix Endpoint configured for port 4004
- Router with OpenAPI/Swagger routes defined
- All dependencies available (phoenix, open_api_spex, bandit)

The ONLY issue preventing Swagger access is that the application is not registered to start in any release or product configuration. This is a simple configuration oversight that can be fixed by adding `prismatic_api` to the appropriate application lists.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
