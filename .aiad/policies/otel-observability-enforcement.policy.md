# OTEL (Observability Telemetry Enforcement Layer) Doctrine Policy

**Version**: 1.0.0
**Authority**: ARCHER SUPREME (COSMIC CLEARANCE)
**Enforcement**: MANDATORY - Pre-commit hook `.githooks/pre-commit.d/32-otel-enforcement`
**Status**: ACTIVE

---

## Purpose

Enforce observability: GenServers must emit telemetry, controllers/LiveViews must log, rescue blocks must log, supervisors must log startup, and external API calls must be instrumented.

## Checks

| # | Check | Pattern Detected | Risk |
|---|-------|-----------------|------|
| 1 | **GENSERVER_TELEMETRY** | GenServer without telemetry/logging | Invisible process |
| 2 | **CONTROLLER_LOGGING** | Controller/LiveView without logging | Untracked requests |
| 3 | **SILENT_RESCUE** | Rescue block without Logger call | Hidden errors |
| 4 | **SUPERVISOR_LOGGING** | Supervisor without startup logging | Invisible supervision tree |
| 5 | **API_INSTRUMENTATION** | External HTTP call without telemetry | Unmonitored dependency |

## Compliance Markers

```elixir
# OTEL:EXEMPT             - Exempt from all OTEL checks
# OTEL:NO_TELEMETRY_OK    - GenServer without telemetry (stateless)
# OTEL:NO_LOGGING_OK      - Controller without logging (passthrough)
# OTEL:SILENT_RESCUE_OK   - Rescue without logging (intentional)
# OTEL:NO_STARTUP_LOG_OK  - Supervisor without startup log
# OTEL:NO_INSTRUMENT_OK   - API calls without instrumentation
```

## Integration

```bash
just validate-otel    # Run OTEL validation
```
