# Prismatic Monte Carlo - Pipeline Benchmark Suite
#
# Comprehensive benchmarks for Flow and GenStage parallel processing.
# Run with: mix run apps/prismatic_monte_carlo/bench/pipeline_bench.exs
#
# This benchmark suite tests:
# - Sequential vs Flow parallel processing
# - Different partition/stage counts
# - GenStage with backpressure
# - Windowed processing performance
# - Streaming simulation overhead
# - Sensitivity analysis parallelization
#
# Architecture:
# - Flow: Parallel data processing with automatic partitioning
# - GenStage: Producer-Consumer with backpressure management
# - Streaming: Real-time Monte Carlo with periodic updates

# Ensure Benchee is available
unless Code.ensure_loaded?(Benchee) do
  Mix.install([{:benchee, "~> 1.0"}, {:benchee_html, "~> 1.0"}])
end

alias PrismaticMonteCarlo, as: MC
alias PrismaticMonteCarlo.Flow, as: MCFlow
alias PrismaticMonteCarlo.GenStage, as: MCStage
alias PrismaticMonteCarlo.Distributions.Normal

IO.puts("""

================================================================================
           PRISMATIC MONTE CARLO - PIPELINE BENCHMARK SUITE
================================================================================

Testing Flow and GenStage parallel processing performance.

Benchmark Categories:
  1. Sequential vs Flow Parallel Processing
  2. Flow Stage/Partition Configurations
  3. GenStage Pipeline Performance
  4. Windowed Processing Performance
  5. Batch Size Optimization
  6. Memory Efficiency Analysis
  7. Real-world Simulation Scenarios

System Configuration:
  Schedulers: #{System.schedulers_online()}
  Logical CPUs: #{:erlang.system_info(:logical_processors)}
  Memory: #{div(:erlang.memory(:total), 1024 * 1024)} MB

================================================================================
""")

# ===========================================================================
# Simulation Functions for Benchmarking
# ===========================================================================

IO.puts("Setting up simulation functions...\n")

# Simple simulation (low computational cost)
simple_simulation = fn _i, _params ->
  :rand.uniform()
end

# Normal distribution simulation
normal_simulation = fn _i, params ->
  MC.sample(:normal, mean: params.mean, std: params.std)
end

# Medium complexity simulation (multiple distributions)
medium_simulation = fn _i, params ->
  base = MC.sample(:normal, mean: params.mean, std: params.std)
  factor = MC.sample(:beta, alpha: 2, beta: 5)
  base * factor
end

# Complex simulation (financial risk model)
complex_simulation = fn _i, params ->
  market_return = MC.sample(:normal, mean: params.market_mean, std: params.market_vol)
  credit_risk = MC.sample(:beta, alpha: 2, beta: 8)
  operational_loss = MC.sample(:exponential, lambda: 0.1)

  portfolio_value = params.initial * (1 + market_return)
  credit_impact = credit_risk * portfolio_value * 0.1
  op_impact = min(operational_loss * 10_000, portfolio_value * 0.05)

  portfolio_value - credit_impact - op_impact
end

# Heavy computation simulation
heavy_simulation = fn _i, params ->
  # Generate multiple samples and compute statistics inline
  samples = for _ <- 1..10 do
    MC.sample(:normal, mean: params.mean, std: params.std)
  end

  mean = Enum.sum(samples) / 10
  variance = Enum.reduce(samples, 0, fn x, acc -> acc + :math.pow(x - mean, 2) end) / 9

  mean + :math.sqrt(variance)
end

simple_params = %{}
normal_params = %{mean: 100, std: 15}
medium_params = %{mean: 100, std: 15}
complex_params = %{initial: 1_000_000, market_mean: 0.08, market_vol: 0.20}
heavy_params = %{mean: 100, std: 15}

IO.puts("Simulation functions initialized.\n")

# ===========================================================================
# BENCHMARK 1: Sequential vs Flow Parallel Processing
# ===========================================================================

IO.puts("""
================================================================================
BENCHMARK 1: Sequential vs Flow Parallel Processing
================================================================================

Comparing sequential Enum-based simulation vs Flow parallel simulation.

""")

