#!/usr/bin/env elixir

# Lean4 Mycelium Integration Example
#
# This script demonstrates the complete integration between Lean4 formal proof validator
# and the Prismatic Mycelium coordination network.
#
# Usage:
#   mix run examples/lean4_mycelium_integration_example.exs

alias Prismatic.Validation.Adapters.ReferenceLeanAdapter
alias Prismatic.Validation.Adapters.ReferenceLeanAdapter.MyceliumIntegration
alias Prismatic.Kernel.Blackboard

IO.puts """
==========================================================================
Lean4 Mycelium Integration Example
==========================================================================

This example demonstrates:
1. Service registration with Mycelium network
2. Formal proof validation
3. Result publishing to Blackboard
4. Cached result retrieval
5. Health status reporting
6. Multi-modal coordination
"""

# =============================================================================
# Step 1: Service Registration
# =============================================================================

IO.puts "\n[STEP 1] Registering Lean4 validator with Mycelium network..."

registration_config = %{
  enabled: true,
  service_name: :lean4_example_validator,
  share_results: true,
  cache_ttl: :timer.minutes(30)
}

case MyceliumIntegration.register_service(registration_config) do
  {:ok, service_info} ->
    IO.puts "✓ Service registered successfully"
    IO.puts "  Service Name: #{service_info.service_name}"
    IO.puts "  Status: #{service_info.status}"
    IO.puts "  Capabilities: #{inspect(service_info.capabilities)}"
    IO.puts "  Registered At: #{service_info.registered_at}"

  {:error, reason} ->
    IO.puts "✗ Service registration failed: #{inspect(reason)}"
end

# =============================================================================
# Step 2: Initialize Lean4 Adapter with Mycelium
# =============================================================================

IO.puts "\n[STEP 2] Initializing Lean4 adapter with Mycelium integration..."

adapter_config = %{
  mycelium_enabled: true,
  enabled: true,
  service_name: :lean4_example_validator,
  cache_ttl: :timer.minutes(30)
}

{:ok, state} = ReferenceLeanAdapter.init(adapter_config)
IO.puts "✓ Adapter initialized with Mycelium enabled"

# =============================================================================
# Step 3: Validate a Simple Theorem
# =============================================================================

IO.puts "\n[STEP 3] Validating simple identity theorem..."

simple_input = %{
  theorem: "theorem test_identity (x : Nat) : x = x",
  proof: "by refl",
  axioms: []
}

{:ok, result1, state} = ReferenceLeanAdapter.validate(simple_input, state)

IO.puts "✓ Validation completed"
IO.puts "  Status: #{result1.status}"
IO.puts "  Confidence: #{result1.confidence}"
IO.puts "  Execution Time: #{result1.execution_time_ms}ms"
IO.puts "  Proof Valid: #{result1.details.proof_valid}"
IO.puts "  Type Correct: #{result1.details.type_correct}"

# =============================================================================
# Step 4: Verify Blackboard Publication
# =============================================================================

IO.puts "\n[STEP 4] Verifying result published to Blackboard..."

# Calculate theorem hash
theorem_hash =
  :crypto.hash(:sha256, "#{simple_input.theorem}::#{simple_input.proof}")
  |> Base.encode16(case: :lower)
  |> String.slice(0..15)

blackboard_key = "lean4_result_#{theorem_hash}"

case Blackboard.get("validation_lean4", blackboard_key) do
  nil ->
    IO.puts "✗ Result not found in Blackboard (Mycelium might be disabled)"

  published_result ->
    IO.puts "✓ Result published to Blackboard"
    IO.puts "  Key: #{blackboard_key}"
    IO.puts "  Theorem Hash: #{theorem_hash}"
    IO.puts "  Confidence: #{published_result.confidence}"
    IO.puts "  Validated At: #{published_result.validated_at}"
end

# =============================================================================
# Step 5: Query Cached Result
# =============================================================================

IO.puts "\n[STEP 5] Retrieving cached result from Blackboard..."

case MyceliumIntegration.get_cached_result(simple_input.theorem, simple_input.proof) do
  {:ok, cached_result} ->
    IO.puts "✓ Cached result found!"
    IO.puts "  Cache hit - no validation needed"
    IO.puts "  Confidence: #{cached_result.confidence}"
    IO.puts "  Age: #{DateTime.diff(DateTime.utc_now(), cached_result.validated_at)} seconds"

  {:error, :not_found} ->
    IO.puts "✗ No cached result found"
end

# =============================================================================
# Step 6: Validate a Complex Theorem (with Axioms)
# =============================================================================

IO.puts "\n[STEP 6] Validating theorem with axioms..."

complex_input = %{
  theorem: "theorem add_comm (a b : Nat) : a + b = b + a",
  proof: "by simp [Nat.add_comm]",
  axioms: ["Nat.add_comm"]
}

{:ok, result2, state} = ReferenceLeanAdapter.validate(complex_input, state)

IO.puts "✓ Complex theorem validated"
IO.puts "  Status: #{result2.status}"
IO.puts "  Confidence: #{result2.confidence}"
IO.puts "  Axioms Used: #{inspect(result2.details.axioms_used)}"
IO.puts "  Proof Steps: #{result2.details.proof_steps}"

