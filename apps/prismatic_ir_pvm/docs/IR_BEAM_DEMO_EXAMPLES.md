# IR BEAM System Demo Examples

**Version**: 1.0.0
**Date**: 2025-12-10
**Mission**: ARCHER SUPREME Demo MVP Implementation
**Classification**: PRODUCTION-READY EXAMPLES

## 🎯 Demo Overview

This document provides comprehensive examples of the IR BEAM Introspection System in action, demonstrating real-world usage patterns and integration scenarios.

## 📋 Demo Scenarios

### Demo 1: Basic Capability Discovery

```elixir
# Start an IEx session and run:

# 1. Compile and start the IR BEAM system
Code.compile_file("apps/prismatic_ir_pvm/lib/beam/capability.ex")
Code.compile_file("apps/prismatic_ir_pvm/lib/beam/profiles.ex")
Code.compile_file("apps/prismatic_ir_pvm/lib/beam/scanner.ex")
Code.compile_file("apps/prismatic_ir_pvm/lib/beam/registry.ex")

# 2. Start the capability registry
{:ok, registry_pid} = Prismatic.IR.BEAM.Registry.start_link()

# 3. Scan a sample module (using Enum as an example)
{:ok, capabilities} = Prismatic.IR.BEAM.Scanner.scan_modules([Enum], [
  include_private: false,
  telemetry: true
])

# 4. Register the discovered capabilities
:ok = Prismatic.IR.BEAM.Registry.register_batch(capabilities)

# 5. Query capabilities
IO.puts("🔍 Discovered #{length(capabilities)} capabilities in Enum module")

# Query by category
lookup_caps = Prismatic.IR.BEAM.Registry.by_category(:lookup)
IO.puts("📊 Found #{length(lookup_caps)} lookup operations")

# Query specific function
case Prismatic.IR.BEAM.Registry.lookup(Enum, :map, 2) do
  {:ok, capability} ->
    IO.puts("✅ Enum.map/2 capability found:")
    IO.puts("   Category: #{capability.category}")
    IO.puts("   Performance: #{capability.performance_class}")
    IO.puts("   Documentation: #{String.slice(capability.documentation || "None", 0, 100)}...")

  {:error, :not_found} ->
    IO.puts("❌ Enum.map/2 not found in registry")
end

# 6. Get registry statistics
stats = Prismatic.IR.BEAM.Registry.stats()
IO.inspect(stats, label: "📈 Registry Statistics")
```

### Demo 2: Capability-Driven Performance Analysis

```elixir
# Demo: Analyze performance characteristics of different operations

defmodule IRBeamDemo.PerformanceAnalysis do
  alias Prismatic.IR.BEAM.{Scanner, Registry, Capability}

  def run_performance_demo() do
    IO.puts("🚀 IR BEAM Performance Analysis Demo")

    # Start registry
    {:ok, _pid} = Registry.start_link()

    # Scan multiple modules with different characteristics
    modules_to_scan = [
      {Enum, "Core enumeration functions"},
      {GenServer, "Process management"},
      {File, "I/O operations"},
      {String, "String processing"},
      {:ets, "In-memory storage"}
    ]

    Enum.each(modules_to_scan, fn {module, description} ->
      IO.puts("\n📊 Analyzing #{module} (#{description})")

      case Scanner.scan_modules([module], []) do
        {:ok, capabilities} ->
          Registry.register_batch(capabilities)

          # Group by performance class
          by_performance =
            capabilities
            |> Enum.group_by(& &1.performance_class)
            |> Enum.map(fn {class, caps} ->
              {class, length(caps)}
            end)
            |> Enum.sort()

          IO.puts("   Performance distribution:")
          Enum.each(by_performance, fn {class, count} ->
            IO.puts("   - #{class}: #{count} functions")
          end)

          # Show categorization
          by_category =
            capabilities
            |> Enum.group_by(& &1.category)
            |> Enum.map(fn {cat, caps} -> {cat, length(caps)} end)
            |> Enum.sort()

          IO.puts("   Category distribution:")
          Enum.each(by_category, fn {category, count} ->
            IO.puts("   - #{category}: #{count} functions")
          end)

        {:error, reason} ->
          IO.puts("❌ Failed to scan #{module}: #{inspect(reason)}")
      end
    end)

    # Summary analysis
    all_capabilities = Registry.all()
    IO.puts("\n📈 Overall Platform Analysis:")
    IO.puts("Total capabilities discovered: #{length(all_capabilities)}")

    # Performance class distribution
    performance_stats =
      all_capabilities
      |> Enum.group_by(& &1.performance_class)
      |> Enum.map(fn {class, caps} ->
        percentage = (length(caps) / length(all_capabilities) * 100) |> Float.round(1)
        {class, length(caps), percentage}
      end)
      |> Enum.sort()

    IO.puts("\n⚡ Performance Class Distribution:")
    Enum.each(performance_stats, fn {class, count, percentage} ->
      IO.puts("#{class}: #{count} functions (#{percentage}%)")
    end)

    # Identify potential optimization targets
    slow_capabilities = Registry.by_performance_class(:slow)
    if length(slow_capabilities) > 0 do
      IO.puts("\n🐌 Optimization Candidates (slow operations):")
      Enum.take(slow_capabilities, 5)
      |> Enum.each(fn cap ->
        IO.puts("- #{cap.module}.#{cap.function}/#{cap.arity}")
      end)
    end

    :ok
  end
end

# Run the demo
IRBeamDemo.PerformanceAnalysis.run_performance_demo()
```

