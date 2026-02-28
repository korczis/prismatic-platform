---
name: debug-investigation
description: Debug and fix issues with Epistemic Investigation runs in production, including RunCoordinator problems, MCP context failures, and agent orchestration issues.
---

# /debug-investigation - Investigation Run Debugger

**Command**: `/debug-investigation`
**Version**: 1.1.0
**Created**: 2025-11-29 (Evolved from Production Session)
**Updated**: 2025-11-29 (Added 4 new FunctionClauseError fixes from session)

## Purpose

Debug and fix issues with Epistemic Investigation runs in production, including RunCoordinator problems, MCP context failures, and agent orchestration issues.

## Syntax

```bash
/debug-investigation <run-id> [--app <fly-app>] [--fix] [--restart]
```

## Arguments

- `<run-id>` - Full or partial UUID of the investigation run
- `--app <fly-app>` - Target Fly.io app (default: prismatic-prod)
- `--fix` - Attempt automatic fixes for common issues
- `--restart` - Restart the run after fixing

## Debugging Workflow

### 1. Verify Machine Status
```bash
fly status --app prismatic-prod

# If stopped, start the machine
fly machine start <machine-id> --app prismatic-prod
```

### 2. Check Supervisor Health
```bash
fly ssh console --app prismatic-prod -C 'bin/prismatic rpc "
  IO.inspect(Process.whereis(Prismatic.Investigations.Supervisor), label: :supervisor)
  IO.inspect(Process.whereis(Prismatic.Investigations.RunCoordinator), label: :coordinator)
"'
```

### 3. Verify Run Exists
```bash
fly ssh console --app prismatic-prod -C 'bin/prismatic rpc "
  import Ecto.Query

  # Find runs matching partial ID
  runs = Prismatic.Repo.all(
    from r in Prismatic.Investigations.EpistemicRun,
      where: ilike(type(r.id, :string), ^\"<partial-id>%\"),
      limit: 5
  )

  for run <- runs do
    IO.puts(\"Run: \#{run.id} | Status: \#{run.status}\")
  end
"'
```

### 4. Start Run
```bash
fly ssh console --app prismatic-prod -C 'bin/prismatic rpc "
  result = Prismatic.Investigations.RunCoordinator.start_run(\"<full-run-id>\")
  IO.inspect(result)
"'
```

### 5. Monitor Progress
```bash
# Check database status
fly ssh console --app prismatic-prod -C 'bin/prismatic rpc "
  run = Prismatic.Repo.get(Prismatic.Investigations.EpistemicRun, \"<run-id>\")
  IO.puts(\"Status: \#{run.status}\")
  IO.puts(\"Progress: \#{inspect(run.progress)}\")
"'

# Check logs
fly logs --app prismatic-prod --no-tail | grep -i "<run-id>"
```

## Common Issues & Fixes

### Issue: FunctionClauseError in phase_to_status/1
**Error**: `no function clause matching in Prismatic.Investigations.EpistemicRun.phase_to_status/1`
**Cause**: RunCoordinator uses 8 phases but phase_to_status only has clauses for some
**Fix**: Add missing clauses for `:agent_selection`, `:completion`, `:cleanup` in `epistemic_run.ex`
**File**: `apps/prismatic/lib/prismatic/investigations/epistemic_run.ex`

### Issue: FunctionClauseError in mcp_topic_for_phase/1
**Error**: `no function clause matching in Prismatic.Investigations.MCPContextManager.mcp_topic_for_phase/1`
**Cause**: MCPContextManager missing clauses for phases used by RunCoordinator
**Fix**: Add missing clauses for `:agent_selection`, `:completion`, `:cleanup` in `mcp_context_manager.ex`
**File**: `apps/prismatic/lib/prismatic/investigations/mcp_context_manager.ex`

### Issue: Ecto.ChangeError for invalid status
**Error**: `value :running for status does not match type Ecto.Enum`
**Cause**: phase_to_status returns `:running` but valid statuses are: pending, initializing, collecting, analyzing, validating, synthesizing, completed, failed, cancelled
**Fix**: Map phases to valid status values (e.g., `:agent_selection` → `:initializing`)

### Issue: FunctionClauseError in update_run_progress/4
**Error**: `no function clause matching in Prismatic.Investigations.update_run_progress/4`
**Cause**: `Investigations.update_run_progress` expects `%EpistemicRun{}` struct, but code passes `run_id` string
**Fix**: Use `Storage.update_run_progress/4` which accepts `run_id` string
**File**: `apps/prismatic/lib/prismatic/investigations/run_coordinator.ex`

### Issue: CircuitBreaker Already Started
**Error**: `{:error, {:already_started, pid}}`
**Fix**: Use `Process.whereis` with full module name

### Issue: Association Not Loaded
**Error**: `#Ecto.Association.NotLoaded<association :case is not loaded>`
**Fix**: Add `preload: [:case]` to the query

### Issue: Unknown Registry
**Error**: `unknown registry: EpistemicRunRegistry`
**Fix**: Remove registry dependency or add to supervisor

### Issue: PubSub Not Available
**Error**: `unknown registry: PrismaticWeb.PubSub`
**Fix**: Wrap broadcasts in try/rescue

## Phase-Status Mapping Reference

RunCoordinator uses these **8 phases**:
1. `:init` → status `:initializing`
2. `:agent_selection` → status `:initializing`
3. `:osint_collection` → status `:collecting`
4. `:ir_analysis` → status `:analyzing`
5. `:quality_validation` → status `:validating`
6. `:report_synthesis` → status `:synthesizing`
7. `:completion` → status `:completed`
8. `:cleanup` → status `:completed`

Valid **Ecto.Enum status values**: `pending`, `initializing`, `collecting`, `analyzing`, `validating`, `synthesizing`, `completed`, `failed`, `cancelled`

## Example Session

```bash
# 1. Check status
fly status --app prismatic-prod

# 2. Start machine if needed
fly machine start 78470e9f297708 --app prismatic-prod

# 3. Wait for boot
sleep 20

# 4. Find and start run
fly ssh console --app prismatic-prod -C 'bin/prismatic rpc "
  run_id = \"5dab4847-25d5-4f3e-889f-8aa3c153476f\"
  result = Prismatic.Investigations.RunCoordinator.start_run(run_id)
  IO.inspect(result)
"'
```

## Success Criteria

- Machine is started and healthy
- Supervisor processes are running
- Run transitions to `:running` status
- No errors in logs

---

*Created from production debugging session 2025-11-29*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