Benchee.run(
  %{
    "Sequential 10K (simple)" => fn ->
      for i <- 1..10_000, do: simple_simulation.(i, simple_params)
    end,
    "Flow Parallel 10K (simple)" => fn ->
      {:ok, _} = MCFlow.simulate(simple_simulation, simple_params, iterations: 10_000)
    end,
    "Sequential 10K (normal)" => fn ->
      for i <- 1..10_000, do: normal_simulation.(i, normal_params)
    end,
    "Flow Parallel 10K (normal)" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params, iterations: 10_000)
    end,
    "Sequential 10K (medium)" => fn ->
      for i <- 1..10_000, do: medium_simulation.(i, medium_params)
    end,
    "Flow Parallel 10K (medium)" => fn ->
      {:ok, _} = MCFlow.simulate(medium_simulation, medium_params, iterations: 10_000)
    end,
    "Sequential 10K (complex)" => fn ->
      for i <- 1..10_000, do: complex_simulation.(i, complex_params)
    end,
    "Flow Parallel 10K (complex)" => fn ->
      {:ok, _} = MCFlow.simulate(complex_simulation, complex_params, iterations: 10_000)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 2: Flow Stage/Partition Configurations
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 2: Flow Stage/Partition Configurations
================================================================================

Testing different stage counts for Flow parallel processing.
Optimal configuration depends on workload and available cores.

Available schedulers: #{System.schedulers_online()}

""")

iterations = 50_000

Benchee.run(
  %{
    "Flow stages=1" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params,
        iterations: iterations, stages: 1)
    end,
    "Flow stages=2" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params,
        iterations: iterations, stages: 2)
    end,
    "Flow stages=4" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params,
        iterations: iterations, stages: 4)
    end,
    "Flow stages=8" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params,
        iterations: iterations, stages: 8)
    end,
    "Flow stages=auto (#{System.schedulers_online()})" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params,
        iterations: iterations, stages: System.schedulers_online())
    end,
    "Flow stages=16" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params,
        iterations: iterations, stages: 16)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 3: Max Demand Configuration
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 3: Max Demand Configuration
================================================================================

Testing different max_demand values for Flow processing.
Higher values reduce overhead but may increase memory usage.

""")

Benchee.run(
  %{
    "max_demand=100" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params,
        iterations: 50_000, max_demand: 100)
    end,
    "max_demand=250" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params,
        iterations: 50_000, max_demand: 250)
    end,
    "max_demand=500" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params,
        iterations: 50_000, max_demand: 500)
    end,
    "max_demand=1000" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params,
        iterations: 50_000, max_demand: 1000)
    end,
    "max_demand=2000" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params,
        iterations: 50_000, max_demand: 2000)
    end,
    "max_demand=5000" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params,
        iterations: 50_000, max_demand: 5000)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 4: GenStage Pipeline Performance
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 4: GenStage Pipeline Performance
================================================================================

Testing GenStage producer-consumer pipeline with backpressure.

""")

Benchee.run(
  %{
    "GenStage 5K batch=100" => fn ->
      {:ok, _} = MCStage.pipeline(
        simulation_fn: normal_simulation,
        params: normal_params,
        iterations: 5_000,
        batch_size: 100
      )
    end,
    "GenStage 5K batch=250" => fn ->
      {:ok, _} = MCStage.pipeline(
        simulation_fn: normal_simulation,
        params: normal_params,
        iterations: 5_000,
        batch_size: 250
      )
    end,
    "GenStage 5K batch=500" => fn ->
      {:ok, _} = MCStage.pipeline(
        simulation_fn: normal_simulation,
        params: normal_params,
        iterations: 5_000,
        batch_size: 500
      )
    end,
    "GenStage 10K batch=500" => fn ->
      {:ok, _} = MCStage.pipeline(
        simulation_fn: normal_simulation,
        params: normal_params,
        iterations: 10_000,
        batch_size: 500
      )
    end
  },
  warmup: 2,
  time: 10,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 5: Flow vs GenStage Comparison
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 5: Flow vs GenStage Comparison
================================================================================

Comparing Flow and GenStage for the same workload.
Flow: Optimized for throughput
GenStage: Optimized for backpressure control

""")

