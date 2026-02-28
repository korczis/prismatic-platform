# CLAUDE.md - AppIde

## Overview

**AppIde** is a browser-based Claude Code IDE interface built on Phoenix LiveView. It provides a secure, job-based architecture for AI-assisted development through the browser -- no direct shell access, all operations run through supervised jobs with audit logging.

**Status**: Foundation Complete
**Version**: 0.1.0
**Architecture**: Elixir/OTP with Phoenix LiveView

## Purpose

Provide a browser-based development interface with:

- **File exploration** - Navigate workspace directories in the sidebar
- **Code viewing** - Read file contents in the main editor area
- **Job-based execution** - All operations submit as supervised, audited jobs
- **Session management** - Isolated sessions with workspace allowlisting
- **Security-first** - Path validation, rate limiting, audit logging

## Architecture

### Directory Structure

```
apps/app_ide/
  lib/app_ide/
    application.ex           # OTP Application with ProductGate
    jobs/
      supervisor.ex          # Task.Supervisor for job execution
      registry.ex            # ETS-backed job lifecycle tracking
      executor.ex            # Secure job execution with path validation
    security/
      path_validator.ex      # Path traversal and sensitive file blocking
      rate_limiter.ex        # Per-session sliding window rate limiting
    session/
      registry.ex            # Session management with ETS and auto-cleanup
    telemetry/
      supervisor.ex          # Telemetry metrics and periodic measurements
      audit_logger.ex        # Immutable audit trail via telemetry events
  lib/app_ide_web/
    endpoint.ex              # Phoenix endpoint on configurable port
    router.ex                # /ide routes with browser and API pipelines
    components/
      core_components.ex     # IDE-specific UI components (panels, file tree, terminal)
      layouts.ex             # Root and app layouts
      layouts/
        root.html.heex       # Dark theme HTML shell with TailwindCSS CDN
        app.html.heex        # App layout wrapper with flash messages
    controllers/
      health_controller.ex   # /ide/api/health endpoint
      error_html.ex          # HTML error rendering
      error_json.ex          # JSON error rendering
    live/
      ide_live.ex            # Main IDE LiveView (explorer, editor, terminal)
    plugs/                   # (reserved for auth middleware)
```

### Supervision Tree

```
AppIde.Supervisor
  Phoenix.PubSub (AppIde.PubSub)
  AppIde.Telemetry.Supervisor
    telemetry_poller
  AppIde.Session.Registry        # GenServer: session management
  AppIde.Jobs.Supervisor
    Task.Supervisor              # Job execution
    AppIde.Jobs.Registry         # GenServer: job lifecycle
  AppIde.Telemetry.AuditLogger  # GenServer: audit trail
  AppIdeWeb.Endpoint             # Phoenix web endpoint
```

### Security Model

| Layer | Mechanism |
|-------|-----------|
| **Workspace Allowlist** | Only pre-approved directories accessible |
| **Path Validation** | Blocks traversal, sensitive files, symlink escape |
| **Rate Limiting** | Per-session sliding window (60 ops/min default) |
| **Job Isolation** | All operations run as supervised tasks |
| **Audit Logging** | Telemetry-based immutable audit trail |
| **Session Timeout** | Auto-cleanup of idle sessions (1hr default) |

## Configuration

```elixir
config :app_ide,
  workspace_allowlist: ["/Users/dev/projects"],
  max_sessions: 10,
  session_timeout_ms: 3_600_000,
  max_job_duration_ms: 300_000,
  max_concurrent_jobs: 5,
  audit_enabled: true

config :app_ide, AppIdeWeb.Endpoint,
  url: [host: "localhost"],
  http: [port: 4006],
  secret_key_base: "...",
  render_errors: [
    formats: [html: AppIdeWeb.ErrorHTML, json: AppIdeWeb.ErrorJSON],
    layout: false
  ],
  pubsub_server: AppIde.PubSub,
  live_view: [signing_salt: "..."]
```

## Routes

| Route | Method | Description |
|-------|--------|-------------|
| `/ide` | GET | Workspace selector (session start) |
| `/ide/session/:id` | GET | Active IDE session |
| `/ide/api/health` | GET | Health check endpoint |
| `/ide/dev/dashboard` | GET | LiveDashboard (dev only) |

## Testing

```bash
mix test apps/app_ide
```

### Test Structure

- `test/app_ide/app_ide_test.exs` - Core module tests
- `test/app_ide/jobs/registry_test.exs` - Job lifecycle tests
- `test/app_ide/session/registry_test.exs` - Session management tests
- `test/app_ide/security/path_validator_test.exs` - Security tests
- `test/app_ide/security/rate_limiter_test.exs` - Rate limiting tests
- `test/app_ide_web/controllers/health_controller_test.exs` - API tests

## Dependencies

| Package | Purpose |
|---------|---------|
| `prismatic_kernel` | ProductGate for app gating |
| `prismatic_core` | Core traits and utilities |
| `prismatic_telemetry` | Telemetry integration |
| `phoenix` | Web framework |
| `phoenix_live_view` | Real-time UI |
| `bandit` | HTTP server |

## Related Documentation

- [Main Project](../../CLAUDE.md)
- [Prismatic Web](../prismatic_web/CLAUDE.md)

---

**Built for secure browser-based development.**

*AppIde v0.1.0 | Foundation*
*Last Updated: 2026-02-11*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
