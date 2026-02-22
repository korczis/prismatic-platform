# OTP Debugging Patterns - Production Knowledge Base

**Version**: 1.0.0
**Created**: 2025-11-29
**Source**: Production Debugging Session - Investigation Run Orchestration
**Category**: Elixir/OTP | Production Operations | Debugging

## Overview

This document captures critical debugging patterns discovered during production investigation run orchestration. These patterns are essential for diagnosing and fixing OTP-related issues in production Elixir applications.

---

## Pattern 1: Process Registration Conflicts

### Symptom
```elixir
{:error, {:already_started, #PID<0.123.0>}}
```

### Root Cause
Attempting to start a named process that already exists in the BEAM registry.

### Diagnostic Steps
```elixir
# Check if process exists
Process.whereis(MyApp.MyServer)
# => #PID<0.123.0> or nil

# Full module name is the registered name
Process.whereis(MyApp.Domain.SubModule.Server)
```

### Fix Pattern
```elixir
# WRONG: Starting new process unconditionally
{:ok, pid} = MyServer.start_link([])

# CORRECT: Use existing process if available
server = Process.whereis(MyApp.MyServer) || MyServer
GenServer.call(server, :some_operation)

# CORRECT: For supervisor children, check before starting
case Process.whereis(MyApp.MyServer) do
  nil -> MyApp.MyServer.start_link([])
  pid -> {:ok, pid}
end
```

### Key Insight
Process names in Elixir are **full module atoms**, not short aliases. When using `Process.whereis/1`, always use the complete module path.

---

## Pattern 2: Ecto Association Not Loaded

### Symptom
```elixir
#Ecto.Association.NotLoaded<association :parent is not loaded>
KeyError: key :some_field not found in: #Ecto.Association.NotLoaded<...>
```

### Root Cause
Accessing an association field without preloading it in the query.

### Diagnostic Steps
```elixir
# Check if association is loaded
case run.case do
  %Ecto.Association.NotLoaded{} -> "NOT LOADED"
  %Case{} = case_record -> "Loaded: #{case_record.id}"
end
```

### Fix Pattern
```elixir
# WRONG: Simple get without preload
run = Repo.get(EpistemicRun, run_id)
run.case.identifier_type  # CRASH!

# CORRECT: Preload required associations
run = Repo.one(
  from r in EpistemicRun,
    where: r.id == ^run_id,
    preload: [:case]
)
run.case.identifier_type  # Works!

# CORRECT: Preload after fetching
run = Repo.get(EpistemicRun, run_id)
run = Repo.preload(run, [:case])
```

### Key Insight
Always plan your data access patterns and preload associations at query time, not at access time.

---

## Pattern 3: Unknown Registry Error

### Symptom
```elixir
** (ArgumentError) unknown registry: MyApp.SomeRegistry
```

### Root Cause
Registry referenced in code but not started in the supervision tree.

### Diagnostic Steps
```elixir
# Check if registry is running
Process.whereis(MyApp.SomeRegistry)

# List all named processes (for debugging)
Process.registered()
|> Enum.filter(&String.contains?(to_string(&1), "MyApp"))
```

### Fix Options

**Option A: Add registry to supervisor**
```elixir
children = [
  {Registry, keys: :unique, name: MyApp.SomeRegistry},
  # ... other children
]
```

**Option B: Remove registry dependency (simpler for MVP)**
```elixir
# Instead of dynamic table names per process
defp get_table_name(entity_id) do
  # WRONG: Creates unbounded atoms
  String.to_atom("table_#{entity_id}")
end

# Use single shared table with key namespacing
defp get_table_name(_entity_id) do
  :shared_entity_table  # Single atom, keys contain entity_id
end
```

### Key Insight
Registries must be explicitly started in the supervision tree. For MVP implementations, consider removing registry dependencies in favor of simpler patterns.

---

## Pattern 4: PubSub Not Available

### Symptom
```elixir
** (ArgumentError) unknown registry: MyAppWeb.PubSub
```