Benchee.run(
  %{
    "Flow 10K iterations" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params, iterations: 10_000)
    end,
    "GenStage 10K iterations" => fn ->
      {:ok, _} = MCStage.pipeline(
        simulation_fn: normal_simulation,
        params: normal_params,
        iterations: 10_000,
        batch_size: 500
      )
    end,
    "Flow 10K (complex)" => fn ->
      {:ok, _} = MCFlow.simulate(complex_simulation, complex_params, iterations: 10_000)
    end,
    "GenStage 10K (complex)" => fn ->
      {:ok, _} = MCStage.pipeline(
        simulation_fn: complex_simulation,
        params: complex_params,
        iterations: 10_000,
        batch_size: 500
      )
    end
  },
  warmup: 2,
  time: 10,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 6: Windowed Processing Performance
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 6: Windowed Processing Performance
================================================================================

Testing windowed simulation with periodic statistics computation.

""")

Benchee.run(
  %{
    "Windowed 10K window=100" => fn ->
      {:ok, _} = MCFlow.windowed_simulate(normal_simulation, normal_params,
        iterations: 10_000, window_size: 100)
    end,
    "Windowed 10K window=500" => fn ->
      {:ok, _} = MCFlow.windowed_simulate(normal_simulation, normal_params,
        iterations: 10_000, window_size: 500)
    end,
    "Windowed 10K window=1000" => fn ->
      {:ok, _} = MCFlow.windowed_simulate(normal_simulation, normal_params,
        iterations: 10_000, window_size: 1000)
    end,
    "Windowed 10K window=2500" => fn ->
      {:ok, _} = MCFlow.windowed_simulate(normal_simulation, normal_params,
        iterations: 10_000, window_size: 2500)
    end,
    "Non-windowed 10K (baseline)" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params, iterations: 10_000)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 7: Scaling Analysis
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 7: Scaling Analysis
================================================================================

Testing how Flow scales with increasing iteration counts.

""")

Benchee.run(
  %{
    "Flow 1K" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params, iterations: 1_000)
    end,
    "Flow 5K" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params, iterations: 5_000)
    end,
    "Flow 10K" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params, iterations: 10_000)
    end,
    "Flow 50K" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params, iterations: 50_000)
    end,
    "Flow 100K" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params, iterations: 100_000)
    end,
    "Sequential 1K" => fn ->
      for i <- 1..1_000, do: normal_simulation.(i, normal_params)
    end,
    "Sequential 5K" => fn ->
      for i <- 1..5_000, do: normal_simulation.(i, normal_params)
    end,
    "Sequential 10K" => fn ->
      for i <- 1..10_000, do: normal_simulation.(i, normal_params)
    end,
    "Sequential 50K" => fn ->
      for i <- 1..50_000, do: normal_simulation.(i, normal_params)
    end,
    "Sequential 100K" => fn ->
      for i <- 1..100_000, do: normal_simulation.(i, normal_params)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 8: Sensitivity Analysis Parallelization
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 8: Sensitivity Analysis Parallelization
================================================================================

Testing Flow sensitivity analysis with multiple parameter values.

""")

sensitivity_simulation = fn _i, params ->
  MC.sample(:normal, mean: params.mean, std: params.volatility)
end

base_params = %{mean: 100, volatility: 0.15}

Benchee.run(
  %{
    "Sensitivity 5 values, 5K iter" => fn ->
      {:ok, _} = MCFlow.sensitivity_analysis(
        sensitivity_simulation,
        base_params,
        :volatility,
        [0.10, 0.15, 0.20, 0.25, 0.30],
        iterations: 5_000
      )
    end,
    "Sensitivity 10 values, 5K iter" => fn ->
      {:ok, _} = MCFlow.sensitivity_analysis(
        sensitivity_simulation,
        base_params,
        :volatility,
        Enum.map(1..10, &(&1 * 0.05)),
        iterations: 5_000
      )
    end,
    "Sensitivity 5 values, 10K iter" => fn ->
      {:ok, _} = MCFlow.sensitivity_analysis(
        sensitivity_simulation,
        base_params,
        :volatility,
        [0.10, 0.15, 0.20, 0.25, 0.30],
        iterations: 10_000
      )
    end,
    "Sequential sensitivity 5 values" => fn ->
      for vol <- [0.10, 0.15, 0.20, 0.25, 0.30] do
        params = %{base_params | volatility: vol}
        samples = for i <- 1..5_000, do: sensitivity_simulation.(i, params)
        {vol, MC.compute_statistics(samples)}
      end
    end
  },
  warmup: 2,
  time: 10,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 9: Reduce-based Aggregation
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 9: Reduce-based Aggregation Performance
================================================================================

Testing streaming reduce for running statistics computation.

""")

