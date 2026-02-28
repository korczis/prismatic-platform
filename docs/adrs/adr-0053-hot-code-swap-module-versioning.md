# ADR-0053: Hot Code Swap and Module Versioning System

## Status

**ACCEPTED** - Implemented

**Date:** 2025-01-13

## Context

Modern distributed systems require zero-downtime updates and maintenance capabilities. The Sig platform, being a mission-critical OSINT and multi-agent coordination system, needs the ability to update core modules without service interruption. Traditional deployment strategies require full system restarts, causing service disruption and potential data loss in active investigations.

The need for hot code swapping becomes critical when:

1. **Security Patches**: Immediate deployment of security fixes without downtime
2. **Bug Fixes**: Rapid deployment of critical bug fixes during active operations
3. **Feature Updates**: Incremental feature rollouts without system interruption
4. **Performance Optimizations**: Real-time performance improvements
5. **Configuration Changes**: Dynamic system reconfiguration

The 80/20 rule applies here: 20% of modules provide 80% of system functionality, making targeted hot swapping highly effective.

## Decision

We implement a comprehensive hot code swap and module versioning system that focuses on critical system modules while maintaining safety and auditability.

### 1. Architecture Overview

#### **Core Components**

```elixir
# lib/blackboard.ex - Hot swap coordinator
defmodule Blackboard do
  @critical_modules [
    Blackboard,
    Sig.OSINT.ProviderRegistry,
    Sig.OSINT.Coordinator,
    SigWeb.Live.BlackboardLive,
    Phoenix.PubSub
  ]

  def hot_swap(modules, opts \\ [])
  def auto_hot_swap(opts \\ [])
  def get_module_versions()
  def get_hot_swap_history()
  def can_hot_swap?(module, opts \\ [])
end
```

#### **Safety Validation Pipeline**

```elixir
defp can_hot_swap?(module, opts) do
  checks = [
    check_module_exists(module),
    check_no_critical_processes(module),
    check_version_compatibility(module, opts[:target_version]),
    check_dependencies(module)
  ]

  case Enum.find(checks, fn {status, _} -> status == :error end) do
    nil -> {:ok, :safe_to_swap}
    {_, reason} -> {:error, reason}
  end
end
```

### 2. 80/20 Rule Implementation

#### **Critical Module Identification**

The system focuses on the 20% of modules that provide 80% of functionality:

| Module | Impact | Swap Priority |
|--------|---------|---------------|
| `Blackboard` | Core coordination | Critical |
| `Sig.OSINT.ProviderRegistry` | OSINT operations | Critical |
| `Sig.OSINT.Coordinator` | Search coordination | Critical |
| `SigWeb.Live.BlackboardLive` | User interface | High |
| `Phoenix.PubSub` | Communication backbone | Critical |

#### **Smart Detection Algorithm**

```elixir
defp get_critical_modules do
  # 80/20 rule: Focus on the 20% of modules that provide 80% of functionality
  [
    Blackboard,
    Sig.OSINT.ProviderRegistry,
    Sig.OSINT.Coordinator,
    SigWeb.Live.BlackboardLive,
    Phoenix.PubSub
  ]
end

defp module_needs_update?(module) do
  current_version = get_module_version(module)
  latest_version = detect_latest_version(module)

  case Version.compare(current_version || "0.0.0", latest_version || "0.0.0") do
    :lt -> true
    _ -> false
  end
rescue
  _ -> false
end
```

### 3. Version Management System

#### **Module Version Tracking**

```elixir
def get_module_versions do
  critical_modules = get_critical_modules()

  critical_modules
  |> Enum.map(fn module ->
    {module, %{
      version: get_module_version(module),
      loaded_at: get_module_load_time(module),
      beam_file: :code.which(module),
      md5: get_module_md5(module)
    }}
  end)
  |> Map.new()
end
```

#### **Version Compatibility Validation**

```elixir
defp check_version_compatibility(module, target_version) do
  current_version = get_module_version(module)

  case {current_version, target_version} do
    {nil, _} -> {:ok, :version_compatible}
    {_, nil} -> {:ok, :version_compatible}
    {current, target} ->
      case Version.parse(current) && Version.parse(target) do
        true -> validate_semantic_compatibility(current, target)
        false -> {:ok, :version_compatible} # Fallback for non-semver
      end
  end
end
```

