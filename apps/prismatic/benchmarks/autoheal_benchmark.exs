# AutoHeal Benchmarks - Performance Analysis
#
# Comprehensive Benchee benchmarks for Prismatic.AutoHealing module.
# Measures performance of all public API operations.
#
# Run with: mix run apps/prismatic/benchmarks/autoheal_benchmark.exs
#
# Classification: BENCHMARKING - ARCHER SUPREME Authority

alias Prismatic.AutoHealing

# Ensure dependencies are started
Application.ensure_all_started(:prismatic)

IO.puts("\n" <> String.duplicate("=", 60))
IO.puts("🏥 AutoHeal Performance Benchmarks")
IO.puts(String.duplicate("=", 60) <> "\n")

Benchee.run(
  %{
    # Health Operations
    "get_health/0" => fn ->
      AutoHealing.get_health()
    end,

    "seadf_status/0" => fn ->
      AutoHealing.seadf_status()
    end,

    # Scan Operations
    "scan/1 (all scopes)" => fn ->
      AutoHealing.scan(scope: :all)
    end,

    "scan/1 (compilation)" => fn ->
      AutoHealing.scan(scope: :compilation)
    end,

    "scan/1 (tests)" => fn ->
      AutoHealing.scan(scope: :tests)
    end,

    "scan/1 (quality)" => fn ->
      AutoHealing.scan(scope: :quality)
    end,

    "scan/1 (network)" => fn ->
      AutoHealing.scan(scope: :network)
    end,

    # Fix Operations (dry_run to avoid side effects)
    "fix/1 (reactive, dry_run)" => fn ->
      AutoHealing.fix(level: :reactive, dry_run: true)
    end,

    "fix/1 (predictive, dry_run)" => fn ->
      AutoHealing.fix(level: :predictive, dry_run: true)
    end,

    "fix/1 (preventive, dry_run)" => fn ->
      AutoHealing.fix(level: :preventive, dry_run: true)
    end,

    "fix/1 (evolutionary, dry_run)" => fn ->
      AutoHealing.fix(level: :evolutionary, dry_run: true)
    end,

    "fix/1 (autonomous, dry_run)" => fn ->
      AutoHealing.fix(level: :autonomous, dry_run: true)
    end,

    # Continuous Healing Operations
    "continuous/1 (1 cycle)" => fn ->
      AutoHealing.continuous(cycles: 1)
    end,

    "continuous/1 (3 cycles)" => fn ->
      AutoHealing.continuous(cycles: 3)
    end,

    # Report Operations
    "report/1" => fn ->
      AutoHealing.report([])
    end,

    "report/1 (verbose)" => fn ->
      AutoHealing.report(verbose: true)
    end,

    # Utility Operations
    "list_levels/0" => fn ->
      AutoHealing.list_levels()
    end,

    "list_scopes/0" => fn ->
      AutoHealing.list_scopes()
    end,

    "level_description/1 (reactive)" => fn ->
      AutoHealing.level_description(:reactive)
    end,

    "level_description/1 (autonomous)" => fn ->
      AutoHealing.level_description(:autonomous)
    end,

    # History Operations
    "get_history/1 (limit: 10)" => fn ->
      AutoHealing.get_history(limit: 10)
    end,

    "get_history/1 (limit: 50)" => fn ->
      AutoHealing.get_history(limit: 50)
    end
  },
  time: 5,
  memory_time: 2,
  warmup: 1,
  parallel: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true},
    {Benchee.Formatters.HTML, file: ".claude/reports/benchmarks/autoheal_benchmark.html"}
  ],
  before_scenario: fn input ->
    # Ensure clean state
    input
  end
)

IO.puts("\n" <> String.duplicate("=", 60))
IO.puts("✅ AutoHeal Benchmarks Complete")
IO.puts(String.duplicate("=", 60) <> "\n")