### Demo 3: Real-Time Telemetry Integration

```elixir
# Demo: Show telemetry adapter in action

defmodule IRBeamDemo.TelemetryIntegration do
  alias Prismatic.IR.BEAM.{Registry, TelemetryAdapter, Capability}

  def run_telemetry_demo() do
    IO.puts("📡 IR BEAM Telemetry Integration Demo")

    # Start components
    {:ok, registry_pid} = Registry.start_link()
    {:ok, adapter_pid} = TelemetryAdapter.start_link([
      registry_pid: registry_pid,
      telemetry: true
    ])

    # Create sample capabilities with cost profiles
    sample_capabilities = [
      create_sample_capability(:storage_operation, :io_bound, :medium),
      create_sample_capability(:computation, :cpu_bound, :fast),
      create_sample_capability(:network_call, :external_api, :slow)
    ]

    Registry.register_batch(sample_capabilities)

    IO.puts("✅ Registered #{length(sample_capabilities)} sample capabilities")

    # Simulate telemetry events
    IO.puts("\n📊 Simulating telemetry events...")

    # Simulate PVM pipeline completion
    :telemetry.execute(
      [:prismatic, :pvm, :telemetry, :pipeline_complete],
      %{duration_ms: 150, memory_mb: 45},
      %{module: TestModule, function: :storage_operation, arity: 2}
    )

    # Simulate runtime performance event
    :telemetry.execute(
      [:prismatic, :runtime, :performance],
      %{execution_time_ms: 50, memory_usage_mb: 12},
      %{module: TestModule, function: :computation, arity: 1}
    )

    # Simulate storage operation
    :telemetry.execute(
      [:prismatic_storage, :operation, :stop],
      %{duration_ms: 200, memory_usage: 25_000},
      %{operation: :put, adapter: :ets}
    )

    Process.sleep(100) # Allow telemetry processing

    # Check updated capabilities
    IO.puts("\n📈 Updated capability cost profiles:")

    Enum.each(sample_capabilities, fn cap ->
      case Registry.lookup(cap.module, cap.function, cap.arity) do
        {:ok, updated_cap} ->
          IO.puts("\n#{cap.module}.#{cap.function}/#{cap.arity}:")

          if updated_cap.cost_profile do
            IO.puts("  Avg execution time: #{updated_cap.cost_profile.avg_execution_time_ms}ms")
            IO.puts("  Memory usage: #{updated_cap.cost_profile.memory_usage_mb}MB")
            IO.puts("  CPU intensity: #{updated_cap.cost_profile.cpu_intensity}")
            IO.puts("  Updates: #{map_size(updated_cap.cost_profile.historical_performance)}")
          else
            IO.puts("  No cost profile yet")
          end

        {:error, :not_found} ->
          IO.puts("❌ Capability not found: #{cap.module}.#{cap.function}/#{cap.arity}")
      end
    end)

    :ok
  end

  defp create_sample_capability(function_name, category, performance_class) do
    Capability.new(TestModule, function_name, 2,
      category: category,
      domain: :test,
      performance_class: performance_class,
      cost_profile: %Prismatic.IR.BEAM.CostProfile{
        avg_execution_time_ms: 0.0,
        p95_execution_time_ms: 0.0,
        memory_usage_mb: 0.0,
        cpu_intensity: :low,
        io_intensity: :low,
        network_intensity: :low,
        scaling_characteristics: :linear,
        historical_performance: %{}
      }
    )
  end
end

# Run the telemetry demo
IRBeamDemo.TelemetryIntegration.run_telemetry_demo()
```

