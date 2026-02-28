# Fly.io Port 8080 Warning Fix - Incident Postmortem

**Date**: 2026-01-16
**Incident Type**: Configuration Issue
**Severity**: Low
**Service Impact**: None (warning only)

## Problem Description

Fly.io deployment health checks were generating the following warning message:
```
WARNING app not listening on port 8080
```

This warning appeared despite the application functioning normally. The warning indicated that Fly.io's internal port detection was not properly recognizing the Phoenix application's listening port.

## Root Cause Analysis

The production endpoint configuration in `config/runtime.exs` was missing an explicit port binding in the HTTP configuration block. The configuration at lines 264-273 specified the IP binding but not the port:

```elixir
config :sparkline, SparklineWeb.Endpoint,
  url: [host: host, port: 443, scheme: "https"],
  http: [
    # Enable IPv6 and bind on all interfaces.
    ip: {0, 0, 0, 0, 0, 0, 0, 0}
  ],
  secret_key_base: secret_key_base
```

While the application had a general port configuration at line 24 for non-production environments:
```elixir
config :sparkline, SparklineWeb.Endpoint,
  http: [port: String.to_integer(System.get_env("PORT", "4002"))]
```

The production-specific configuration block (starting at line 196) was overriding this with its own HTTP configuration that lacked the port specification. Phoenix was still binding to a port through defaults, but Fly.io's health check system could not detect it reliably.

## Before / After Code

### Before (sparkline/config/runtime.exs, lines 264-273)
```elixir
  config :sparkline, SparklineWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      # Enable IPv6 and bind on all interfaces.
      # Set it to  {0, 0, 0, 0, 0, 0, 0, 1} for local network only access.
      # See the documentation on https://hexdocs.pm/bandit/Bandit.html#t:options/0
      # for details about using IPv6 vs IPv4 and loopback vs public addresses.
      ip: {0, 0, 0, 0, 0, 0, 0, 0}
    ],
    secret_key_base: secret_key_base
```

### After (sparkline/config/runtime.exs, lines 264-274)
```elixir
  config :sparkline, SparklineWeb.Endpoint,
    url: [host: host, port: 443, scheme: "https"],
    http: [
      # Enable IPv6 and bind on all interfaces.
      # Set it to  {0, 0, 0, 0, 0, 0, 0, 1} for local network only access.
      # See the documentation on https://hexdocs.pm/bandit/Bandit.html#t:options/0
      # for details about using IPv6 vs IPv4 and loopback vs public addresses.
      ip: {0, 0, 0, 0, 0, 0, 0, 0},
      port: String.to_integer(System.get_env("PORT") || "8080")
    ],
    secret_key_base: secret_key_base
```

## Explanation of Fix

The fix works by explicitly configuring the Phoenix Endpoint HTTP port using Fly.io's PORT environment variable.

**Phoenix Behavior**: Phoenix's Endpoint configuration requires explicit port binding in the `http` configuration map. When the port key is missing, Phoenix may use defaults from elsewhere in the configuration hierarchy, leading to ambiguous behavior.

**Fly.io Behavior**: Fly.io sets the PORT environment variable (typically to 8080) and expects applications to bind to this port on all interfaces (0.0.0.0 or :: for IPv6). Fly.io's health check system verifies that the application is listening on the specified PORT.

The fix ensures:
1. Phoenix explicitly binds to the PORT environment variable value
2. Falls back to port 8080 if PORT is not set (matching Fly.io's default)
3. The port binding is in the same http configuration block as the IP binding, ensuring they work together

## Scope Confirmation

**Files Modified**:
- `sparkline/config/runtime.exs` (1 line added at line 272)

**What Was NOT Changed**:
- No changes to non-production configuration (lines 1-195)
- No changes to staging configuration (lines 170-194)
- No changes to database configuration (lines 202-246)
- No changes to email configuration (lines 314-367)
- No changes to URL configuration (line 265)
- No changes to secret key base handling (lines 253-259, 273)
- No changes to IPv6 binding (line 271)
- No formatting or whitespace changes
- No refactoring of existing code

## Risk Assessment

**Risk Level**: Minimal

**Why This Is Safe**:
1. **Additive change only** - Adding the port specification does not remove or modify any existing behavior
2. **Standard Phoenix pattern** - This is the documented way to configure Phoenix endpoint ports
3. **Environment variable precedence** - Uses Fly.io's PORT variable when available, ensuring compatibility
4. **Sensible default** - Falls back to 8080, which is Fly.io's standard internal port
5. **No behavior change** - The application was already binding to a port; this just makes it explicit
6. **Isolated to production** - Change is within the `if config_env() == :prod do` block
7. **No dependency changes** - No new libraries, no version changes, no build system modifications

## Verification Steps

1. **Deploy to Fly.io staging/production**:
   ```bash
   fly deploy
   ```

2. **Check Fly.io logs for the warning**:
   ```bash
   fly logs | grep -i "not listening on port"
   ```
   Expected: No warning messages about port 8080

3. **Verify application is listening on correct port**:
   ```bash
   fly ssh console
   netstat -tlnp | grep 8080
   ```
   Expected: Phoenix process listening on :::8080

4. **Check health endpoint**:
   ```bash
   fly status
   ```
   Expected: All instances showing as "healthy"

5. **Verify internal connectivity**:
   ```bash
   fly ssh console
   curl -I http://localhost:8080/health
   ```
   Expected: HTTP 200 response

6. **Monitor deployment metrics**:
   - Check Fly.io dashboard for health check status
   - Verify no increase in restart frequency
   - Confirm successful health check passes

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