### Root Cause
PubSub from another umbrella app not started in current application context.

### Diagnostic Steps
```elixir
# Check which PubSub instances are available
Process.whereis(MyApp.PubSub)
Process.whereis(MyAppWeb.PubSub)

# List running applications
Application.started_applications()
|> Enum.map(fn {app, _, _} -> app end)
```

### Fix Pattern
```elixir
# WRONG: Assumes PubSub always available
Phoenix.PubSub.broadcast(MyAppWeb.PubSub, topic, payload)

# CORRECT: Fault-tolerant broadcasting
defp broadcast_safely(pubsub, topic, payload) do
  try do
    Phoenix.PubSub.broadcast(pubsub, topic, payload)
  rescue
    ArgumentError -> :ok  # PubSub not available, skip silently
  end
end

# Try multiple PubSub instances
defp broadcast_to_all(topic, payload) do
  broadcast_safely(MyApp.PubSub, topic, payload)
  broadcast_safely(MyAppWeb.PubSub, topic, payload)
end
```

### Key Insight
In umbrella apps, PubSub instances may not be available in all contexts. Use defensive broadcasting patterns.

---

## Pattern 5: Fly.io Machine State Issues

### Symptom
```elixir
# All process checks return nil
Process.whereis(MyApp.Supervisor)  # => nil
Process.whereis(MyApp.Worker)      # => nil
```

### Root Cause
Fly.io machine is stopped (auto-stop feature or explicit stop).

### Diagnostic Steps
```bash
# Check machine status
fly status --app my-app

# Check machine state
fly machine list --app my-app
```

### Fix Pattern
```bash
# Start the machine
fly machine start <machine-id> --app my-app

# Wait for boot (typically 15-30 seconds)
sleep 30

# Verify processes are running
fly ssh console --app my-app -C 'bin/my_app rpc "
  IO.inspect(Process.whereis(MyApp.Supervisor), label: :supervisor)
"'
```

### Key Insight
Before debugging OTP issues in production, always verify the Fly.io machine is actually running.

---

## Anti-Pattern Summary

| Anti-Pattern | Problem | Solution |
|--------------|---------|----------|
| Starting named process in `init/1` | Double-start if supervised | Use `Process.whereis/1` |
| Hardcoded module aliases | Wrong process name | Use full module path |
| Missing preloads | N+1 queries or crashes | Always preload needed associations |
| Assuming external processes | Runtime crashes | Defensive try/rescue |
| Creating atoms from user input | Atom table exhaustion | Use shared atoms/tables |
| Assuming PubSub available | Umbrella app crashes | Fault-tolerant broadcasting |
| Assuming machine is running | All processes nil | Check `fly status` first |

---

## Production Debugging Workflow

### Standard Sequence

1. **Verify Machine Status**
   ```bash
   fly status --app my-app
   fly machine start <id> --app my-app  # if stopped
   ```

2. **Check Supervisor Health**
   ```bash
   fly ssh console --app my-app -C 'bin/my_app rpc "
     IO.inspect(Process.whereis(MyApp.Supervisor), label: :supervisor)
   "'
   ```

3. **Verify Specific Processes**
   ```bash
   fly ssh console --app my-app -C 'bin/my_app rpc "
     Process.whereis(MyApp.SpecificWorker)
     |> IO.inspect(label: :worker)
   "'
   ```

4. **Check Logs for Errors**
   ```bash
   fly logs --app my-app --no-tail | grep -i "error\|crash\|exit"
   ```

5. **Execute Operations**
   ```bash
   fly ssh console --app my-app -C 'bin/my_app rpc "
     result = MyApp.SomeModule.some_function(args)
     IO.inspect(result)
   "'
   ```

---

## Related AIAD Agents

- `elixir-otp-debugger` - Specialized agent for OTP debugging patterns
- `production-deployment-specialist` - Agent for Fly.io deployment orchestration

## Related AIAD Commands

- `/debug-investigation` - Command for debugging investigation runs

---

*Knowledge captured from production debugging session 2025-11-29*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