### Demo 4: Mix Task Command-Line Interface

```bash
#!/bin/bash
# Demo: Mix task usage examples

echo "🔨 IR BEAM Mix Task Demo"
echo "========================"

# Demo 1: Basic capability harvesting
echo "\n📊 Demo 1: Basic Capability Harvesting"
echo "Command: mix ir.harvest --modules \"Enum,String\" --export json"
echo "Expected: JSON output with capabilities from Enum and String modules"
echo ""

# Note: This would be run in actual mix environment
# mix ir.harvest --modules "Enum,String" --export json

cat << 'EOF'
Expected output:
{
  "capabilities": [
    {
      "module": "Elixir.Enum",
      "function": "map",
      "arity": 2,
      "category": "transformation",
      "domain": "unknown",
      "performance_class": "fast",
      "documentation": "Returns a list where each element is the result of invoking...",
      "extracted_at": "2025-12-10T21:30:00Z"
    },
    {
      "module": "Elixir.String",
      "function": "split",
      "arity": 2,
      "category": "transformation",
      "domain": "unknown",
      "performance_class": "fast",
      "documentation": "Splits a string into a list of strings...",
      "extracted_at": "2025-12-10T21:30:00Z"
    }
  ]
}
EOF

echo "\n📊 Demo 2: Filtered Capability Analysis"
echo "Command: mix ir.harvest --domain storage --category io_bound --export csv"
echo "Expected: CSV with storage-related I/O operations only"
echo ""

cat << 'EOF'
Expected output:
module,function,arity,domain,category,performance_class,documentation
PrismaticStorage.ETS,put,2,storage,io_bound,fast,"Stores a key-value pair in ETS table"
PrismaticStorage.Ecto,get,2,storage,io_bound,medium,"Retrieves record from database"
EOF

echo "\n📊 Demo 3: Registry Integration"
echo "Command: mix ir.harvest --registry --telemetry"
echo "Expected: Capabilities stored in ETS registry with telemetry events"
echo ""

echo "This command would:"
echo "1. Scan all Prismatic modules"
echo "2. Store capabilities in ETS registry"
echo "3. Emit telemetry events during scanning"
echo "4. Enable real-time capability updates"

echo "\n📊 Demo 4: Performance Analysis"
echo "Command: mix ir.harvest --performance-class slow --export json --output slow_operations.json"
echo "Expected: JSON file with only slow operations for optimization review"
echo ""

cat << 'EOF'
This would identify operations like:
- Database migrations
- File I/O operations
- Complex calculations
- External API calls
- Heavy data processing functions
EOF

echo "\n📊 Demo 5: CI/CD Integration"
echo "Commands for CI pipeline:"
echo ""

cat << 'EOF'
# Generate capability report
mix ir.harvest --all --export json --output capabilities.json

# Check for new slow operations
mix ir.harvest --performance-class slow | grep "new_module" || echo "No new slow operations"

# Validate capability coverage
mix ir.harvest --domain storage --quiet
if [ $? -eq 0 ]; then
  echo "✅ Storage capabilities validated"
else
  echo "❌ Storage capability issues detected"
fi

# Export for documentation
mix ir.harvest --export csv --output docs/capabilities.csv
EOF

echo "\n🎯 Demo Complete!"
echo "The IR BEAM system provides comprehensive capability introspection"
echo "for development-time analysis, runtime optimization, and CI/CD integration."
```

### Demo 5: Property-Based Testing Integration