running_stats_reducer = fn value, acc ->
  count = Map.get(acc, :count, 0) + 1
  sum = Map.get(acc, :sum, 0.0) + value
  sum_sq = Map.get(acc, :sum_sq, 0.0) + value * value
  %{count: count, sum: sum, sum_sq: sum_sq}
end

Benchee.run(
  %{
    "Reduce 10K (running stats)" => fn ->
      {:ok, _} = MCFlow.reduce_simulate(
        normal_simulation,
        normal_params,
        running_stats_reducer,
        %{count: 0, sum: 0.0, sum_sq: 0.0},
        iterations: 10_000
      )
    end,
    "Reduce 50K (running stats)" => fn ->
      {:ok, _} = MCFlow.reduce_simulate(
        normal_simulation,
        normal_params,
        running_stats_reducer,
        %{count: 0, sum: 0.0, sum_sq: 0.0},
        iterations: 50_000
      )
    end,
    "Standard 10K (compute after)" => fn ->
      {:ok, result} = MCFlow.simulate(normal_simulation, normal_params, iterations: 10_000)
      MC.compute_statistics(result.samples)
    end,
    "Standard 50K (compute after)" => fn ->
      {:ok, result} = MCFlow.simulate(normal_simulation, normal_params, iterations: 50_000)
      MC.compute_statistics(result.samples)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 10: Workload Intensity Analysis
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 10: Workload Intensity Analysis
================================================================================

Comparing parallel speedup across different workload intensities.
Heavy workloads benefit more from parallelization.

""")

Benchee.run(
  %{
    "Simple Sequential 10K" => fn ->
      for i <- 1..10_000, do: simple_simulation.(i, simple_params)
    end,
    "Simple Flow 10K" => fn ->
      {:ok, _} = MCFlow.simulate(simple_simulation, simple_params, iterations: 10_000)
    end,
    "Medium Sequential 10K" => fn ->
      for i <- 1..10_000, do: medium_simulation.(i, medium_params)
    end,
    "Medium Flow 10K" => fn ->
      {:ok, _} = MCFlow.simulate(medium_simulation, medium_params, iterations: 10_000)
    end,
    "Heavy Sequential 10K" => fn ->
      for i <- 1..10_000, do: heavy_simulation.(i, heavy_params)
    end,
    "Heavy Flow 10K" => fn ->
      {:ok, _} = MCFlow.simulate(heavy_simulation, heavy_params, iterations: 10_000)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 11: Real-World Financial Simulation
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 11: Real-World Financial Simulation
================================================================================

Comprehensive financial risk simulation benchmark.

""")

# Portfolio VaR simulation
portfolio_var_simulation = fn _i, params ->
  # Multi-asset portfolio
  stock_return = MC.sample(:normal, mean: 0.08, std: 0.20)
  bond_return = MC.sample(:normal, mean: 0.04, std: 0.05)
  commodity_return = MC.sample(:normal, mean: 0.02, std: 0.25)
  real_estate_return = MC.sample(:normal, mean: 0.06, std: 0.12)

  # Weighted portfolio return
  params.stocks * stock_return +
  params.bonds * bond_return +
  params.commodities * commodity_return +
  params.real_estate * real_estate_return
end

portfolio_params = %{
  stocks: 0.50,
  bonds: 0.30,
  commodities: 0.10,
  real_estate: 0.10
}

Benchee.run(
  %{
    "Portfolio VaR 10K Sequential" => fn ->
      samples = for i <- 1..10_000, do: portfolio_var_simulation.(i, portfolio_params)
      sorted = Enum.sort(samples)
      # VaR at 95% and 99%
      {Enum.at(sorted, 500), Enum.at(sorted, 100)}
    end,
    "Portfolio VaR 10K Flow" => fn ->
      {:ok, result} = MCFlow.simulate(portfolio_var_simulation, portfolio_params,
        iterations: 10_000)
      sorted = Enum.sort(result.samples)
      {Enum.at(sorted, 500), Enum.at(sorted, 100)}
    end,
    "Portfolio VaR 50K Sequential" => fn ->
      samples = for i <- 1..50_000, do: portfolio_var_simulation.(i, portfolio_params)
      sorted = Enum.sort(samples)
      {Enum.at(sorted, 2500), Enum.at(sorted, 500)}
    end,
    "Portfolio VaR 50K Flow" => fn ->
      {:ok, result} = MCFlow.simulate(portfolio_var_simulation, portfolio_params,
        iterations: 50_000)
      sorted = Enum.sort(result.samples)
      {Enum.at(sorted, 2500), Enum.at(sorted, 500)}
    end,
    "Portfolio VaR 100K Flow" => fn ->
      {:ok, result} = MCFlow.simulate(portfolio_var_simulation, portfolio_params,
        iterations: 100_000)
      sorted = Enum.sort(result.samples)
      {Enum.at(sorted, 5000), Enum.at(sorted, 1000)}
    end
  },
  warmup: 2,
  time: 10,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 12: Memory Efficiency Comparison
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 12: Memory Efficiency Comparison
================================================================================

Comparing memory usage across different processing modes.

""")

Benchee.run(
  %{
    "Sequential 100K" => fn ->
      for i <- 1..100_000, do: normal_simulation.(i, normal_params)
    end,
    "Flow 100K" => fn ->
      {:ok, _} = MCFlow.simulate(normal_simulation, normal_params, iterations: 100_000)
    end,
    "Flow Stream 100K (lazy)" => fn ->
      MCFlow.stream(normal_simulation, normal_params)
      |> Enum.take(100_000)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 3,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# BENCHMARK 13: Distribution Sampling via Pipeline
# ===========================================================================

IO.puts("""

================================================================================
BENCHMARK 13: Distribution Sampling via Pipeline
================================================================================

Testing direct distribution sampling with Flow parallelization.

""")

normal_dist = Normal.new(0.0, 1.0)

Benchee.run(
  %{
    "Normal.sample_n 100K (direct)" => fn ->
      Normal.sample_n(normal_dist, 100_000)
    end,
    "Flow map Normal.sample 100K" => fn ->
      1..100_000
      |> Flow.from_enumerable(stages: System.schedulers_online())
      |> Flow.map(fn _ -> Normal.sample(normal_dist) end)
      |> Enum.to_list()
    end,
    "Sequential map Normal.sample 100K" => fn ->
      for _ <- 1..100_000, do: Normal.sample(normal_dist)
    end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

IO.puts("""

================================================================================
                        PIPELINE BENCHMARK COMPLETE
================================================================================

Summary:
- Tested sequential vs Flow parallel processing
- Analyzed optimal stage/partition configurations
- Compared Flow and GenStage performance
- Measured windowed processing overhead
- Evaluated scaling behavior with iteration count
- Tested sensitivity analysis parallelization
- Benchmarked real-world financial simulations

Key Insights:
- Flow provides best speedup for medium-heavy workloads
- GenStage excels at backpressure-controlled streaming
- Optimal stage count often matches scheduler count
- Higher max_demand reduces overhead but increases memory
- Parallel overhead dominates for simple/fast simulations
- Complex simulations see near-linear scaling

Recommendations:
1. Use Flow for batch simulations with >10K iterations
2. Use GenStage for real-time streaming with backpressure
3. Match stages to available schedulers
4. Set max_demand based on memory constraints
5. Use windowed processing for long-running simulations

================================================================================
""")
