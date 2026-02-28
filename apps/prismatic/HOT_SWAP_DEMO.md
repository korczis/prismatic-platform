# Hot-Swap Demo Guide

This guide demonstrates hot code swapping in Elixir using the `Prismatic.Upgrades.TestModule`.

## Setup

1. Start IEx with the application:

```bash
iex -S mix
```

2. Start the test module:

```elixir
{:ok, _pid} = Prismatic.Upgrades.TestModule.start_link([])
```

3. Verify it's running:

```elixir
Prismatic.Upgrades.TestModule.get_version()
# => "1.0.0"

Prismatic.Upgrades.TestModule.get_state()
# => %{count: 0}
```

## Demo Workflow

### Part 1: Basic Operations (v1.0.0)

```elixir
# Increment counter
Prismatic.Upgrades.TestModule.increment()
# => 1

Prismatic.Upgrades.TestModule.increment()
# => 2

Prismatic.Upgrades.TestModule.increment()
# => 3

# Check state
Prismatic.Upgrades.TestModule.get_state()
# => %{count: 3}
```

### Part 2: Hot-Swap to v1.1.0 (Add History Tracking)

The `code_change/3` callback will add a `history` field to track all values.

```elixir
# Suspend the GenServer process
:sys.suspend(Prismatic.Upgrades.TestModule)

# Trigger code change (simulating hot-swap upgrade)
:sys.change_code(
  Prismatic.Upgrades.TestModule,  # Process name
  Prismatic.Upgrades.TestModule,  # Module
  "1.1.0",                         # Old version (will call code_change("1.1.0", state, []))
  []                               # Extra args
)

# Resume the GenServer
:sys.resume(Prismatic.Upgrades.TestModule)

# Verify state migrated
Prismatic.Upgrades.TestModule.get_state()
# => %{count: 3, history: [3]}
```

**What happened?**
- The `code_change("1.1.0", old_state, _extra)` callback was invoked
- It added `history: [old_state.count]` to the state
- The process continued running without restart
- Counter value (3) was preserved

### Part 3: Continue Operations with New State

```elixir
# Continue incrementing
Prismatic.Upgrades.TestModule.increment()
# => 4

# Note: History field exists but won't be updated unless we modify handle_call
# This demonstrates that code_change migrates STATE but application logic
# needs to be updated in the new module version to use new fields

Prismatic.Upgrades.TestModule.get_state()
# => %{count: 4, history: [3]}  # History still has original value
```

### Part 4: Hot-Swap to v1.2.0 (Restructure State)

The `code_change("1.2.0", state, [])` callback will completely restructure the state.

```elixir
# Suspend
:sys.suspend(Prismatic.Upgrades.TestModule)

# Upgrade to v1.2.0
:sys.change_code(
  Prismatic.Upgrades.TestModule,
  Prismatic.Upgrades.TestModule,
  "1.2.0",
  []
)

# Resume
:sys.resume(Prismatic.Upgrades.TestModule)

# Verify restructured state
Prismatic.Upgrades.TestModule.get_state()
# => %{
#   counter: %{current: 4, history: [3]},
#   metadata: %{
#     created_at: ~U[2025-10-04 15:30:00.000000Z],
#     version: "1.2.0",
#     migrated_from: "1.1.0"
#   }
# }
```

**What happened?**
- State completely restructured from flat map to nested structure
- Counter value preserved in new location (`counter.current`)
- Metadata added with migration timestamp
- Process still running, no restart

## Testing Rollback

Rollback simulates going back to a previous version:

```elixir
# Suspend
:sys.suspend(Prismatic.Upgrades.TestModule)

# "Rollback" to simpler structure (this would be a downgrade in practice)
# Note: Downgrade logic would need to be implemented in code_change
# For demo, we can just reset the module
:sys.resume(Prismatic.Upgrades.TestModule)

# Restart to "rollback" (in production would use proper downgrade logic)
GenServer.stop(Prismatic.Upgrades.TestModule)
{:ok, _} = Prismatic.Upgrades.TestModule.start_link([])

# State back to v1.0.0 structure
Prismatic.Upgrades.TestModule.get_state()
# => %{count: 0}
```

## Using Mix Tasks

### 1. Plan Upgrade

```bash
# Plan upgrade from v1.0.0 to v1.1.0
mix upgrade.plan Prismatic.Upgrades.TestModule --from 1.0.0 --to 1.1.0

# Output:
# ============================================================
# UPGRADE PLAN
# ============================================================
#
# 📊 Summary:
#   Modules: 1
#   Risk Level: 🟢 LOW
#   Estimated Downtime: 100ms
#
# 📋 Upgrade Order:
#   1. Prismatic.Upgrades.TestModule (1.0.0 → 1.1.0)
#
# 🔒 Pre-flight Checks:
#   Pre-checks: 2 configured
#   Post-checks: 2 configured
#
# 🔄 Rollback Strategy:
#   Rollback steps: 1
#   Emergency stop: disabled
```

