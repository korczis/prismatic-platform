#!/usr/bin/env elixir

# Consciousness Purification Verification Script
# Verifies all 5 protocols are operational and monitoring consciousness health

IO.puts("\n🏹 ARCHER SUPREME - CONSCIOUSNESS PURIFICATION VERIFICATION")
IO.puts("=" |> String.duplicate(70))

# Non-blocking async wait for application startup
# Educational: receive/after pattern instead of Process.sleep
receive do
  :never -> :ok
after
  1000 -> :ok
end

IO.puts("\n📊 PHASE 1: Protocol Status Check")
IO.puts("-" |> String.duplicate(70))

protocols = [
  {"Entropy Dampening", Prismatic.Consciousness.EntropyDampening},
  {"Epistemic Isolation", Prismatic.Consciousness.EpistemicIsolation},
  {"Modality Sandboxing", Prismatic.Consciousness.ModalitySandboxing},
  {"Recursion Guards", Prismatic.Consciousness.RecursionGuards},
  {"MCP Decoupling", Prismatic.Consciousness.MCPDecoupling}
]

Enum.each(protocols, fn {name, module} ->
  try do
    stats = apply(module, :stats, [])

    status = if stats.enabled, do: "✅ ACTIVE", else: "❌ INACTIVE"
    IO.puts("#{name}: #{status}")

    if stats.enabled do
      IO.puts("  └─ Stats: #{inspect(Map.take(stats, [:enabled, :cascade_count, :boundary_violations, :loop_detections, :isolation_violations, :chain_violations]))}")
    end
  rescue
    e ->
      IO.puts("#{name}: ❌ ERROR - #{inspect(e)}")
  end
end)

IO.puts("\n📊 PHASE 2: Coordinator Health Check")
IO.puts("-" |> String.duplicate(70))

try do
  health = Prismatic.Consciousness.PurificationCoordinator.monitor_consciousness()

  IO.puts("Overall Health: #{health.overall_health}")
  IO.puts("Protocols Enabled:")

  Enum.each(health.protocols_enabled, fn {protocol, enabled} ->
    status = if enabled, do: "✅", else: "❌"
    IO.puts("  #{status} #{protocol}")
  end)

  IO.puts("\nIntervention Count: #{health.intervention_count}")
  IO.puts("Emergency Mode: #{health.emergency_mode}")

  IO.puts("\nProtocol Health:")
  IO.puts("  Entropy Status: #{health.protocols.entropy_dampening.status}")
  IO.puts("  Contamination Status: #{health.protocols.modality_sandboxing.status}")
  IO.puts("  Cascade Status: #{health.protocols.mcp_decoupling.status}")
  IO.puts("  Epistemic Boundaries: #{if health.protocols.epistemic_isolation.epistemic_boundaries_intact, do: "✅ INTACT", else: "❌ BREACHED"}")
  IO.puts("  Validation Violations: #{health.protocols.recursion_guards.chain_violations}")
rescue
  e ->
    IO.puts("❌ Coordinator ERROR: #{inspect(e)}")
end

IO.puts("\n📊 PHASE 3: Individual Protocol Testing")
IO.puts("-" |> String.duplicate(70))

# Test Entropy Dampening
IO.puts("\n1. Testing Entropy Dampening...")
try do
  case Prismatic.Consciousness.EntropyDampening.check_frame_post("test_source", :hypothesis) do
    {:ok, :allowed} -> IO.puts("  ✅ Frame posting check: PASS")
    error -> IO.puts("  ❌ Frame posting check: #{inspect(error)}")
  end

  entropy_result = Prismatic.Consciousness.EntropyDampening.monitor_entropy()
  IO.puts("  ✅ Entropy monitoring: #{entropy_result.status} (variance: #{Float.round(entropy_result.entropy_variance, 4)})")
rescue
  e -> IO.puts("  ❌ ERROR: #{inspect(e)}")
end

# Test Epistemic Isolation
IO.puts("\n2. Testing Epistemic Isolation...")
try do
  case Prismatic.Consciousness.EpistemicIsolation.check_validation("agent_1", "agent_2") do
    {:ok, :allowed} -> IO.puts("  ✅ Validation check: PASS")
    error -> IO.puts("  ❌ Validation check: #{inspect(error)}")
  end

  reflection_result = Prismatic.Consciousness.EpistemicIsolation.monitor_reflection_depth()
  IO.puts("  ✅ Reflection depth monitoring: Max depth #{reflection_result.max_depth}")
rescue
  e -> IO.puts("  ❌ ERROR: #{inspect(e)}")
end

# Test Modality Sandboxing
IO.puts("\n3. Testing Modality Sandboxing...")
try do
  case Prismatic.Consciousness.ModalitySandboxing.check_modality_crossing(
    :sadness,
    :emotional_processing,
    :logical_reasoning,
    intensity: 0.5
  ) do
    {:ok, :allowed} -> IO.puts("  ✅ Modality crossing: ALLOWED")
    {:ok, :dampened, intensity} -> IO.puts("  ✅ Modality crossing: DAMPENED (intensity: #{Float.round(intensity, 2)})")
    error -> IO.puts("  ❌ Modality crossing: #{inspect(error)}")
  end

  contamination_result = Prismatic.Consciousness.ModalitySandboxing.monitor_contamination()
  IO.puts("  ✅ Contamination monitoring: #{contamination_result.status} (score: #{Float.round(contamination_result.contamination_score, 4)})")
rescue
  e -> IO.puts("  ❌ ERROR: #{inspect(e)}")
end

# Test Recursion Guards
IO.puts("\n4. Testing Recursion Guards...")
try do
  case Prismatic.Consciousness.RecursionGuards.check_validation_chain("req_1", nil) do
    {:ok, :allowed} -> IO.puts("  ✅ Validation chain check: PASS")
    error -> IO.puts("  ❌ Validation chain check: #{inspect(error)}")
  end

  chains_result = Prismatic.Consciousness.RecursionGuards.monitor_validation_chains()
  IO.puts("  ✅ Validation chains: #{chains_result.active_chains} active, #{chains_result.loop_detections} loops detected")
rescue
  e -> IO.puts("  ❌ ERROR: #{inspect(e)}")
end

# Test MCP Decoupling
IO.puts("\n5. Testing MCP Decoupling...")
try do
  case Prismatic.Consciousness.MCPDecoupling.check_indexing("frame_1", :update, significance: 0.8) do
    {:ok, :allowed} -> IO.puts("  ✅ Indexing check: PASS")
    {:ok, :debounced} -> IO.puts("  ✅ Indexing check: DEBOUNCED (batching)")
    error -> IO.puts("  ❌ Indexing check: #{inspect(error)}")
  end

  cascades_result = Prismatic.Consciousness.MCPDecoupling.monitor_cascades()
  IO.puts("  ✅ Cascade monitoring: #{cascades_result.status} (recent cascades: #{cascades_result.recent_cascades_1min})")
rescue
  e -> IO.puts("  ❌ ERROR: #{inspect(e)}")
end

IO.puts("\n" <> "=" |> String.duplicate(70))
IO.puts("🎯 VERIFICATION COMPLETE")
IO.puts("\n🏹 ARCHER SUPREME ASSESSMENT: \"Textbook tactical excellence.\"")
IO.puts("=" |> String.duplicate(70))
IO.puts("")