### 4. Safety Mechanisms

#### **Pre-Swap Validation**

```elixir
defp perform_hot_swap(module, version, opts) do
  with {:ok, :safe_to_swap} <- can_hot_swap?(module, target_version: version),
       {:ok, beam_code} <- load_new_version(module, version, opts),
       {:ok, old_version} <- get_current_version(module),
       :ok <- :code.purge(module),
       {:module, ^module} <- :code.load_binary(module, to_charlist("#{module}.beam"), beam_code) do

    register_module_version(module, version, metadata: %{
      previous_version: old_version,
      swap_method: "hot_code_swap",
      safe_checks_passed: true
    })

    {:ok, %{
      module: module,
      old_version: old_version,
      new_version: version,
      status: :success
    }}
  end
end
```

#### **Critical Process Detection**

```elixir
defp check_no_critical_processes(module) do
  processes = Process.list()
  critical_processes = Enum.filter(processes, fn pid ->
    case Process.info(pid, :current_function) do
      {:current_function, {^module, _, _}} -> true
      _ -> false
    end
  end)

  case critical_processes do
    [] -> {:ok, :no_critical_processes}
    pids -> {:error, {:critical_processes_found, length(pids)}}
  end
end
```

### 5. Interactive Dashboard Integration

#### **Real-Time Module Monitoring**

The BlackboardLive dashboard provides comprehensive module management:

```elixir
# lib/sig_web/live/blackboard_live.ex
def handle_event("hot_swap_module", %{"module" => module_name}, socket) do
  try do
    module = String.to_existing_atom("Elixir.#{module_name}")
    case Blackboard.can_hot_swap?(module) do
      {:ok, :safe_to_swap} ->
        case Blackboard.auto_hot_swap() do
          {:ok, results} ->
            {:noreply,
             socket
             |> put_flash(:info, "Hot swap completed: #{inspect(results)}")
             |> load_module_data()}
        end
    end
  end
end
```

#### **Dashboard Features**

- **Module Overview Cards**: Critical module count, outdated modules, hot swap history
- **Interactive Controls**: One-click hot swap with safety confirmations
- **Real-Time Status**: Module health visualization (loaded, system, missing, error)
- **History Tracking**: Complete audit trail of hot swap operations
- **Safety Indicators**: Visual confirmation of swap readiness

### 6. Audit and Compliance

#### **Complete Audit Trail**

```elixir
def get_hot_swap_history do
  filters = [
    {:ns, "system"},
    {:kind, "system_event"},
    {:index, "event", "hot_code_swap"}
  ]

  case find_messages(filters, limit: 50, sort: [desc: :timestamp]) do
    {:ok, events} when is_list(events) ->
      Enum.map(events, fn event -> event.value end)
    results when is_list(results) ->
      Enum.map(results, fn event -> event.value end)
    _ -> []
  end
end
```

#### **Module Registration**

```elixir
def register_module_version(module, version, opts \\ []) do
  post_message("system", %{
    event: "module_loaded",
    module: module,
    version: version,
    load_time: DateTime.utc_now(),
    metadata: Keyword.get(opts, :metadata, %{})
  }, namespace: "modules", kind: "module_event")
end
```

### 7. Integration with Existing Systems

#### **Blackboard Integration**

Hot swap events are logged to the blackboard system for real-time monitoring and historical analysis.

#### **OSINT System Coordination**

Critical OSINT modules can be updated during active investigations without losing state or interrupting ongoing searches.

#### **Phoenix LiveView Updates**

Dashboard modules can be hot-swapped while maintaining WebSocket connections and user sessions.

## Implementation Details

### **File Structure**

```
lib/blackboard.ex                    # Core hot swap functionality
lib/sig_web/live/blackboard_live.ex  # Dashboard integration
priv/static/hot_swap/                # Hot swap assets and logs
docs/operations/hot_swap_procedures.md # Operational procedures
```

### **Configuration**

