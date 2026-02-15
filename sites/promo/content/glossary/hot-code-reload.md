+++
title = "Hot Code Reload"
weight = 43
[extra]
category = "otp"
description = "BEAM capability to replace running module code at runtime without stopping the system, enabling zero-downtime deployments and live debugging in production."
related_terms = ["beam", "release", "fly-io", "supervisor", "hot-code-reload"]
+++

## Definition

Hot code reload is a [BEAM](@/glossary/beam.md) virtual machine capability that allows replacing a module's compiled code at runtime while the system continues operating without interruption. The BEAM maintains up to two versions of each module simultaneously -- the "current" version and the "old" version -- ensuring that processes executing the old code can finish their current function call before transitioning to the new version. Any new function call from a process (specifically, a fully-qualified external call) will execute the updated code immediately.

This capability was originally designed for Ericsson's telecommunications switches in the late 1980s, where systems handling tens of thousands of concurrent phone calls could not be taken offline for software updates. The ability to upgrade code without dropping connections or losing state was a hard requirement that shaped the entire BEAM architecture. Hot code reload is not a bolt-on feature; it is a fundamental property of how the BEAM loads and executes code, deeply integrated with the module system, process model, and OTP release handling infrastructure.

The mechanism works because BEAM processes execute code through external (fully-qualified) function calls that resolve modules at call time rather than at compile time. When a module is reloaded, the BEAM redirects all future external calls to the new version while allowing in-progress executions of the old version to complete naturally. This design means that hot code reload is safe by default -- processes do not see inconsistent code states, and the transition between versions is atomic at the function-call boundary.

## How Hot Code Reload Works

The BEAM code loading system operates through a code server process that manages module versions:

```
Module Load Sequence:
1. New beam file compiled or received
2. Code server loads new version as "current"
3. Previous "current" becomes "old"
4. Previous "old" is purged (processes still running it are killed)
5. Processes making external calls now execute "current" version

Process Code Transition:
+-----------+     external call     +-----------+
| Process P |  ------------------>  | Module M  |
| (running  |     resolve at       | (current) |
|  old code)|     call time        +-----------+
+-----------+                      +-----------+
                                   | Module M  |
                                   | (old)     |
                                   +-----------+
```

### Internal vs. External Calls

The distinction between internal and external (fully-qualified) function calls is critical for understanding code version transitions:

```elixir
defmodule Counter do
  # External call (fully qualified) -- resolves to current module version
  def loop(count) do
    receive do
      :increment ->
        Counter.loop(count + 1)  # External call: will use new code after reload
    end
  end

  # Internal call -- stays on the same code version
  def loop_internal(count) do
    receive do
      :increment ->
        loop_internal(count + 1)  # Internal call: stays on old code version
    end
  end
end
```

| Call Type | Syntax | Code Version | Transition Behavior |
|-----------|--------|-------------|-------------------|
| **External (qualified)** | `Module.function(args)` | Always resolves to "current" | Transitions to new code at next call |
| **Internal (local)** | `function(args)` | Stays on loaded version | Never transitions unless externally called |
| **Anonymous function** | `fun.(args)` | Captures version at creation | Stays on version captured in closure |

## The code_change/3 Callback

For stateful processes (GenServers), upgrading code often requires transforming the process state to match the new code's expectations. OTP provides the `code_change/3` callback for this purpose:

```elixir
defmodule AgentProcess do
  use GenServer

  # Called during hot code upgrade when state format changes
  @impl GenServer
  def code_change(old_version, old_state, _extra) do
    new_state = migrate_state(old_version, old_state)
    {:ok, new_state}
  end

  defp migrate_state("1.0.0", %{name: name, status: status}) do
    # v1 -> v2: add 'created_at' field
    %{name: name, status: status, created_at: DateTime.utc_now()}
  end

  defp migrate_state("2.0.0", state) do
    # v2 -> v3: rename 'status' to 'lifecycle_state'
    state
    |> Map.put(:lifecycle_state, Map.get(state, :status))
    |> Map.delete(:status)
  end
end
```

## OTP Release Upgrades

For production deployments, OTP provides a structured release upgrade mechanism that coordinates hot code reload across multiple modules:

| Component | Role | Description |
|-----------|------|-------------|
| **Appup** | Upgrade instructions | Per-app list of module load/unload/restart operations |
| **Relup** | Release instructions | Coordinated upgrade plan across all applications |
| **Release handler** | Execution engine | Applies relup instructions in correct order |
| **sys module** | Process control | Suspends/resumes processes during upgrade |
| **code_change/3** | State migration | Transforms process state for new code version |