```elixir
# Demo: Property-based testing using capability metadata

defmodule IRBeamDemo.PropertyTesting do
  use ExUnit.Case, async: true
  use ExUnitProperties

  alias Prismatic.IR.BEAM.{Capability, Scanner, Registry}

  describe "capability property tests" do

    property "capability serialization is reversible" do
      check all capability <- capability_generator() do
        # Serialize to map
        capability_map = Capability.to_map(capability)

        # Deserialize back
        reconstructed = Capability.from_map(capability_map)

        # Should be identical
        assert capability == reconstructed
      end
    end

    property "scanner always produces valid capabilities" do
      # Test with sample modules
      test_modules = [Enum, String, GenServer, Process]

      check all module <- member_of(test_modules) do
        case Scanner.scan_modules([module], []) do
          {:ok, capabilities} ->
            # All capabilities should be valid
            Enum.each(capabilities, fn cap ->
              assert is_atom(cap.module)
              assert is_atom(cap.function)
              assert is_integer(cap.arity) and cap.arity >= 0
              assert cap.category in Capability.valid_categories()
              assert cap.domain in Capability.valid_domains()
              assert cap.performance_class in Capability.valid_performance_classes()
            end)

          {:error, _reason} ->
            # Scanning errors are acceptable for some modules
            :ok
        end
      end
    end

    property "registry operations maintain consistency" do
      check all capabilities <- list_of(capability_generator(), min_length: 1, max_length: 10) do
        # Start fresh registry
        {:ok, _pid} = Registry.start_link(name: :"test_registry_#{:rand.uniform(10000)}")

        # Register capabilities
        :ok = Registry.register_batch(capabilities)

        # Each capability should be retrievable
        Enum.each(capabilities, fn cap ->
          assert {:ok, retrieved} = Registry.lookup(cap.module, cap.function, cap.arity)
          assert retrieved.module == cap.module
          assert retrieved.function == cap.function
          assert retrieved.arity == cap.arity
        end)

        # Registry count should match
        assert Registry.count() == length(capabilities)
      end
    end
  end

  # Generator for test capabilities
  defp capability_generator() do
    gen all module <- atom(:alphanumeric),
            function <- atom(:alphanumeric),
            arity <- integer(0..5),
            category <- member_of(Capability.valid_categories()),
            domain <- member_of(Capability.valid_domains()),
            performance_class <- member_of(Capability.valid_performance_classes()) do

      Capability.new(module, function, arity,
        category: category,
        domain: domain,
        performance_class: performance_class,
        documentation: "Test capability documentation"
      )
    end
  end
end

# Run property tests
# ExUnit.run()
```

## 🚀 Real-World Integration Examples

### Integration 1: PVM Node Selection

```elixir
defmodule PVMDemo.CapabilityAwareScheduling do
  alias Prismatic.IR.BEAM.Registry

  def select_optimal_node(module, function, arity, requirements \\ %{}) do
    case Registry.lookup(module, function, arity) do
      {:ok, capability} ->
        # Use capability metadata for intelligent scheduling
        cond do
          capability.performance_class == :slow ->
            {:schedule_async, "Heavy computation - use background worker"}

          capability.category == :external_api ->
            {:schedule_with_timeout, "External dependency - add timeout"}

          capability.constraints.requires_network? ->
            {:schedule_on_connected_node, "Network required - ensure connectivity"}

          capability.category == :io_bound ->
            {:schedule_on_io_node, "I/O operation - use I/O-optimized node"}

          true ->
            {:schedule_normal, "Standard execution"}
        end

      {:error, :not_found} ->
        {:schedule_unknown, "No capability metadata - use default scheduling"}
    end
  end

  # Example usage
  def demo_scheduling() do
    # Sample scheduling decisions
    [
      {File, :read, 1},
      {Enum, :map, 2},
      {HTTPoison, :get, 1},
      {MyModule, :heavy_computation, 1}
    ]
    |> Enum.each(fn {mod, func, arity} ->
      {strategy, reason} = select_optimal_node(mod, func, arity)
      IO.puts("#{mod}.#{func}/#{arity}: #{strategy} - #{reason}")
    end)
  end
end
```

### Integration 2: Development-Time Optimization Hints