# =============================================================================
# Step 7: Report Health Status
# =============================================================================

IO.puts "\n[STEP 7] Reporting health status to Mycelium network..."

{:ok, health_status} = ReferenceLeanAdapter.health()

IO.puts "✓ Health check completed"
IO.puts "  Status: #{health_status.status}"
IO.puts "  Latency: #{health_status.latency_ms}ms"
IO.puts "  Last Check: #{health_status.last_check}"

# Verify health was reported to Blackboard
case Blackboard.get("validation_lean4", "health_lean4_validator") do
  nil ->
    IO.puts "  (Health not published to Blackboard - Mycelium might be disabled)"

  health_record ->
    IO.puts "  ✓ Health published to Blackboard"
    IO.puts "    Service: #{health_record.service}"
    IO.puts "    Reported At: #{health_record.reported_at}"
end

# =============================================================================
# Step 8: Coordinate Multi-Modal Validation
# =============================================================================

IO.puts "\n[STEP 8] Initiating multi-modal validation coordination..."

validation_id = "example-#{System.unique_integer()}"

coordination_request = %{
  theorem: "theorem associativity (a b c : Nat) : a + (b + c) = (a + b) + c",
  proof: "by simp [Nat.add_assoc]",
  coordinating_adapters: [:prolog, :nabla],
  priority: :high,
  timeout_ms: 30_000
}

case MyceliumIntegration.coordinate_validation(validation_id, coordination_request) do
  :ok ->
    IO.puts "✓ Coordination initiated"
    IO.puts "  Validation ID: #{validation_id}"
    IO.puts "  Coordinating with: #{inspect(coordination_request.coordinating_adapters)}"

    # Verify coordination request in Blackboard
    coord_key = "coordination_#{validation_id}"

    case Blackboard.get("validation_lean4", coord_key) do
      nil ->
        IO.puts "  (Coordination not stored in Blackboard)"

      coord_record ->
        IO.puts "  ✓ Coordination request stored in Blackboard"
        IO.puts "    Status: #{coord_record.status}"
        IO.puts "    Requested At: #{coord_record.requested_at}"
    end

  {:error, reason} ->
    IO.puts "✗ Coordination failed: #{inspect(reason)}"
end

# =============================================================================
# Step 9: Demonstrate Cache Performance
# =============================================================================

IO.puts "\n[STEP 9] Demonstrating cache performance benefits..."

# Validate same theorem again (should use cache)
IO.puts "Re-validating identity theorem (should hit cache)..."

start_time = System.monotonic_time(:millisecond)

case MyceliumIntegration.get_cached_result(simple_input.theorem, simple_input.proof) do
  {:ok, cached} ->
    cache_time = System.monotonic_time(:millisecond) - start_time
    IO.puts "✓ Cache hit! Extremely fast retrieval"
    IO.puts "  Cache lookup: #{cache_time}ms (vs #{result1.execution_time_ms}ms for validation)"
    IO.puts "  Speedup: #{Float.round(result1.execution_time_ms / max(cache_time, 1), 1)}x faster"

  {:error, :not_found} ->
    IO.puts "  Cache miss - performing full validation"
    {:ok, result, _} = ReferenceLeanAdapter.validate(simple_input, state)
    validation_time = System.monotonic_time(:millisecond) - start_time
    IO.puts "  Full validation: #{validation_time}ms"
end

# =============================================================================
# Step 10: Configuration Summary
# =============================================================================

IO.puts "\n[STEP 10] Current Mycelium configuration..."

config = MyceliumIntegration.get_config()

IO.puts "✓ Configuration loaded"
IO.puts "  Enabled: #{config.enabled}"
IO.puts "  Service Name: #{config.service_name}"
IO.puts "  Share Results: #{config.share_results}"
IO.puts "  Cache TTL: #{div(config.cache_ttl, 60_000)} minutes"
IO.puts "  Blackboard Frame: #{config.blackboard_frame}"

# =============================================================================
# Summary
# =============================================================================

IO.puts """

==========================================================================
Summary
==========================================================================

Demonstrated Features:
✓ Service registration with Mycelium network
✓ Lean4 formal proof validation with Mycelium integration
✓ Automatic result publishing to Blackboard
✓ Distributed caching with cache retrieval
✓ Health status reporting
✓ Multi-modal validation coordination
✓ Performance optimization via caching

Integration Status:
- Mycelium: #{if config.enabled, do: "ENABLED ✓", else: "DISABLED"}
- Blackboard: #{if Blackboard.get("validation_lean4", "service_#{config.service_name}"), do: "CONNECTED ✓", else: "NOT CONNECTED"}
- Coordination: READY ✓

Next Steps:
1. Enable Mycelium in production configuration
2. Monitor cache hit rates and performance metrics
3. Configure coordination with Prolog and Nabla adapters
4. Scale horizontally for distributed validation

For more information, see:
- Documentation: docs/validation/lean4-mycelium-integration.md
- Tests: test/prismatic/validation/adapters/reference_lean_adapter_mycelium_test.exs
- Source: lib/prismatic/validation/adapters/reference_lean_adapter/mycelium_integration.ex

==========================================================================
"""
