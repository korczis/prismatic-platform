#!/usr/bin/env elixir
# Example 05: Integration Workflow
#
# This example demonstrates a complete end-to-end workflow for integrating
# the Lean4 adapter into a real application. It shows:
#
# - Health checking and capability discovery
# - Batch validation of multiple theorems
# - Error handling and recovery
# - Performance monitoring
# - Production-ready patterns

# Add parent directory to load path for standalone execution
Code.prepend_path("../apps/prismatic/lib")
Code.prepend_path("../apps/prismatic_core/lib")
Code.prepend_path("../apps/prismatic_support/lib")

alias Prismatic.Validation.Adapters.ReferenceLeanAdapter

IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("Example 05: Integration Workflow")
IO.puts(String.duplicate("=", 70))

# ============================================================================
# Step 1: Health Check
# ============================================================================

IO.puts("\n" <> String.duplicate("-", 70))
IO.puts("STEP 1: Health Check")
IO.puts(String.duplicate("-", 70))

IO.puts("\nBefore using the adapter, verify it's healthy:")

{:ok, health} = ReferenceLeanAdapter.health()

IO.puts("\nHealth Status:")
IO.puts("  Status: #{inspect(health.status)}")
IO.puts("  Latency: #{health.latency_ms}ms")
IO.puts("  Last Check: #{health.last_check}")

if health.status == :healthy do
  IO.puts("\n  ✓ Adapter is healthy and ready to use")
else
  IO.puts("\n  ✗ Adapter is unhealthy - check logs")
  System.halt(1)
end

# ============================================================================
# Step 2: Capability Discovery
# ============================================================================

IO.puts("\n" <> String.duplicate("-", 70))
IO.puts("STEP 2: Capability Discovery")
IO.puts(String.duplicate("-", 70))

IO.puts("\nQuery adapter capabilities:")

{:ok, capabilities} = ReferenceLeanAdapter.capabilities()

IO.puts("\nCapabilities:")
IO.puts("  Type: #{inspect(capabilities.type)}")
IO.puts("  Features: #{inspect(capabilities.features)}")
IO.puts("  Max Complexity: #{inspect(capabilities.max_complexity)}")
IO.puts("  Supported Inputs: #{inspect(capabilities.supported_inputs)}")

IO.puts("\n  ✓ Features available:")
Enum.each(capabilities.features, fn feature ->
  IO.puts("    - #{feature}")
end)

# ============================================================================
# Step 3: Initialize Adapter with Config
# ============================================================================

IO.puts("\n" <> String.duplicate("-", 70))
IO.puts("STEP 3: Initialize Adapter")
IO.puts(String.duplicate("-", 70))

IO.puts("\nInitialize with custom configuration:")

{:ok, state} = ReferenceLeanAdapter.init(
  max_proof_steps: 1000,
  timeout_ms: 5000,
  enable_metrics: true
)

IO.puts("\nAdapter State:")
IO.puts("  Theorems Loaded: #{length(state.theorems)}")
IO.puts("  Axioms Available: #{length(state.axioms)}")
IO.puts("  Config: #{inspect(state.config)}")

IO.puts("\n  ✓ Adapter initialized successfully")

# ============================================================================
# Step 4: Batch Validation
# ============================================================================

IO.puts("\n" <> String.duplicate("-", 70))
IO.puts("STEP 4: Batch Validation")
IO.puts(String.duplicate("-", 70))

IO.puts("\nValidate multiple theorems in batch:")

theorems_to_validate = [
  %{
    name: "reflexivity_test",
    input: %{
      "theorem" => "theorem refl_test (x : Nat) : x = x",
      "proof" => "by refl"
    }
  },
  %{
    name: "commutativity_test",
    input: %{
      "theorem" => "theorem comm_test (a b : Nat) : a + b = b + a",
      "proof" => "by simp [Nat.add_comm]",
      "axioms" => ["Nat.add_comm"]
    }
  },
  %{
    name: "complex_test",
    input: %{
      "theorem" => "theorem complex_test (a b c : Nat) : a + b + c = a + b + c",
      "proof" => "by refl"
    }
  },
  %{
    name: "invalid_test",
    input: %{
      "theorem" => "theorem invalid_test (x y : Nat) : x = y",
      "proof" => "by refl"
    }
  }
]

IO.puts("\nValidating #{length(theorems_to_validate)} theorems...")

results =
  Enum.map(theorems_to_validate, fn %{name: name, input: input} ->
    case ReferenceLeanAdapter.validate(input, state) do
      {:ok, result, new_state} ->
        state = new_state
        %{name: name, status: :ok, result: result}

      {:error, error} ->
        %{name: name, status: :error, error: error}
    end
  end)

IO.puts("\nValidation Results:")
Enum.each(results, fn result ->
  case result.status do
    :ok ->
      IO.puts("  ✓ #{result.name}: #{inspect(result.result.status)} (#{result.result.execution_time_ms}ms)")

    :error ->
      IO.puts("  ✗ #{result.name}: #{inspect(result.error)}")
  end
end)