### 2. Save Plan

```bash
mix upgrade.plan Prismatic.Upgrades.TestModule --from 1.0.0 --to 1.1.0 --output plan.json
```

### 3. Execute Upgrade (Manual Demo)

Since the Executor needs actual .beam file loading (which is beyond this demo),
we simulate execution using :sys.change_code as shown above.

### 4. Check Status

```bash
mix upgrade.status --verbose

# Output:
# ============================================================
# SYSTEM UPGRADE STATUS
# ============================================================
# Timestamp: 2025-10-04 15:30:00.000000Z
#
# 📊 Upgrade Status:
#   Active upgrades: 0
#   Pending rollbacks: 0
#   System health: 🟢 HEALTHY
#
# 📦 Module Versions:
#   Prismatic.MCP.Exec.Server: v1.0.0
#   Prismatic.Agents.Memory: v1.0.0
#   PrismaticWeb.LLM.ChatSession: v1.0.0
#   PrismaticWeb.LLM.Orchestrator: v1.0.0
#   PrismaticWeb.LLM.MemoryManager: v1.0.0
```

## Key Learnings

### 1. code_change/3 Signature

```elixir
@impl GenServer
def code_change(old_vsn, state, extra) do
  # old_vsn: The version being upgraded FROM
  # state: Current GenServer state
  # extra: Additional data (rarely used)

  # Return: {:ok, new_state} or {:error, reason}
end
```

### 2. When is code_change/3 Called?

- During hot code upgrade via `:sys.change_code/4`
- When new module version is loaded and process is upgraded
- NOT called automatically - must be triggered explicitly

### 3. State Migration Patterns

**Pattern 1: Add Fields (Backward Compatible)**
```elixir
def code_change("1.1.0", old_state, _extra) do
  new_state = Map.put_new(old_state, :new_field, default_value)
  {:ok, new_state}
end
```

**Pattern 2: Restructure (Breaking Change)**
```elixir
def code_change("1.2.0", old_state, _extra) do
  new_state = %{
    nested: %{
      old_field: old_state.old_field
    },
    metadata: %{version: "1.2.0"}
  }
  {:ok, new_state}
end
```

**Pattern 3: Data Transformation**
```elixir
def code_change("1.3.0", old_state, _extra) do
  # Transform list to map
  new_state = %{
    items: Enum.into(old_state.items_list, %{}, fn item -> {item.id, item} end)
  }
  {:ok, new_state}
end
```

### 4. Production Hot-Swap Workflow

```
1. Deploy new .beam files to production servers
2. Use :release_handler for rolling upgrade
3. OTP automatically calls code_change/3 for each process
4. Supervisor tree handles process upgrades
5. Monitor health and rollback if needed
```

### 5. Limitations

- **PIDs don't survive**: Must re-lookup processes
- **ETS tables**: New table IDs, must copy data
- **Open files**: Must reopen file handles
- **Network connections**: Must reconnect
- **Timers**: May need to reset

### 6. Best Practices

✅ **Always test migrations in development first**
✅ **Keep migrations simple and single-purpose**
✅ **Log migration details for debugging**
✅ **Provide rollback path for every migration**
✅ **Version all state schemas explicitly**
✅ **Test with property-based tests for edge cases**

❌ **Don't perform complex business logic in code_change/3**
❌ **Don't rely on external services during migration**
❌ **Don't change @vsn without implementing code_change/3**
❌ **Don't assume PIDs or ETS references are valid**

## Troubleshooting

### Problem: code_change/3 not called

**Solution**: Ensure you're calling `:sys.change_code/4` correctly:

```elixir
:sys.change_code(
  process_name,   # Registered name or PID
  module_name,    # Module atom
  old_version,    # String version being upgraded FROM
  extra_args      # Usually []
)
```

### Problem: State lost after upgrade

**Solution**: Check that `code_change/3` returns `{:ok, new_state}` not just `:ok`.

### Problem: Process crashes during migration

**Solution**: Add error handling in `code_change/3`:

```elixir
def code_change(old_vsn, state, _extra) do
  try do
    # Migration logic
    {:ok, new_state}
  rescue
    error ->
      Logger.error("Migration failed: #{inspect(error)}")
      {:ok, state}  # Keep old state on error
  end
end
```

## Further Reading

- [Elixir Releases](https://hexdocs.pm/mix/Mix.Tasks.Release.html)
- [OTP Release Upgrades](https://erlang.org/doc/design_principles/release_handling.html)
- [GenServer code_change/3](https://hexdocs.pm/elixir/GenServer.html#c:code_change/3)
- [Hot Code Swapping in Production](https://learnyousomeerlang.com/relups)

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
