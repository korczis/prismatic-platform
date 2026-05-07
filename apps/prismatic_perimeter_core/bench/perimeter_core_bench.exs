# Prismatic Perimeter Core Benchmarks
# Run with: mix run --no-start apps/prismatic_perimeter_core/bench/perimeter_core_bench.exs
#
# NMND Doctrine: Comprehensive performance validation
# NO MERCY - Every operation measured precisely
# NO DOUBTS - Data-driven performance insights

# Start minimal dependencies manually
Application.ensure_all_started(:logger)
Application.ensure_all_started(:telemetry)
Application.ensure_all_started(:jason)
Application.ensure_all_started(:uuid)

alias PrismaticPerimeterCore.{AuditTrail, EvidenceManager, Telemetry, TrustBoundary, WorkspaceManager}

# =============================================================================
# SETUP
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("  PRISMATIC PERIMETER CORE - BENCHEE PERFORMANCE SUITE")
IO.puts("  NMND Doctrine: Measure without mercy, report without doubt")
IO.puts(String.duplicate("=", 70) <> "\n")

# Start only required services (isolated mode)
{:ok, _} = Telemetry.start_link([])
{:ok, _} = AuditTrail.start_link([])
{:ok, _} = EvidenceManager.start_link([])
{:ok, _} = WorkspaceManager.start_link([])
{:ok, _} = TrustBoundary.start_link([])

# Small delay to ensure all services are ready
Process.sleep(100)

# Common benchmark options - shorter times to avoid resource exhaustion
bench_opts = [
  warmup: 0.5,
  time: 2,
  memory_time: 0.5,
  formatters: [Benchee.Formatters.Console]
]

# =============================================================================
# BENCHMARK: AUDIT TRAIL
# =============================================================================

IO.puts("\n### AUDIT TRAIL BENCHMARKS ###\n")

Benchee.run(
  %{
    "AuditTrail.log_workspace_creation/2" => fn ->
      workspace_id = "ws_bench_#{System.unique_integer([:positive])}"
      AuditTrail.log_workspace_creation(workspace_id, %{type: :benchmark})
    end,
    "AuditTrail.log_security_violation/3" => fn ->
      resource_id = "res_bench_#{System.unique_integer([:positive])}"
      AuditTrail.log_security_violation(resource_id, "benchmark_violation", %{test: true})
    end,
    "AuditTrail.get_system_status/0" => fn ->
      AuditTrail.get_system_status()
    end,
    "AuditTrail.health_check/0" => fn ->
      AuditTrail.health_check()
    end
  },
  bench_opts
)

# =============================================================================
# BENCHMARK: EVIDENCE MANAGER
# =============================================================================

IO.puts("\n### EVIDENCE MANAGER BENCHMARKS ###\n")

# Create a single test chain for read operations
{:ok, bench_chain_id} = EvidenceManager.init_chain("bench_workspace_single", %{purpose: "benchmark"})

Benchee.run(
  %{
    "EvidenceManager.init_chain/2" => fn ->
      workspace_id = "ws_bench_#{System.unique_integer([:positive])}"
      EvidenceManager.init_chain(workspace_id, %{purpose: "benchmark"})
    end,
    "EvidenceManager.add_evidence/3" => fn ->
      data = %{action: "benchmark_action", value: :rand.uniform(1000)}
      EvidenceManager.add_evidence(bench_chain_id, data, %{step: :rand.uniform(100)})
    end,
    "EvidenceManager.get_chain/1" => fn ->
      EvidenceManager.get_chain(bench_chain_id)
    end,
    "EvidenceManager.health_check/0" => fn ->
      EvidenceManager.health_check()
    end
  },
  bench_opts
)

# =============================================================================
# BENCHMARK: TRUST BOUNDARY (Read operations only)
# =============================================================================

IO.puts("\n### TRUST BOUNDARY BENCHMARKS ###\n")

Benchee.run(
  %{
    "TrustBoundary.get_system_status/0" => fn ->
      TrustBoundary.get_system_status()
    end,
    "TrustBoundary.health_check/0" => fn ->
      TrustBoundary.health_check()
    end,
    "TrustBoundary.list_sandboxes/0" => fn ->
      TrustBoundary.list_sandboxes()
    end
  },
  bench_opts
)

# =============================================================================
# BENCHMARK: TELEMETRY
# =============================================================================

IO.puts("\n### TELEMETRY BENCHMARKS ###\n")

Benchee.run(
  %{
    "Telemetry.emit/3" => fn ->
      Telemetry.emit([:benchmark, :test, :event], %{value: :rand.uniform(1000)}, %{source: "benchmark"})
    end,
    "Telemetry.get_stats/0" => fn ->
      Telemetry.get_stats()
    end,
    "Telemetry.health_check/0" => fn ->
      Telemetry.health_check()
    end
  },
  bench_opts
)

# =============================================================================
# BENCHMARK: WORKSPACE MANAGER (Read-only operations)
# =============================================================================

IO.puts("\n### WORKSPACE MANAGER BENCHMARKS (Read-only) ###\n")

# Create ONE workspace for read operations
{:ok, bench_workspace_id} = WorkspaceManager.create(%{
  type: :research,
  security_level: :low,
  resource_limits: %{memory_mb: 256, cpu_percent: 10},
  trust_level: :trusted,
  metadata: %{purpose: "benchmark_readonly"}
})

Benchee.run(
  %{
    "WorkspaceManager.get_status/1" => fn ->
      WorkspaceManager.get_status(bench_workspace_id)
    end,
    "WorkspaceManager.list/0" => fn ->
      WorkspaceManager.list()
    end,
    "WorkspaceManager.health_check/0" => fn ->
      WorkspaceManager.health_check()
    end
  },
  bench_opts
)

# =============================================================================
# SUMMARY
# =============================================================================

IO.puts("\n" <> String.duplicate("=", 70))
IO.puts("  BENCHMARK COMPLETE - NMND VERIFIED")
IO.puts("  All operations measured without mercy, reported without doubt")
IO.puts(String.duplicate("=", 70) <> "\n")