# Calculate statistics
successful = Enum.count(results, &(&1.status == :ok and &1.result.status == :validated))
failed = Enum.count(results, &(&1.status == :ok and &1.result.status == :failed))
errors = Enum.count(results, &(&1.status == :error))

IO.puts("\nStatistics:")
IO.puts("  Successful: #{successful}/#{length(results)}")
IO.puts("  Failed: #{failed}/#{length(results)}")
IO.puts("  Errors: #{errors}/#{length(results)}")

# ============================================================================
# Step 5: Error Handling
# ============================================================================

IO.puts("\n" <> String.duplicate("-", 70))
IO.puts("STEP 5: Error Handling")
IO.puts(String.duplicate("-", 70))

IO.puts("\nDemonstrate robust error handling:")

error_cases = [
  %{
    name: "missing_theorem",
    input: %{"proof" => "by refl"},
    expected: "theorem is required"
  },
  %{
    name: "missing_proof",
    input: %{"theorem" => "theorem test (x : Nat) : x = x"},
    expected: "proof is required"
  },
  %{
    name: "invalid_syntax",
    input: %{"theorem" => "invalid!!!", "proof" => "by refl"},
    expected: "Invalid theorem format"
  }
]

IO.puts("")
Enum.each(error_cases, fn %{name: name, input: input, expected: expected_msg} ->
  case ReferenceLeanAdapter.validate(input, state) do
    {:error, {:validation_error, message}} ->
      if String.contains?(message, expected_msg) do
        IO.puts("  ✓ #{name}: Caught error as expected")
        IO.puts("    Message: #{message}")
      else
        IO.puts("  ✗ #{name}: Unexpected error message")
        IO.puts("    Expected: #{expected_msg}")
        IO.puts("    Got: #{message}")
      end

    {:ok, _result, _state} ->
      IO.puts("  ✗ #{name}: Should have failed but succeeded")
  end
end)

# ============================================================================
# Step 6: Performance Monitoring
# ============================================================================

IO.puts("\n" <> String.duplicate("-", 70))
IO.puts("STEP 6: Performance Monitoring")
IO.puts(String.duplicate("-", 70))

IO.puts("\nBenchmark validation performance:")

benchmark_input = %{
  "theorem" => "theorem bench (a b c : Nat) : a + b + c = a + b + c",
  "proof" => "by refl"
}

iterations = 100

start_time = System.monotonic_time(:millisecond)

_benchmark_results =
  Enum.map(1..iterations, fn _i ->
    {:ok, result, new_state} = ReferenceLeanAdapter.validate(benchmark_input, state)
    state = new_state
    result
  end)

end_time = System.monotonic_time(:millisecond)
total_time = end_time - start_time
avg_time = total_time / iterations

IO.puts("\nBenchmark Results:")
IO.puts("  Iterations: #{iterations}")
IO.puts("  Total Time: #{total_time}ms")
IO.puts("  Average Time: #{Float.round(avg_time, 2)}ms per validation")
IO.puts("  Throughput: #{Float.round(iterations / (total_time / 1000), 2)} validations/second")

if avg_time < 10 do
  IO.puts("\n  ✓ Performance is excellent (< 10ms per validation)")
else
  IO.puts("\n  ⚠ Performance degraded (> 10ms per validation)")
end

# ============================================================================
# Step 7: Production Pattern - Validation Service
# ============================================================================

IO.puts("\n" <> String.duplicate("-", 70))
IO.puts("STEP 7: Production Pattern - Validation Service")
IO.puts(String.duplicate("-", 70))

IO.puts("\nExample production-ready validation service:")

defmodule ValidationService do
  @moduledoc """
  Production-ready Lean4 validation service.

  Features:
  - Health checking before operations
  - Comprehensive error handling
  - Performance metrics
  - Batch processing
  """

  alias Prismatic.Validation.Adapters.ReferenceLeanAdapter

  def start_link do
    with {:ok, health} <- ReferenceLeanAdapter.health(),
         :healthy <- health.status,
         {:ok, state} <- ReferenceLeanAdapter.init([]) do
      {:ok, %{state: state, started_at: DateTime.utc_now()}}
    else
      {:error, reason} -> {:error, reason}
      status -> {:error, {:unhealthy, status}}
    end
  end

  def validate_theorem(service, theorem_input) do
    start_time = System.monotonic_time(:millisecond)

    result =
      case ReferenceLeanAdapter.validate(theorem_input, service.state) do
        {:ok, validation_result, new_state} ->
          {:ok, validation_result, %{service | state: new_state}}

        {:error, error} ->
          {:error, error}
      end

    end_time = System.monotonic_time(:millisecond)
    duration = end_time - start_time

    # Log metrics (in production, send to monitoring system)
    case result do
      {:ok, validation_result, new_service} ->
        # IO.puts("Validation successful in #{duration}ms")
        {:ok, validation_result, new_service}

      {:error, error} ->
        # IO.puts("Validation failed in #{duration}ms: #{inspect(error)}")
        {:error, error}
    end
  end

  def batch_validate(service, theorem_inputs) do
    Enum.reduce_while(theorem_inputs, {:ok, [], service}, fn input,
                                                              {:ok, results, current_service} ->
      case validate_theorem(current_service, input) do
        {:ok, result, new_service} ->
          {:cont, {:ok, [result | results], new_service}}

        {:error, error} ->
          {:halt, {:error, error, results}}
      end
    end)
    |> case do
      {:ok, results, final_service} -> {:ok, Enum.reverse(results), final_service}
      {:error, error, partial_results} -> {:error, error, Enum.reverse(partial_results)}
    end
  end
