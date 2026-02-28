# Process.sleep Elimination Inventory

**Generated**: 2025-10-25 **Total Files**: 99 **Total Sleep Calls**: 242

## Analysis Summary

### Category Breakdown

- **A. Rate Limiting**: 20-25 files (crawlers, OSINT clients, API clients)
- **B. Retry/Backoff**: 15-20 files (error recovery, orchestrators)
- **C. Health Checks**: 5-10 files (upgrade safety, executor)
- **D. Mocks (KEEP)**: 3 files (audio mock modules)
- **E. Stabilization**: 5-10 files (upgrade waiting, initialization)
- **F. UI/LiveView**: 10-15 files (progress simulation, fake delays)
- **G. Test Helpers/CLI**: 40-50 files (mix tasks, test utilities)

### Refactoring Priority

**Phase 1**: Core lib/ production code (exclude mocks, mix tasks) **Phase 2**: Mix tasks that run in
production context **Phase 3**: Test helper utilities (optional, lower priority)

## Detailed Inventory

### Category A: Rate Limiting (High Priority)

**Pattern**: Sleep after HTTP requests to respect API rate limits

Files:

1. apps/prismatic_crawler/lib/prismatic_crawler/czech_registry_crawler.ex (9 calls)
1. apps/prismatic_crawler/lib/prismatic_crawler/podnikatel_crawler.ex (1 call)
1. apps/prismatic_crawler/lib/prismatic_crawler/cli.ex (2 calls)
1. apps/prismatic_crawler/lib/prismatic_crawler/czech_registry_cli.ex (1 call)
1. apps/prismatic_crawler/lib/prismatic_crawler/zdenek_svoboda_investigation.ex (1 call)
1. apps/prismatic_property_intelligence/lib/prismatic_property_intelligence/cuzk_client.ex (2 calls)
1. apps/prismatic/lib/prismatic/crawler/idner_client.ex
1. apps/prismatic/lib/prismatic/osint/czech_legal/clients/base.ex
1. apps/prismatic/lib/prismatic/osint/czech_legal/clients/rate_limiter.ex
1. apps/prismatic/lib/prismatic/osint/enrichment/claude_client.ex
1. apps/prismatic_czech_courts/lib/prismatic_czech_courts/clients/req_client.ex

**Refactoring Strategy**:

- Convert to GenServer with state tracking last request time
- Use `handle_info({:execute_request, ...}, state)` pattern
- Schedule requests with `Process.send_after/3`
- Track pending requests and drop/queue based on policy

### Category B: Retry/Backoff (High Priority)

**Pattern**: Sleep between retry attempts with exponential backoff

Files:

1. apps/prismatic_agents/lib/prismatic_agents/coordination/task_router.ex (1 call)
1. apps/prismatic_audio/lib/prismatic_audio/stt/providers/assembly_ai.ex (1 call)
1. apps/social_fb/lib/social_fb/client.ex (4 calls)
1. apps/prismatic_storage/lib/prismatic_storage/router.ex (1 call)
1. apps/prismatic_storage/lib/prismatic_storage/retry_helper.ex
1. apps/prismatic_storage_redis/lib/prismatic_storage_redis.ex (1 call)
1. apps/prismatic/lib/prismatic/agents/validation/error_recovery.ex
1. apps/prismatic/lib/prismatic/osint/enrichment/orchestrator.ex
1. apps/prismatic/lib/prismatic/osint/investigation_orchestrator.ex
1. apps/prismatic_web/lib/prismatic_web/ops/crypto.ex (1 call)
1. apps/prismatic_web/lib/prismatic_web/ops/command_broker.ex (2 calls)

**Refactoring Strategy**:

- Replace with `handle_info({:retry, attempt, ...}, state)` pattern
- Use capped exponential backoff: `min(base * 2^attempt, max_backoff)`
- Schedule retry with `Process.send_after(self(), {:retry, ...}, backoff_ms)`
- Emit telemetry for retry attempts

### Category C: Health Checks (High Priority)

**Pattern**: Periodic health checks with sleep intervals

Files:

1. apps/prismatic/lib/prismatic/upgrades/executor.ex
1. apps/prismatic/lib/prismatic/upgrades/safety.ex
1. apps/prismatic_storage/lib/prismatic_storage/health.ex
1. apps/prismatic_storage/lib/prismatic_storage/metrics.ex (1 call)
1. apps/prismatic_storage_ets/lib/prismatic_storage_ets.ex (1 call)

**Refactoring Strategy**:

- Use `handle_info(:health_check, state)` pattern
- Schedule with `Process.send_after(self(), :health_check, interval)`
- Reschedule at end of handler for continuous monitoring

### Category D: Mocks (KEEP AS-IS)

**Pattern**: Simulate delays in mock implementations

Files:

1. apps/prismatic/lib/prismatic/audio/tts/mock.ex (2 calls)
1. apps/prismatic/lib/prismatic/audio/stt/mock.ex (1 call)
1. apps/prismatic_web/lib/prismatic_web/llm/client/stub.ex

**Decision**: Mock modules are acceptable to keep sleep for simulation purposes.

### Category E: Stabilization Waits (Medium Priority)

**Pattern**: Wait for system stabilization during upgrades

Files:

1. apps/prismatic/lib/prismatic/upgrades/executor.ex
1. apps/prismatic/lib/prismatic/upgrades/safety.ex
1. apps/prismatic_storage/lib/prismatic_storage/distributed_supervisor.ex
1. apps/prismatic/lib/prismatic/application.ex

**Refactoring Strategy**:

- Replace with state-based coordination
- Use `handle_info(:check_stability, state)` pattern
- Poll system state instead of blind waiting

### Category F: UI/LiveView Delays (Medium Priority)

**Pattern**: Artificial delays in UI streaming/progress

Files:

1. apps/prismatic_web/lib/prismatic_web/channels/mirror_channel.ex (1 call)
1. apps/prismatic_web/lib/prismatic_web/controllers/mirror_controller.ex (3 calls)
1. apps/prismatic_web/lib/prismatic_web/live/*.ex (multiple files)
1. apps/prismatic_web/lib/prismatic_web/prompts/execution_supervisor.ex

**Refactoring Strategy**:

- Use `handle_info(:stream_chunk, state)` for streaming
- Schedule chunks with `Process.send_after/3`
- For demo purposes, may use debouncing instead of delays

### Category G: Mix Tasks & CLI (Lower Priority)

**Pattern**: Progress display, user-facing delays, debugging helpers

Files:

- apps/prismatic/lib/mix/tasks/*.ex (multiple)
- apps/prismatic_web/lib/mix/tasks/*.ex (multiple)
- apps/prismatic_storage_meilisearch/lib/prismatic_storage_meilisearch.ex (1 call in wait_for_task)

**Decision**: Mix tasks often acceptable to have sleep (user-facing CLI tools), but should be
reviewed case-by-case.

## Refactoring Plan

### Phase 1: Core Production Code (Days 1-2)

Focus on Categories A, B, C in lib/ directories excluding:

- test/ directories
- Mock modules
- Mix tasks
- CLI utilities

Target: ~40-50 files, ~80-100 sleep calls

### Phase 2: Mix Tasks in Production (Day 3)

Review mix tasks that run in production context:

- Upgrade tasks
- Migration tasks
- Operational tasks

Target: ~10-15 files, ~20-30 sleep calls

### Phase 3: UI/LiveView (Day 4)

Review LiveView and streaming code:

- Replace with proper async patterns
- Maintain user experience

Target: ~10-15 files, ~30-40 sleep calls

## Telemetry Events

All refactored code will emit telemetry:

```elixir
# Rate limiting
:telemetry.execute(
  [:prismatic, :rate_limiter, :delayed],
  %{delay_ms: delay},
  %{module: __MODULE__, url: url}
)

# Retry
:telemetry.execute(
  [:prismatic, :retry, :scheduled],
  %{attempt: attempt, backoff_ms: backoff},
  %{module: __MODULE__, operation: operation_id}
)

# Health check
:telemetry.execute(
  [:prismatic, :health_check, :scheduled],
  %{interval_ms: interval},
  %{module: __MODULE__, check_type: type}
)
```

## Success Criteria

1. All Process.sleep/1 and :timer.sleep/1 removed from lib/ (excluding mocks)
1. All refactored code passes compilation with zero warnings
1. All tests pass
1. mix quality.gates passes
1. mix credo --strict passes
1. Telemetry events documented and tested
1. Performance characteristics maintained or improved

## Verification Commands

```bash
# Count remaining sleep calls (excluding test/, mocks)
find apps/*/lib -name "*.ex" | xargs grep -l "Process\.sleep\|:timer\.sleep" | \
  grep -v "test\|mock" | wc -l

# Compilation verification
mix compile --warnings-as-errors --force
MIX_ENV=test mix compile --warnings-as-errors
MIX_ENV=prod mix compile --warnings-as-errors

# Quality gates
mix credo --strict
mix quality.gates

# Test suite
mix test
```

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
