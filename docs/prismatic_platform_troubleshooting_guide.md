# Prismatic Platform Troubleshooting Guide

This guide provides a comprehensive reference for diagnosing and resolving common issues encountered in the Prismatic platform. It is structured for Elixir/Phoenix engineers and covers log analysis, root cause explanations, and actionable remediation steps.

---

## 1. Log Summary

### Key Log Events and Issues

- **Batch Flush Triggers**: Logs indicating batch operations (e.g., telemetry, metrics, or event batches) being flushed, often due to size or time thresholds.
- **Handler Failures**: Errors from event, telemetry, or process handlers failing to process messages or data.
- **Telemetry Errors**: Issues in collecting, reporting, or exporting telemetry data, including metric retrieval failures.
- **Health Check Failures**: Logs showing failed health or diagnostic checks for system components or adapters.
- **Metric Retrieval Errors**: Failures when fetching or aggregating metrics, often from adapters or storage backends.
- **GenServer Timeouts**: `GenServer` processes timing out, typically due to long-running operations or deadlocks.
- **Health/Diagnostic Check Execution**: Logs of scheduled or on-demand health/diagnostic checks, including their outcomes.
- **Routing Errors**: HTTP 404s, 405s, or Phoenix router errors, often due to misconfigured routes or missing handlers.
- **File-Not-Found Warnings**: Warnings about missing static assets, configuration files, or migration scripts.

---

## 2. Root Cause Analysis

### Adapter Not Found

- **Likely Causes**: Misconfigured or missing storage/telemetry adapters; incorrect adapter names in configuration; missing dependencies.
- **Relevant Components**: [`prismatic_core/schema/storage/adapter.ex`](apps/prismatic_core/lib/prismatic_core/schema/storage/adapter.ex:1), [`prismatic_storage_ecto/adapters/ecto_adapter.ex`](apps/prismatic_storage_ecto/lib/prismatic_storage_ecto/adapters/ecto_adapter.ex:1), [`prismatic_storage_redis/adapters/redis_adapter.ex`](apps/prismatic_storage_redis/lib/prismatic_storage_redis/adapters/redis_adapter.ex:1).

### Telemetry/Metric Failures

- **Likely Causes**: Telemetry event handlers not registered; metric definitions missing or invalid; backend service unavailable; data shape mismatches.
- **Relevant Components**: [`prismatic_core/utils/telemetry.ex`](apps/prismatic_core/lib/prismatic_core/utils/telemetry.ex:1), [`prismatic_core/utils/logging.ex`](apps/prismatic_core/lib/prismatic_core/utils/logging.ex:1).

### GenServer Timeouts

- **Likely Causes**: Long-running synchronous calls; deadlocks; resource contention; unhandled process crashes.
- **Relevant Components**: [`prismatic_agents/health/monitor.ex`](apps/prismatic_agents/lib/prismatic_agents/health/monitor.ex:1), [`prismatic_agents/runtime/agent.ex`](apps/prismatic_agents/lib/prismatic_agents/runtime/agent.ex:1).

### Failed Health/Diagnostic Checks

- **Likely Causes**: Downstream service outages; misconfigured health check intervals; missing or failing diagnostic scripts.
- **Relevant Components**: [`prismatic_agents/health/monitor.ex`](apps/prismatic_agents/lib/prismatic_agents/health/monitor.ex:1).

### Routing Errors

- **Likely Causes**: Missing or misconfigured Phoenix routes; incorrect HTTP verbs; controller or LiveView module not found.
- **Relevant Components**: [`prismatic_web`](apps/prismatic_web/), especially router and LiveView modules.

### File-Not-Found Warnings

- **Likely Causes**: Static asset pipeline misconfiguration; missing migration or seed files; incorrect file paths in code or configs.
- **Relevant Components**: [`prismatic_web/priv/`](apps/prismatic_web/priv/), [`prismatic_web/scripts/`](apps/prismatic_web/scripts/).

---

## 3. Remediation Steps

### Adapter Not Found

- **Immediate Resolution**
  - Verify adapter configuration in `config/*.exs` files.
  - Ensure the adapter module is implemented and compiled.
  - Check for typos in adapter names.
  - Confirm all dependencies are included in `mix.exs` and run `mix deps.get`.
- **Observability**
  - Add logging for adapter initialization and selection.
  - Emit telemetry events for adapter load failures.
- **Reliability**
  - Write tests for adapter discovery and fallback logic.
  - Document supported adapters and configuration patterns.

### Telemetry/Metric Failures

- **Immediate Resolution**
  - Register all required telemetry handlers at application startup.
  - Validate metric definitions and ensure backend services are reachable.
  - Check for data shape mismatches in telemetry events.
- **Observability**
  - Enhance logs for telemetry event dispatch and handler errors.
  - Set up alerts for missing or failed metric exports.
- **Reliability**
  - Add integration tests for telemetry pipelines.
  - Use property-based tests for metric data validation.

### GenServer Timeouts

- **Immediate Resolution**
  - Refactor long-running operations to use `Task` or async patterns.
  - Increase timeout values only if justified.
  - Investigate and resolve deadlocks or resource contention.
- **Observability**
  - Log GenServer call durations and timeouts.
  - Emit telemetry for process crashes and restarts.
- **Reliability**
  - Add supervision strategies for critical GenServers.
  - Write tests for process recovery and timeout scenarios.

### Failed Health/Diagnostic Checks

- **Immediate Resolution**
  - Review and update health check endpoints and intervals.
  - Ensure all dependencies/services are running and accessible.
  - Fix or replace failing diagnostic scripts.
- **Observability**
  - Log all health check attempts and results.
  - Set up alerts for repeated or critical health check failures.
- **Reliability**
  - Implement fallback or degraded modes for partial outages.
  - Add tests for health check logic and failure handling.

### Routing Errors

- **Immediate Resolution**
  - Audit Phoenix router for missing or misconfigured routes.
  - Ensure all controller/LiveView modules exist and are correctly named.
  - Use `mix phx.routes` to verify route availability.
- **Observability**
  - Log all routing errors with request context.
  - Monitor for spikes in 404/405 errors.
- **Reliability**
  - Add tests for route coverage and expected HTTP verbs.
  - Document route structure and naming conventions.

### File-Not-Found Warnings

- **Immediate Resolution**
  - Verify all static assets and migration/seed files exist at expected paths.
  - Rebuild static assets with `mix assets.deploy` or equivalent.
  - Update code/configs to reference correct file paths.
- **Observability**
  - Log missing file events with full path and context.
  - Monitor for repeated file-not-found warnings.
- **Reliability**
  - Add CI checks for required files.
  - Document asset and migration file management practices.

---

**For all issues:**  
After remediation, always run `mix precommit` to ensure code quality and pass all checks. Maintain up-to-date documentation and tests to prevent regressions.

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