```elixir
# config/prod.exs
config :sig, :hot_swap,
  enabled: true,
  critical_modules_only: true,
  require_confirmation: true,
  audit_all_swaps: true,
  max_swap_history: 100

# config/dev.exs
config :sig, :hot_swap,
  enabled: true,
  critical_modules_only: false,
  require_confirmation: false,
  audit_all_swaps: true
```

## Consequences

### **Positive**

- ✅ **Zero-Downtime Updates**: Critical bug fixes and security patches without service interruption
- ✅ **Operational Flexibility**: Rapid response to system issues during investigations
- ✅ **Improved Reliability**: Focused updates on critical system components
- ✅ **Enhanced Monitoring**: Real-time visibility into module versions and health
- ✅ **Audit Compliance**: Complete trail of all system modifications

### **Negative**

- ⚠️ **Increased Complexity**: Additional code paths and error handling requirements
- ⚠️ **Testing Challenges**: Need for comprehensive hot swap testing scenarios
- ⚠️ **Memory Overhead**: Multiple module versions may temporarily coexist
- ⚠️ **Learning Curve**: Operations teams need training on hot swap procedures

### **Risk Assessment**

| Risk | Probability | Impact | Mitigation |
|------|-------------|---------|------------|
| Module incompatibility | Low | High | Comprehensive pre-swap validation |
| Process disruption | Medium | Medium | Critical process detection |
| Memory leaks | Low | Medium | Automatic cleanup and monitoring |
| Operator error | Medium | High | Interactive dashboard with confirmations |

## Operational Procedures

### **Emergency Hot Swap Protocol**

1. **Identify Critical Issue**: Determine if hot swap is appropriate
2. **Validate Safety**: Run `Blackboard.can_hot_swap?(module)`
3. **Execute Swap**: Use dashboard or `Blackboard.hot_swap/2`
4. **Monitor Results**: Check system health and logs
5. **Document Action**: Ensure audit trail completeness

### **Scheduled Maintenance**

1. **Plan Updates**: Identify modules needing updates
2. **Test in Staging**: Validate hot swap procedures
3. **Coordinate Team**: Notify operations team
4. **Execute Swaps**: Perform updates during low-activity periods
5. **Verify Success**: Confirm system functionality

## Monitoring and Alerting

### **Key Metrics**

- Module version drift detection
- Hot swap success/failure rates
- System performance during swaps
- Memory usage during transitions
- Critical process interruptions

### **Alerting Thresholds**

- Module more than 2 versions behind: Warning
- Hot swap failure: Critical
- Memory usage spike during swap: Warning
- Critical process disruption: Critical

## Testing Strategy

### **Unit Tests**

- Module version detection accuracy
- Safety validation logic
- Error handling scenarios
- Audit trail completeness

### **Integration Tests**

- End-to-end hot swap workflows
- Dashboard interaction flows
- Blackboard integration
- Multi-module swap coordination

### **Load Tests**

- Hot swap performance under load
- Memory usage during swaps
- System stability post-swap
- Concurrent swap handling

## Related ADRs

- **ADR-0001**: Core System Instructions - Aligns with system reliability requirements
- **ADR-0010**: Blackboard System Architecture - Integration point for hot swap events
- **ADR-0050**: Comprehensive OSINT System - Enables zero-downtime OSINT updates
- **ADR-0052**: Production Asset Retention Strategy - Documentation of hot swap procedures

## References

- [Erlang Code Replacement](https://www.erlang.org/doc/reference_manual/code_loading.html)
- [Elixir Hot Code Upgrades](https://hexdocs.pm/elixir/library-guidelines.html#avoid-compile-time-configuration)
- [OTP Release Handling](https://erlang.org/doc/design_principles/release_handling.html)
- [Phoenix Live Reloading](https://hexdocs.pm/phoenix_live_reload/Phoenix.LiveReloader.html)

---

**Keywords:** hot code swap, module versioning, zero-downtime, 80/20 rule, critical modules, safety validation, audit trail

**Impact:** High - Enables zero-downtime updates of critical system components

**Implementation Effort:** High - Complex safety validation and interactive dashboard integration

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