```erlang
%% Example appup file for prismatic_agents 2.0.0 -> 2.1.0
{"2.1.0",
 [{"2.0.0",
   [{load_module, agent_worker},
    {update, agent_supervisor, supervisor},
    {load_module, agent_registry}]}],
 [{"2.0.0",
   [{load_module, agent_registry},
    {update, agent_supervisor, supervisor},
    {load_module, agent_worker}]}]}.
```

## Implementation in Prismatic Platform

The Prismatic Platform leverages hot code reload at both development and production stages:

- **Development Workflow**: Phoenix's code reloader watches source files and automatically recompiles and reloads modified modules when a request arrives. This provides sub-second feedback during development -- save a file, refresh the browser, see the change. All 89 umbrella apps participate in the reload cycle.
- **[LiveView](@/glossary/liveview.md) Development**: LiveView pages update in real-time during development without losing client state, enabling rapid UI iteration.
- **Production Deployments on [Fly.io](@/glossary/fly-io.md)**: The platform uses OTP [releases](@/glossary/release.md) for production deployment. While the current deployment strategy uses rolling restarts (new instances start, old instances drain), the underlying BEAM infrastructure supports in-place upgrades for future zero-downtime deployment scenarios.
- **Agent Behavior Updates**: Agent decision logic can be updated through hot code reload without restarting agent processes, preserving accumulated agent state and in-flight operations.
- **Quality Rule Adjustments**: Quality gate rules and [QDP](@/glossary/qdp.md) scoring criteria can be adjusted in production without service interruption.
- **Live Debugging**: The BEAM's `:observer` and `:recon` tools can be loaded into a running production system for debugging without restarting the application.

## Development vs. Production Hot Reload

| Aspect | Development (Phoenix Reloader) | Production (OTP Releases) |
|--------|-------------------------------|--------------------------|
| **Trigger** | File save detected by watcher | Release upgrade command |
| **Scope** | Changed modules only | All modules in release diff |
| **State Migration** | Not needed (state lost on reload) | `code_change/3` callbacks required |
| **Coordination** | None (single node) | Release handler orchestrates |
| **Safety** | Best-effort (dev only) | Fully coordinated with rollback |
| **Speed** | Sub-second | Seconds to minutes |
| **Risk** | Low (development) | Requires careful appup planning |

## Limitations and Considerations

| Consideration | Description | Mitigation |
|--------------|-------------|-----------|
| **Two-version limit** | Only current and old versions maintained | Plan upgrades to avoid three-version scenarios |
| **Process purge** | Processes running purged (old-old) code are killed | Ensure processes transition within one upgrade cycle |
| **State compatibility** | New code must handle old state format | Implement `code_change/3` with version-aware migration |
| **Supervision changes** | Changing supervision tree structure requires restart | Use DynamicSupervisors for flexible child management |
| **NIF modules** | Native code (NIFs) cannot be hot-reloaded | Isolate NIFs in dedicated modules, restart if needed |
| **Macro changes** | Macros expand at compile time, not reload time | Recompile all modules using changed macros |

## Related Terms

- [BEAM](@/glossary/beam.md) - Virtual machine providing the hot code reload infrastructure
- [Release](@/glossary/release.md) - OTP release packaging with upgrade/downgrade support
- [Fly.io](@/glossary/fly-io.md) - Deployment platform for production BEAM releases
- [Supervisor](@/glossary/supervisor.md) - Process supervision during code upgrades
- [Fault Tolerance](@/glossary/fault-tolerance.md) - Zero-downtime upgrades as a fault tolerance mechanism
- [Process Isolation](@/glossary/process-isolation.md) - Per-process code version tracking
- [LiveView](@/glossary/liveview.md) - Real-time UI updates leveraging development hot reload
- [Observer](@/glossary/observer.md) - Debugging tool loadable at runtime through hot code loading
- [Dynamic Supervisor](@/glossary/dynamic-supervisor.md) - Flexible supervision during code upgrades
- [Phoenix](@/glossary/phoenix.md) - Web framework with development-time code reloading

## See Also

- [Architecture](@/architecture/_index.md) - Deployment and upgrade architecture
- [Technologies](@/technologies/_index.md) - BEAM runtime and OTP release handling
- [Capabilities](@/capabilities/_index.md) - Zero-downtime deployment capabilities