```elixir
defmodule DevTools.PerformanceHints do
  alias Prismatic.IR.BEAM.Registry

  def analyze_code_performance(module) do
    IO.puts("🔍 Analyzing #{module} for performance opportunities...")

    # Get all capabilities for the module
    all_caps = Registry.all()
    module_caps = Enum.filter(all_caps, &(&1.module == module))

    if Enum.empty?(module_caps) do
      IO.puts("❌ No capabilities found for #{module}")
      return :no_data
    end

    # Analyze performance patterns
    slow_operations = Enum.filter(module_caps, &(&1.performance_class == :slow))
    io_operations = Enum.filter(module_caps, &(&1.category == :io_bound))
    external_calls = Enum.filter(module_caps, &(&1.category == :external_api))

    # Generate optimization recommendations
    IO.puts("\n📊 Performance Analysis for #{module}:")
    IO.puts("Total functions analyzed: #{length(module_caps)}")

    if length(slow_operations) > 0 do
      IO.puts("\n⚠️  Slow Operations (consider optimization):")
      Enum.each(slow_operations, fn cap ->
        IO.puts("  - #{cap.function}/#{cap.arity} (#{cap.performance_class})")
        suggest_optimizations(cap)
      end)
    end

    if length(io_operations) > 0 do
      IO.puts("\n💾 I/O Operations (consider caching/async):")
      Enum.each(io_operations, fn cap ->
        IO.puts("  - #{cap.function}/#{cap.arity}")
      end)
    end

    if length(external_calls) > 0 do
      IO.puts("\n🌐 External API Calls (add error handling/timeouts):")
      Enum.each(external_calls, fn cap ->
        IO.puts("  - #{cap.function}/#{cap.arity}")
      end)
    end

    performance_score = calculate_performance_score(module_caps)
    IO.puts("\n📈 Performance Score: #{performance_score}/100")

    :ok
  end

  defp suggest_optimizations(capability) do
    suggestions = []

    suggestions = if capability.category == :io_bound do
      ["Consider caching results", "Use async execution" | suggestions]
    else
      suggestions
    end

    suggestions = if capability.constraints.requires_network? do
      ["Add timeout handling", "Implement retry logic" | suggestions]
    else
      suggestions
    end

    if length(suggestions) > 0 do
      Enum.each(suggestions, fn suggestion ->
        IO.puts("      💡 #{suggestion}")
      end)
    end
  end

  defp calculate_performance_score(capabilities) do
    # Simple scoring algorithm
    total_functions = length(capabilities)
    slow_functions = length(Enum.filter(capabilities, &(&1.performance_class == :slow)))
    fast_functions = length(Enum.filter(capabilities, &(&1.performance_class in [:instant, :fast])))

    base_score = 100
    penalty = slow_functions * 10
    bonus = fast_functions * 5

    max(0, min(100, base_score - penalty + bonus))
  end
end
```

## 📋 Demo Execution Guide

### Prerequisites

1. **Start IEx session** with proper PATH:
```bash
cd /Users/korczis/dev/prismatic-platform
PATH="/opt/homebrew/bin:/usr/local/bin:/usr/bin:/bin:/usr/sbin:/sbin:$PATH" iex -S mix
```

2. **Compile IR BEAM modules**:
```elixir
# In IEx
Code.compile_file("apps/prismatic_ir_pvm/lib/beam/capability.ex")
Code.compile_file("apps/prismatic_ir_pvm/lib/beam/profiles.ex")
Code.compile_file("apps/prismatic_ir_pvm/lib/beam/scanner.ex")
Code.compile_file("apps/prismatic_ir_pvm/lib/beam/registry.ex")
```

3. **Run demos in sequence**:
```elixir
# Demo 1: Basic discovery
# [Copy and run Demo 1 code above]

# Demo 2: Performance analysis
# [Copy and run Demo 2 code above]

# Demo 3: Telemetry integration
# [Copy and run Demo 3 code above]
```

### Expected Results

1. **Discovery**: 20-50 capabilities from scanned modules
2. **Analysis**: Performance distribution showing fast/medium/slow classifications
3. **Telemetry**: Real-time cost profile updates based on events
4. **Integration**: Scheduling decisions based on capability metadata

---

**Status**: DEMO MVP COMPLETE ✅
**Next**: Full platform integration and production deployment
**Classification**: PRODUCTION-READY EXAMPLES

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)
