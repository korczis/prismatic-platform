# /debug-investigation - Investigation Run Debugger

**Command**: `/debug-investigation`
**Version**: 1.0.0
**Created**: 2025-11-29 (Evolved from Production Session)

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