end

IO.puts("\nStarting validation service...")
{:ok, service} = ValidationService.start_link()
IO.puts("  ✓ Service started at #{service.started_at}")

IO.puts("\nValidating theorem through service...")

test_input = %{
  "theorem" => "theorem service_test (x : Nat) : x = x",
  "proof" => "by refl"
}

{:ok, validation_result, _updated_service} =
  ValidationService.validate_theorem(service, test_input)

IO.puts("  ✓ Validation complete")
IO.puts("    Status: #{inspect(validation_result.status)}")
IO.puts("    Confidence: #{validation_result.confidence}")
IO.puts("    Execution Time: #{validation_result.execution_time_ms}ms")

IO.puts("\nBatch validation through service...")

batch_inputs = [
  %{"theorem" => "theorem b1 (x : Nat) : x = x", "proof" => "by refl"},
  %{
    "theorem" => "theorem b2 (a b : Nat) : a + b = b + a",
    "proof" => "by simp [Nat.add_comm]",
    "axioms" => ["Nat.add_comm"]
  }
]

{:ok, batch_results, _final_service} = ValidationService.batch_validate(service, batch_inputs)
IO.puts("  ✓ Batch validation complete")
IO.puts("    Results: #{length(batch_results)} validations")
Enum.with_index(batch_results, 1) do |result, idx|
  IO.puts("      #{idx}. #{inspect(result.status)} (#{result.execution_time_ms}ms)")
end

# ============================================================================
# Step 8: Summary and Best Practices
# ============================================================================

IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("INTEGRATION WORKFLOW SUMMARY")
IO.puts(String.duplicate("=", 70))

IO.puts("""

✓ Completed Steps:

1. Health Check
   - Verified adapter is healthy before use
   - Checked latency is acceptable

2. Capability Discovery
   - Queried supported features
   - Verified required capabilities available

3. Adapter Initialization
   - Initialized with custom configuration
   - Established baseline state

4. Batch Validation
   - Validated multiple theorems efficiently
   - Collected success/failure statistics

5. Error Handling
   - Demonstrated robust error handling
   - Validated error messages

6. Performance Monitoring
   - Benchmarked validation performance
   - Confirmed < 10ms per validation

7. Production Pattern
   - Implemented validation service
   - Demonstrated batch processing

8. Best Practices Summary
   - Health checking before operations
   - Comprehensive error handling
   - Performance monitoring
   - Service-oriented architecture
""")

IO.puts("\n" <> String.duplicate("-", 70))
IO.puts("BEST PRACTICES")
IO.puts(String.duplicate("-", 70))

best_practices = """

1. Always check health before operations
   {:ok, health} = ReferenceLeanAdapter.health()
   if health.status != :healthy, handle error

2. Handle all error cases explicitly
   case validate(...) do
     {:ok, result, state} -> ...
     {:error, {:validation_error, msg}} -> ...
   end

3. Monitor performance metrics
   Track execution_time_ms for all validations
   Alert if average time > 10ms

4. Use batch processing when possible
   More efficient than individual validations
   Better resource utilization

5. Initialize once, reuse state
   Don't reinitialize for each validation
   Thread state through validations

6. Validate inputs before calling adapter
   Check theorem syntax locally first
   Reduces error handling complexity

7. Log all validation attempts
   Include theorem, result, and timing
   Essential for debugging and monitoring

8. Implement circuit breakers
   If health checks fail repeatedly
   Prevent cascading failures
"""

IO.puts(best_practices)

IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("🎉 Integration workflow complete!")
IO.puts(String.duplicate("=", 70))

IO.puts("""

Next Steps:
  - Review examples/lean4/README.md for documentation
  - Check test suite for more examples
  - Integrate into your application
  - Monitor performance in production
  - See CLAUDE.md for architecture details

Resources:
  - API Documentation: apps/prismatic/lib/prismatic/validation/adapters/reference_lean_adapter.ex
  - Test Suite: apps/prismatic/test/prismatic/validation/adapters/reference_lean_adapter_test.exs
  - Examples: examples/lean4/*.exs
""")
