# Monte Carlo Simulation Benchmarks
#
# Run with: mix run apps/prismatic_core/bench/monte_carlo_bench.exs
#
# This benchmark suite tests:
# - Distribution sampling performance
# - Sequential vs parallel simulation
# - Statistical computation efficiency
# - Convergence detection overhead

alias PrismaticCore.MonteCarlo

# Ensure Benchee is available
unless Code.ensure_loaded?(Benchee) do
  Mix.install([{:benchee, "~> 1.0"}])
end

# ===========================================================================
# Benchmark Configuration
# ===========================================================================

IO.puts("""

╔══════════════════════════════════════════════════════════════════════════════╗
║           PRISMATIC MONTE CARLO BENCHMARKS                                    ║
║                                                                              ║
║  Testing distribution sampling, simulation modes, and statistical analysis  ║
╚══════════════════════════════════════════════════════════════════════════════╝
""")

# ===========================================================================
# Distribution Sampling Benchmarks
# ===========================================================================

IO.puts("\n=== Distribution Sampling Performance ===\n")

Benchee.run(
  %{
    "prismatic_core/MonteCarlo.sample/uniform" => fn -> MonteCarlo.sample(:uniform, min: 0, max: 100) end,
    "prismatic_core/MonteCarlo.sample/normal" => fn -> MonteCarlo.sample(:normal, mean: 0, std: 1) end,
    "prismatic_core/MonteCarlo.sample/beta" => fn -> MonteCarlo.sample(:beta, alpha: 2, beta: 5) end,
    "prismatic_core/MonteCarlo.sample/exponential" => fn -> MonteCarlo.sample(:exponential, lambda: 1) end,
    "prismatic_core/MonteCarlo.sample/poisson_small" => fn -> MonteCarlo.sample(:poisson, lambda: 5) end,
    "prismatic_core/MonteCarlo.sample/poisson_large" => fn -> MonteCarlo.sample(:poisson, lambda: 100) end,
    "prismatic_core/MonteCarlo.sample/bernoulli" => fn -> MonteCarlo.sample(:bernoulli, p: 0.5) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2,
  formatters: [
    {Benchee.Formatters.Console, extended_statistics: true}
  ]
)

# ===========================================================================
# Batch Sampling Benchmarks
# ===========================================================================

IO.puts("\n=== Batch Sampling Performance ===\n")

Benchee.run(
  %{
    "prismatic_core/MonteCarlo.sample_n/100" => fn -> MonteCarlo.sample_n(:normal, 100, mean: 0, std: 1) end,
    "prismatic_core/MonteCarlo.sample_n/1000" => fn -> MonteCarlo.sample_n(:normal, 1_000, mean: 0, std: 1) end,
    "prismatic_core/MonteCarlo.sample_n/10000" => fn -> MonteCarlo.sample_n(:normal, 10_000, mean: 0, std: 1) end,
    "prismatic_core/MonteCarlo.sample_n/100000" => fn -> MonteCarlo.sample_n(:normal, 100_000, mean: 0, std: 1) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2
)

# ===========================================================================
# Simulation Mode Benchmarks
# ===========================================================================

IO.puts("\n=== Simulation Mode Comparison ===\n")

simple_simulation = fn _i, _params ->
  MonteCarlo.sample(:normal, mean: 100, std: 15)
end

complex_simulation = fn _i, params ->
  # Multiple distributions and calculations
  market = MonteCarlo.sample(:normal, mean: 0.08, std: 0.2)
  credit = MonteCarlo.sample(:beta, alpha: 2, beta: 8)
  operational = MonteCarlo.sample(:exponential, lambda: 0.1)

  params.base * (1 + market) - credit * 0.1 * params.base - operational * 1000
end

params = %{base: 1_000_000}

Benchee.run(
  %{
    "prismatic_core/MonteCarlo.simulate/sequential_1k_simple" => fn ->
      MonteCarlo.simulate(simple_simulation, %{}, iterations: 1_000, parallel: false)
    end,
    "prismatic_core/MonteCarlo.simulate/parallel_1k_simple" => fn ->
      MonteCarlo.simulate(simple_simulation, %{}, iterations: 1_000, parallel: true)
    end,
    "prismatic_core/MonteCarlo.simulate/sequential_10k_simple" => fn ->
      MonteCarlo.simulate(simple_simulation, %{}, iterations: 10_000, parallel: false)
    end,
    "prismatic_core/MonteCarlo.simulate/parallel_10k_simple" => fn ->
      MonteCarlo.simulate(simple_simulation, %{}, iterations: 10_000, parallel: true)
    end,
    "prismatic_core/MonteCarlo.simulate/sequential_1k_complex" => fn ->
      MonteCarlo.simulate(complex_simulation, params, iterations: 1_000, parallel: false)
    end,
    "prismatic_core/MonteCarlo.simulate/parallel_1k_complex" => fn ->
      MonteCarlo.simulate(complex_simulation, params, iterations: 1_000, parallel: true)
    end
  },
  warmup: 2,
  time: 10,
  memory_time: 2
)

# ===========================================================================
# Statistics Computation Benchmarks
# ===========================================================================

IO.puts("\n=== Statistics Computation Performance ===\n")

samples_1k = MonteCarlo.sample_n(:normal, 1_000, mean: 100, std: 15)
samples_10k = MonteCarlo.sample_n(:normal, 10_000, mean: 100, std: 15)
samples_100k = MonteCarlo.sample_n(:normal, 100_000, mean: 100, std: 15)

Benchee.run(
  %{
    "prismatic_core/MonteCarlo.compute_statistics/1k" => fn -> MonteCarlo.compute_statistics(samples_1k) end,
    "prismatic_core/MonteCarlo.compute_statistics/10k" => fn -> MonteCarlo.compute_statistics(samples_10k) end,
    "prismatic_core/MonteCarlo.compute_statistics/100k" => fn -> MonteCarlo.compute_statistics(samples_100k) end,
    "prismatic_core/MonteCarlo.histogram/10k_20bins" => fn -> MonteCarlo.histogram(samples_10k, 20) end,
    "prismatic_core/MonteCarlo.histogram/10k_100bins" => fn -> MonteCarlo.histogram(samples_10k, 100) end,
    "prismatic_core/MonteCarlo.value_at_risk/95pct_10k" => fn -> MonteCarlo.value_at_risk(samples_10k, 0.95) end,
    "prismatic_core/MonteCarlo.expected_shortfall/95pct_10k" => fn -> MonteCarlo.expected_shortfall(samples_10k, 0.95) end
  },
  warmup: 2,
  time: 5,
  memory_time: 2
)

# ===========================================================================
# Convergence Detection Benchmarks
# ===========================================================================

IO.puts("\n=== Convergence Detection Performance ===\n")

# Fast converging function
constant_fn = fn _i, _params -> 100.0 end

# Slow converging function
variable_fn = fn _i, _params -> MonteCarlo.sample(:normal, mean: 100, std: 50) end

Benchee.run(
  %{
    "prismatic_core/MonteCarlo.simulate_until_converged/fast_tight" => fn ->
      MonteCarlo.simulate_until_converged(
        constant_fn,
        %{},
        convergence_threshold: 0.01,
        min_iterations: 100,
        max_iterations: 5000,
        batch_size: 100
      )
    end,
    "prismatic_core/MonteCarlo.simulate_until_converged/slow_loose" => fn ->
      MonteCarlo.simulate_until_converged(
        variable_fn,
        %{},
        convergence_threshold: 0.1,
        min_iterations: 100,
        max_iterations: 5000,
        batch_size: 100
      )
    end,
    "prismatic_core/MonteCarlo.simulate_until_converged/slow_tight" => fn ->
      MonteCarlo.simulate_until_converged(
        variable_fn,
        %{},
        convergence_threshold: 0.01,
        min_iterations: 100,
        max_iterations: 5000,
        batch_size: 100
      )
    end
  },
  warmup: 2,
  time: 10,
  memory_time: 2
)

# ===========================================================================
# Sensitivity Analysis Benchmarks
# ===========================================================================

IO.puts("\n=== Sensitivity Analysis Performance ===\n")

sensitivity_fn = fn _i, params ->
  base = params.base * params.multiplier
  noise = MonteCarlo.sample(:normal, mean: 0, std: params.volatility)
  base * (1 + noise)
end

Benchee.run(
  %{
    "prismatic_core/MonteCarlo.sensitivity_analysis/5pts_1k" => fn ->
      MonteCarlo.sensitivity_analysis(
        sensitivity_fn,
        %{base: 100, volatility: 0.1, multiplier: 1.0},
        :multiplier,
        [0.5, 0.75, 1.0, 1.25, 1.5],
        iterations: 1_000
      )
    end,
    "prismatic_core/MonteCarlo.sensitivity_analysis/10pts_1k" => fn ->
      MonteCarlo.sensitivity_analysis(
        sensitivity_fn,
        %{base: 100, volatility: 0.1, multiplier: 1.0},
        :multiplier,
        Enum.map(1..10, &(&1 * 0.2)),
        iterations: 1_000
      )
    end,
    "prismatic_core/MonteCarlo.sensitivity_analysis/5pts_5k" => fn ->
      MonteCarlo.sensitivity_analysis(
        sensitivity_fn,
        %{base: 100, volatility: 0.1, multiplier: 1.0},
        :multiplier,
        [0.5, 0.75, 1.0, 1.25, 1.5],
        iterations: 5_000
      )
    end
  },
  warmup: 2,
  time: 10,
  memory_time: 2
)

# ===========================================================================
# Real-World Scenario Benchmarks
# ===========================================================================

IO.puts("\n=== Real-World Scenario Performance ===\n")

# Due Diligence Risk Assessment
risk_assessment = fn _i, params ->
  # Multiple risk factors
  financial_health = MonteCarlo.sample(:beta, alpha: params.fin_alpha, beta: params.fin_beta)
  legal_risk = MonteCarlo.sample(:beta, alpha: 2, beta: 10)
  market_risk = MonteCarlo.sample(:normal, mean: 0, std: params.market_vol)
  operational_risk = MonteCarlo.sample(:exponential, lambda: 5)

  # Aggregate risk score
  weighted_score =
    0.4 * financial_health +
    0.2 * (1 - legal_risk) +
    0.25 * (0.5 + market_risk) +
    0.15 * (1 - min(1, operational_risk / 2))

  # Convert to risk level
  %{
    score: weighted_score,
    financial: financial_health,
    legal: legal_risk,
    market: market_risk,
    operational: operational_risk
  }
end

# Portfolio Simulation
portfolio_sim = fn _i, params ->
  # Asset returns
  stock_return = MonteCarlo.sample(:normal, mean: 0.08, std: 0.20)
  bond_return = MonteCarlo.sample(:normal, mean: 0.04, std: 0.05)
  real_estate = MonteCarlo.sample(:normal, mean: 0.06, std: 0.12)
  commodities = MonteCarlo.sample(:normal, mean: 0.02, std: 0.25)

  # Portfolio return
  params.stocks * stock_return +
  params.bonds * bond_return +
  params.real_estate * real_estate +
  params.commodities * commodities
end

risk_params = %{fin_alpha: 3, fin_beta: 2, market_vol: 0.15}
portfolio_params = %{stocks: 0.5, bonds: 0.3, real_estate: 0.15, commodities: 0.05}

Benchee.run(
  %{
    "prismatic_core/MonteCarlo.simulate/risk_assessment_10k" => fn ->
      MonteCarlo.simulate(risk_assessment, risk_params, iterations: 10_000)
    end,
    "prismatic_core/MonteCarlo.simulate/portfolio_10k" => fn ->
      MonteCarlo.simulate(portfolio_sim, portfolio_params, iterations: 10_000)
    end,
    "prismatic_core/MonteCarlo.simulate/risk_assessment_50k" => fn ->
      MonteCarlo.simulate(risk_assessment, risk_params, iterations: 50_000)
    end,
    "prismatic_core/MonteCarlo.simulate/portfolio_50k" => fn ->
      MonteCarlo.simulate(portfolio_sim, portfolio_params, iterations: 50_000)
    end
  },
  warmup: 2,
  time: 15,
  memory_time: 5
)

IO.puts("""

╔══════════════════════════════════════════════════════════════════════════════╗
║                        BENCHMARK COMPLETE                                     ║
╚══════════════════════════════════════════════════════════════════════════════╝
""")
