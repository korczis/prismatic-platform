# AutoEvolve Benchmarks - Performance Analysis
#
# Comprehensive Benchee benchmarks for Prismatic.AutoEvolution module.
# Measures performance of all public API operations.
#
# Run with: mix run apps/prismatic/benchmarks/autoevolve_benchmark.exs
#
# Classification: BENCHMARKING - ARCHER SUPREME Authority

alias Prismatic.AutoEvolution

# Ensure dependencies are started
Application.ensure_all_started(:prismatic)

IO.puts("\n" <> String.duplicate("=", 60))
IO.puts("🧬 AutoEvolve Performance Benchmarks")
IO.puts(String.duplicate("=", 60) <> "\n")

Benchee.run(
  %{
    # Status Operations
    "get_status/0" => fn ->
      AutoEvolution.get_status()
    end,

    "get_agent_stats/0" => fn ->
      AutoEvolution.get_agent_stats()
    end,

    # Evolution Operations
    "evolve/1 (1 cycle)" => fn ->
      AutoEvolution.evolve(cycles: 1, scope: :agents)
    end,

    "evolve/1 (3 cycles)" => fn ->
      AutoEvolution.evolve(cycles: 3, scope: :agents)
    end,

    # Analysis Operations
    "analyze/1" => fn ->
      AutoEvolution.analyze(verbose: false)
    end,

    "analyze/1 (verbose)" => fn ->
      AutoEvolution.analyze(verbose: true)
    end,

    # Genetic Operations
    "mendelize/1 (1 generation)" => fn ->
      AutoEvolution.mendelize(generations: 1)
    end,

    "mendelize/1 (3 generations)" => fn ->
      AutoEvolution.mendelize(generations: 3)
    end,

    # Network Operations
    "mycelialize/1 (1 cycle)" => fn ->
      AutoEvolution.mycelialize(cycles: 1)
    end,

    "mycelialize/1 (3 cycles)" => fn ->
      AutoEvolution.mycelialize(cycles: 3)
    end,

    # MEGA Operations
    "mega_evolve/0" => fn ->
      AutoEvolution.mega_evolve()
    end,

    # Utility Operations
    "list_scopes/0" => fn ->
      AutoEvolution.list_scopes()
    end
  },
  time: 5,
  memory_time: 2,
  warmup: 1,
  parallel: 1,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true},
    {Benchee.Formatters.HTML, file: ".claude/reports/benchmarks/autoevolve_benchmark.html"}
  ],
  before_scenario: fn input ->
    # Ensure clean state
    input
  end
)

IO.puts("\n" <> String.duplicate("=", 60))
IO.puts("✅ AutoEvolve Benchmarks Complete")
IO.puts(String.duplicate("=", 60) <> "\n")
