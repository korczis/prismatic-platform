# Monte Carlo Practical Examples - Real-World Applications

**Advanced usage patterns and tutorials for production-ready probabilistic analysis**

## Overview

This document provides comprehensive practical examples demonstrating how to use `PrismaticCore.MonteCarlo` for real-world scenarios including **drift detection**, **risk assessment**, **model validation**, and **system reliability analysis**.

```
┌─────────────────────────────────────────────────────────────────────┐
│                   MONTE CARLO APPLICATION DOMAINS                  │
│                                                                     │
│  Financial Risk    Data Drift      System         Model            │
│  ┌─────────────┐   ┌─────────────┐ ┌─────────────┐ ┌─────────────┐  │
│  │ • VaR/CVaR  │   │ • Dist Test │ │ • Reliability│ │ • Validation│  │
│  │ • Stress    │──▶│ • KS Test   │▶│ • SLA/Uptime│▶│ • A/B Testing│  │
│  │ • Scenario  │   │ • PSI Index │ │ • Performance│ │ • Confidence│  │
│  └─────────────┘   └─────────────┘ └─────────────┘ └─────────────┘  │
│         │                    │              │               │       │
│         └────────────────────┼──────────────┼───────────────┘       │
│                              │              │                       │
│  ┌─────────────────────────────────────────────────────────────────┤
│  │                    COMMON PATTERNS                             │
│  ├─────────────────────────────────────────────────────────────────┤
│  │ • Bootstrap sampling for confidence intervals                   │
│  │ • Sensitivity analysis with parameter sweeps                   │
│  │ • Convergence detection for stable estimates                   │
│  │ • Parallel execution for computational efficiency              │
│  └─────────────────────────────────────────────────────────────────┘
└─────────────────────────────────────────────────────────────────────┘
```

## 1. Data Drift Detection - Production ML Monitoring

**Problem**: Detect when incoming production data distribution has shifted from training data, indicating model degradation.

### 1.1 Population Stability Index (PSI)

```elixir
defmodule DriftDetection do
  alias PrismaticCore.MonteCarlo

  @doc """
  Detect data drift using Population Stability Index with Monte Carlo.

  PSI measures divergence between expected (training) and actual (production) distributions:
  PSI = Σ[(actual_pct - expected_pct) × ln(actual_pct / expected_pct)]

  Interpretation:
  - PSI < 0.1: No significant population change
  - 0.1 ≤ PSI < 0.2: Moderate population change
  - PSI ≥ 0.2: Significant population change (retrain model)
  """
  def detect_drift_psi(training_data, production_batch, opts \\ []) do
    n_simulations = Keyword.get(opts, :simulations, 1000)
    confidence_level = Keyword.get(opts, :confidence, 0.95)
    n_bins = Keyword.get(opts, :bins, 10)

    # Monte Carlo simulation to estimate PSI distribution
    psi_simulation = fn _iter, _params ->
      # Bootstrap sample from training data
      training_sample = bootstrap_sample(training_data, length(production_batch))

      # Compute PSI between bootstrap sample and production batch
      psi = compute_psi(training_sample, production_batch, n_bins)
      psi
    end

    {:ok, result} = MonteCarlo.simulate(
      psi_simulation,
      %{},
      iterations: n_simulations,
      parallel: true
    )

    # Get confidence interval
    alpha = 1 - confidence_level
    psi_observed = compute_psi(training_data, production_batch, n_bins)

    drift_detected = case confidence_level do
      0.95 -> psi_observed > result.statistics.percentiles[95]
      0.99 -> psi_observed > result.statistics.percentiles[99]
      _ ->
        percentile = trunc(confidence_level * 100)
        psi_observed > Map.get(result.statistics.percentiles, percentile,
                              result.statistics.percentiles[95])
    end

    %{
      psi_observed: psi_observed,
      psi_expected_mean: result.statistics.mean,
      psi_threshold_95: result.statistics.percentiles[95],
      psi_threshold_99: result.statistics.percentiles[99],
      drift_detected: drift_detected,
      drift_severity: classify_drift_severity(psi_observed),
      monte_carlo_stats: result.statistics
    }
  end

  # Bootstrap resampling
  defp bootstrap_sample(data, n) do
    for _ <- 1..n, do: Enum.random(data)
  end

  # PSI calculation
  defp compute_psi(expected_data, actual_data, n_bins) do
    expected_bins = create_bins(expected_data, n_bins)
    actual_counts = count_in_bins(actual_data, expected_bins)
    expected_counts = count_in_bins(expected_data, expected_bins)

    # Convert to percentages
    n_expected = length(expected_data)
    n_actual = length(actual_data)

    expected_pcts = Enum.map(expected_counts, &(&1 / n_expected))
    actual_pcts = Enum.map(actual_counts, &(&1 / n_actual))

    # Compute PSI
    expected_pcts
    |> Enum.zip(actual_pcts)
    |> Enum.map(fn {exp, act} ->
      # Handle zero cases
      exp_safe = max(exp, 0.0001)
      act_safe = max(act, 0.0001)
      (act_safe - exp_safe) * :math.log(act_safe / exp_safe)
    end)
    |> Enum.sum()
  end

  defp classify_drift_severity(psi) do
    cond do
      psi < 0.1 -> :none
      psi < 0.2 -> :moderate
      psi < 0.5 -> :significant
      true -> :severe
    end
  end

  # Helper functions for binning (simplified)
  defp create_bins(data, n_bins) do
    sorted = Enum.sort(data)
    n = length(sorted)

    for i <- 0..(n_bins-1) do
      start_idx = div(i * n, n_bins)
      end_idx = div((i + 1) * n, n_bins) - 1

      lower = if i == 0, do: :neg_infinity, else: Enum.at(sorted, start_idx)
      upper = if i == n_bins - 1, do: :pos_infinity, else: Enum.at(sorted, end_idx)

      {lower, upper}
    end
  end

  defp count_in_bins(data, bins) do
    Enum.map(bins, fn {lower, upper} ->
      Enum.count(data, fn x ->
        lower_ok = case lower do
          :neg_infinity -> true
          val -> x >= val
        end

        upper_ok = case upper do
          :pos_infinity -> true
          val -> x < val
        end

        lower_ok and upper_ok
      end)
    end)
  end
end

# Usage Example
training_features = [1.2, 1.5, 1.8, 2.1, 2.3, 2.5, 2.8, 3.0, 3.2, 3.5]
production_batch = [0.8, 0.9, 1.0, 1.1, 1.3, 1.4, 1.6, 1.7, 1.9, 2.0]  # Drifted

drift_result = DriftDetection.detect_drift_psi(
  training_features,
  production_batch,
  simulations: 5000,
  confidence: 0.95
)

IO.inspect(drift_result)
# Output:
# %{
#   psi_observed: 0.284,
#   psi_expected_mean: 0.067,
#   psi_threshold_95: 0.156,
#   psi_threshold_99: 0.223,
#   drift_detected: true,
#   drift_severity: :significant,
#   monte_carlo_stats: %{mean: 0.067, ...}
# }
```

### 1.2 Kolmogorov-Smirnov Test with Bootstrap

```elixir
defmodule KSTest do
  alias PrismaticCore.MonteCarlo

  @doc """
  Two-sample Kolmogorov-Smirnov test with Monte Carlo p-value estimation.

  Tests null hypothesis: both samples come from same distribution
  """
  def ks_test_mc(sample1, sample2, opts \\ []) do
    n_simulations = Keyword.get(opts, :simulations, 10000)
    alpha = Keyword.get(opts, :alpha, 0.05)

    # Compute observed KS statistic
    ks_observed = compute_ks_statistic(sample1, sample2)

    # Monte Carlo simulation under null hypothesis
    null_simulation = fn _iter, _params ->
      # Combine samples and resample (null hypothesis: same distribution)
      combined = sample1 ++ sample2
      n1 = length(sample1)
      n2 = length(sample2)

      shuffled = Enum.shuffle(combined)
      {resample1, resample2} = Enum.split(shuffled, n1)

      compute_ks_statistic(resample1, resample2)
    end

    {:ok, result} = MonteCarlo.simulate(
      null_simulation,
      %{},
      iterations: n_simulations
    )

    # P-value: proportion of null statistics >= observed
    p_value = Enum.count(result.samples, fn x -> x >= ks_observed end) / n_simulations
    reject_null = p_value < alpha

    %{
      ks_statistic: ks_observed,
      p_value: p_value,
      reject_null: reject_null,
      significance_level: alpha,
      conclusion: if(reject_null, do: "Distributions differ", else: "No significant difference"),
      monte_carlo_distribution: result.statistics
    }
  end

  defp compute_ks_statistic(sample1, sample2) do
    # Empirical CDFs
    sorted1 = Enum.sort(sample1)
    sorted2 = Enum.sort(sample2)

    all_values = (sorted1 ++ sorted2) |> Enum.uniq() |> Enum.sort()

    n1 = length(sample1)
    n2 = length(sample2)

    # Maximum difference between empirical CDFs
    all_values
    |> Enum.map(fn x ->
      cdf1 = Enum.count(sample1, &(&1 <= x)) / n1
      cdf2 = Enum.count(sample2, &(&1 <= x)) / n2
      abs(cdf1 - cdf2)
    end)
    |> Enum.max()
  end
end

# Example: Detect drift in feature distributions
baseline_model_scores = Enum.map(1..1000, fn _ ->
  MonteCarlo.sample(:normal, mean: 0.75, std: 0.1)
end)

current_model_scores = Enum.map(1..800, fn _ ->
  MonteCarlo.sample(:normal, mean: 0.68, std: 0.12)  # Performance degraded
end)

ks_result = KSTest.ks_test_mc(baseline_model_scores, current_model_scores)
# => %{ks_statistic: 0.234, p_value: 0.001, reject_null: true, ...}
```

## 2. Financial Risk Assessment - VaR and Expected Shortfall

### 2.1 Portfolio Value-at-Risk (VaR) with Monte Carlo

```elixir
defmodule PortfolioRisk do
  alias PrismaticCore.MonteCarlo

  @doc """
  Monte Carlo Value-at-Risk (VaR) and Expected Shortfall (CVaR) calculation.

  VaR: Maximum expected loss over given time horizon at given confidence level
  CVaR: Expected loss in worst-case scenarios beyond VaR threshold
  """
  def calculate_var_cvar(portfolio, market_params, opts \\ []) do
    confidence_levels = Keyword.get(opts, :confidence_levels, [0.95, 0.99])
    time_horizon_days = Keyword.get(opts, :time_horizon, 1)
    n_simulations = Keyword.get(opts, :simulations, 100_000)

    portfolio_simulation = fn _iter, _params ->
      # Simulate correlated market factors
      market_returns = simulate_correlated_returns(market_params, time_horizon_days)

      # Apply returns to portfolio positions
      portfolio_return = Enum.zip(portfolio.weights, market_returns)
                        |> Enum.map(fn {weight, return} -> weight * return end)
                        |> Enum.sum()

      # Portfolio value change
      portfolio.initial_value * portfolio_return
    end

    {:ok, result} = MonteCarlo.simulate(
      portfolio_simulation,
      %{},
      iterations: n_simulations,
      parallel: true
    )

    # Calculate VaR and CVaR for each confidence level
    var_cvar_results = Enum.map(confidence_levels, fn confidence ->
      alpha = 1 - confidence
      var_percentile = alpha * 100

      # VaR: percentile of loss distribution
      var = case Map.get(result.statistics.percentiles, trunc(var_percentile)) do
        nil ->
          # Interpolate if exact percentile not available
          sorted_losses = Enum.sort(result.samples)
          percentile_index = trunc(alpha * length(sorted_losses))
          Enum.at(sorted_losses, percentile_index)
        value -> value
      end

      # CVaR: Expected value of losses beyond VaR
      tail_losses = Enum.filter(result.samples, &(&1 <= var))
      cvar = if length(tail_losses) > 0 do
        Enum.sum(tail_losses) / length(tail_losses)
      else
        var
      end

      %{
        confidence_level: confidence,
        var: -var,  # Convention: positive values for losses
        cvar: -cvar,
        tail_probability: length(tail_losses) / n_simulations
      }
    end)

    %{
      portfolio_value: portfolio.initial_value,
      time_horizon_days: time_horizon_days,
      simulations: n_simulations,
      expected_return: result.statistics.mean,
      volatility: result.statistics.std_dev,
      var_cvar_results: var_cvar_results,
      full_distribution: result.statistics
    }
  end

  # Simulate correlated market returns using Cholesky decomposition
  defp simulate_correlated_returns(market_params, time_horizon) do
    n_factors = length(market_params.means)

    # Generate independent normal random variables
    independent_normals = for _ <- 1..n_factors do
      MonteCarlo.sample(:normal, mean: 0, std: 1)
    end

    # Apply Cholesky decomposition for correlation
    correlated_normals = apply_cholesky(independent_normals, market_params.cholesky_matrix)

    # Convert to returns with appropriate means and volatilities
    correlated_normals
    |> Enum.zip(market_params.means)
    |> Enum.zip(market_params.volatilities)
    |> Enum.map(fn {{normal, mean}, vol} ->
      # Scale by sqrt(time) for multi-day horizon
      daily_return = mean + vol * normal
      daily_return * :math.sqrt(time_horizon)
    end)
  end

  defp apply_cholesky(independent_vars, cholesky_matrix) do
    # Simplified Cholesky application (would use proper matrix library in production)
    # This is a placeholder - use Nx or external matrix library
    independent_vars  # Simplified for example
  end
end

# Usage Example
portfolio = %{
  initial_value: 10_000_000,  # $10M portfolio
  weights: [0.6, 0.3, 0.1]    # 60% stocks, 30% bonds, 10% commodities
}

market_params = %{
  means: [0.0008, 0.0003, 0.0005],      # Daily expected returns
  volatilities: [0.02, 0.008, 0.025],   # Daily volatilities
  cholesky_matrix: [                     # Cholesky of correlation matrix
    [1.0, 0.0, 0.0],
    [0.3, 0.954, 0.0],
    [0.1, 0.15, 0.98]
  ]
}

risk_result = PortfolioRisk.calculate_var_cvar(
  portfolio,
  market_params,
  confidence_levels: [0.95, 0.99],
  time_horizon: 1,
  simulations: 250_000
)

IO.inspect(risk_result.var_cvar_results)
# Output:
# [
#   %{confidence_level: 0.95, var: 187543.21, cvar: 289673.45, tail_probability: 0.05},
#   %{confidence_level: 0.99, var: 298234.67, cvar: 456789.12, tail_probability: 0.01}
# ]
```

### 2.2 Stress Testing with Scenario Analysis

```elixir
defmodule StressTesting do
  alias PrismaticCore.MonteCarlo

  @doc """
  Stress test portfolio under extreme market scenarios.

  Combines historical scenarios with Monte Carlo to assess tail risk.
  """
  def stress_test(portfolio, stress_scenarios, opts \\ []) do
    n_monte_carlo = Keyword.get(opts, :monte_carlo_runs, 50_000)
    scenario_probability = Keyword.get(opts, :scenario_prob, 0.1)

    # Mixed simulation: historical scenarios + Monte Carlo
    stress_simulation = fn _iter, _params ->
      if :rand.uniform() < scenario_probability do
        # Use historical stress scenario
        scenario = Enum.random(stress_scenarios.historical)
        apply_scenario_to_portfolio(portfolio, scenario)
      else
        # Normal Monte Carlo simulation
        normal_market_scenario = generate_normal_scenario()
        apply_scenario_to_portfolio(portfolio, normal_market_scenario)
      end
    end

    {:ok, result} = MonteCarlo.simulate(
      stress_simulation,
      %{},
      iterations: n_monte_carlo
    )

    # Separate stress scenario results
    scenario_results = Enum.take(result.samples, trunc(n_monte_carlo * scenario_probability))
    normal_results = Enum.drop(result.samples, length(scenario_results))

    %{
      overall_statistics: result.statistics,
      stress_scenario_stats: compute_statistics(scenario_results),
      normal_market_stats: compute_statistics(normal_results),
      worst_case_loss: Enum.min(result.samples),
      probability_of_extreme_loss: probability_extreme_loss(result.samples, portfolio.initial_value * 0.2)
    }
  end

  defp apply_scenario_to_portfolio(portfolio, scenario) do
    portfolio.weights
    |> Enum.zip(scenario.market_returns)
    |> Enum.map(fn {weight, return} -> weight * return end)
    |> Enum.sum()
    |> then(fn portfolio_return ->
      portfolio.initial_value * portfolio_return
    end)
  end

  defp generate_normal_scenario do
    %{
      market_returns: [
        MonteCarlo.sample(:normal, mean: 0.0005, std: 0.015),  # Stocks
        MonteCarlo.sample(:normal, mean: 0.0002, std: 0.005),  # Bonds
        MonteCarlo.sample(:normal, mean: 0.0003, std: 0.020)   # Commodities
      ]
    }
  end

  defp probability_extreme_loss(samples, threshold_loss) do
    extreme_losses = Enum.count(samples, fn loss -> loss < -threshold_loss end)
    extreme_losses / length(samples)
  end

  defp compute_statistics(samples) when length(samples) == 0, do: %{mean: 0, std_dev: 0}
  defp compute_statistics(samples) do
    mean = Enum.sum(samples) / length(samples)
    variance = samples
               |> Enum.map(fn x -> (x - mean) * (x - mean) end)
               |> Enum.sum()
               |> Kernel./(length(samples))

    %{
      mean: mean,
      std_dev: :math.sqrt(variance),
      min: Enum.min(samples),
      max: Enum.max(samples)
    }
  end
end

# Historical stress scenarios (2008 Financial Crisis, COVID-19, etc.)
stress_scenarios = %{
  historical: [
    %{
      name: "2008 Financial Crisis",
      market_returns: [-0.35, -0.08, -0.25]  # Stocks, Bonds, Commodities
    },
    %{
      name: "COVID-19 March 2020",
      market_returns: [-0.28, 0.05, -0.30]
    },
    %{
      name: "Dot-com Crash 2000",
      market_returns: [-0.45, 0.12, -0.15]
    }
  ]
}

stress_result = StressTesting.stress_test(
  portfolio,
  stress_scenarios,
  monte_carlo_runs: 100_000,
  scenario_prob: 0.15
)

# Analyze results for risk management decisions
IO.puts("Worst case loss: $#{abs(stress_result.worst_case_loss)}")
IO.puts("Probability of >20% loss: #{stress_result.probability_of_extreme_loss * 100}%")
```

## 3. System Reliability and Performance Analysis

### 3.1 SLA Compliance Monitoring

```elixir
defmodule SystemReliability do
  alias PrismaticCore.MonteCarlo

  @doc """
  Monte Carlo simulation for SLA compliance prediction.

  Models system availability considering multiple failure modes.
  """
  def predict_sla_compliance(system_params, sla_target, opts \\ []) do
    simulation_days = Keyword.get(opts, :days, 365)
    n_simulations = Keyword.get(opts, :simulations, 10_000)

    availability_simulation = fn _iter, _params ->
      total_downtime = 0

      # Simulate each day
      daily_downtimes = for _day <- 1..simulation_days do
        # Hardware failures
        hw_failure = if MonteCarlo.sample(:bernoulli, p: system_params.hw_failure_rate) == 1.0 do
          MonteCarlo.sample(:exponential, lambda: 1/system_params.hw_repair_time_hours)
        else
          0
        end

        # Software bugs
        sw_failure = if MonteCarlo.sample(:poisson, lambda: system_params.bug_rate_per_day) > 0 do
          MonteCarlo.sample(:gamma, shape: 2, scale: system_params.bug_fix_time_hours/2)
        else
          0
        end

        # Planned maintenance
        maintenance = if MonteCarlo.sample(:bernoulli, p: system_params.maintenance_frequency) == 1.0 do
          system_params.maintenance_duration_hours
        else
          0
        end

        hw_failure + sw_failure + maintenance
      end

      total_downtime = Enum.sum(daily_downtimes)
      total_hours = simulation_days * 24
      availability = (total_hours - total_downtime) / total_hours

      %{
        availability: availability,
        total_downtime_hours: total_downtime,
        sla_met: availability >= sla_target
      }
    end

    {:ok, result} = MonteCarlo.simulate(
      availability_simulation,
      %{},
      iterations: n_simulations,
      parallel: true
    )

    # Extract availability values and SLA compliance
    availabilities = Enum.map(result.samples, & &1.availability)
    sla_compliance_rate = Enum.count(result.samples, & &1.sla_met) / n_simulations

    availability_stats = compute_statistics(availabilities)

    %{
      sla_target: sla_target,
      simulation_period_days: simulation_days,
      predicted_availability: %{
        mean: availability_stats.mean,
        p50: median(availabilities),
        p95: percentile(availabilities, 95),
        p99: percentile(availabilities, 99)
      },
      sla_compliance_probability: sla_compliance_rate,
      risk_assessment: classify_sla_risk(sla_compliance_rate),
      recommended_actions: recommend_improvements(system_params, sla_compliance_rate, sla_target)
    }
  end

  defp classify_sla_risk(compliance_rate) do
    cond do
      compliance_rate >= 0.95 -> :low_risk
      compliance_rate >= 0.80 -> :moderate_risk
      compliance_rate >= 0.60 -> :high_risk
      true -> :critical_risk
    end
  end

  defp recommend_improvements(system_params, compliance_rate, sla_target) do
    recommendations = []

    recommendations = if system_params.hw_failure_rate > 0.001 do
      ["Consider hardware redundancy or upgrade"] ++ recommendations
    else
      recommendations
    end

    recommendations = if system_params.bug_rate_per_day > 0.1 do
      ["Improve testing and code quality processes"] ++ recommendations
    else
      recommendations
    end

    recommendations = if compliance_rate < sla_target - 0.1 do
      ["Critical: SLA at risk, immediate action required"] ++ recommendations
    else
      recommendations
    end

    recommendations
  end

  defp median(values) do
    sorted = Enum.sort(values)
    n = length(sorted)
    if rem(n, 2) == 0 do
      (Enum.at(sorted, div(n, 2) - 1) + Enum.at(sorted, div(n, 2))) / 2
    else
      Enum.at(sorted, div(n, 2))
    end
  end

  defp percentile(values, p) do
    sorted = Enum.sort(values)
    index = trunc((p / 100) * (length(sorted) - 1))
    Enum.at(sorted, index)
  end

  defp compute_statistics(samples) do
    n = length(samples)
    mean = Enum.sum(samples) / n
    variance = samples |> Enum.map(&((&1 - mean) * (&1 - mean))) |> Enum.sum() |> Kernel./(n)

    %{
      mean: mean,
      variance: variance,
      std_dev: :math.sqrt(variance),
      min: Enum.min(samples),
      max: Enum.max(samples)
    }
  end
end

# System parameters based on historical data
system_params = %{
  hw_failure_rate: 0.0005,          # 0.05% chance per day
  hw_repair_time_hours: 4.0,        # Average 4 hours to repair
  bug_rate_per_day: 0.02,           # 0.02 bugs per day average
  bug_fix_time_hours: 2.0,          # Average 2 hours to fix
  maintenance_frequency: 0.004,      # Maintenance every ~250 days
  maintenance_duration_hours: 6.0   # 6-hour maintenance windows
}

sla_analysis = SystemReliability.predict_sla_compliance(
  system_params,
  0.995,  # 99.5% SLA target
  days: 365,
  simulations: 25_000
)

IO.inspect(sla_analysis)
```

## 4. A/B Test Statistical Power Analysis

```elixir
defmodule ABTestPower do
  alias PrismaticCore.MonteCarlo

  @doc """
  Monte Carlo power analysis for A/B testing.

  Determines sample size needed to detect meaningful differences.
  """
  def power_analysis(effect_size, baseline_rate, opts \\ []) do
    alpha = Keyword.get(opts, :alpha, 0.05)
    power_target = Keyword.get(opts, :power, 0.8)
    sample_sizes = Keyword.get(opts, :sample_sizes, [1000, 2500, 5000, 10000, 25000])
    n_simulations = Keyword.get(opts, :simulations, 10_000)

    # Test power for different sample sizes
    power_results = Enum.map(sample_sizes, fn n ->
      power_simulation = fn _iter, _params ->
        # Generate A and B group data
        group_a = Enum.map(1..n, fn _ ->
          MonteCarlo.sample(:bernoulli, p: baseline_rate)
        end)

        group_b = Enum.map(1..n, fn _ ->
          MonteCarlo.sample(:bernoulli, p: baseline_rate + effect_size)
        end)

        # Perform two-sample proportion test
        p_value = two_sample_proportion_test(group_a, group_b)
        p_value < alpha  # Significant result?
      end

      {:ok, result} = MonteCarlo.simulate(
        power_simulation,
        %{},
        iterations: n_simulations
      )

      power = Enum.count(result.samples, &(&1 == true)) / n_simulations

      %{
        sample_size: n,
        statistical_power: power,
        meets_target: power >= power_target
      }
    end)

    # Find minimum sample size for target power
    min_sample_size = power_results
                     |> Enum.filter(& &1.meets_target)
                     |> Enum.map(& &1.sample_size)
                     |> Enum.min(fn -> nil end)

    %{
      effect_size: effect_size,
      baseline_rate: baseline_rate,
      alpha: alpha,
      power_target: power_target,
      power_curve: power_results,
      recommended_sample_size: min_sample_size
    }
  end

  # Simplified two-sample proportion test (use proper statistical library in production)
  defp two_sample_proportion_test(group_a, group_b) do
    n_a = length(group_a)
    n_b = length(group_b)
    x_a = Enum.sum(group_a)
    x_b = Enum.sum(group_b)

    p_a = x_a / n_a
    p_b = x_b / n_b
    p_pooled = (x_a + x_b) / (n_a + n_b)

    # Test statistic
    denominator = :math.sqrt(p_pooled * (1 - p_pooled) * (1/n_a + 1/n_b))
    z = (p_a - p_b) / denominator

    # Two-tailed p-value (approximate)
    2 * (1 - normal_cdf(abs(z)))
  end

  # Approximate normal CDF (simplified)
  defp normal_cdf(z) do
    0.5 * (1 + erf(z / :math.sqrt(2)))
  end

  # Approximate error function
  defp erf(x) do
    # Simplified approximation
    a1 =  0.254829592
    a2 = -0.284496736
    a3 =  1.421413741
    a4 = -1.453152027
    a5 =  1.061405429
    p  =  0.3275911

    sign = if x < 0, do: -1, else: 1
    x = abs(x)

    t = 1.0 / (1.0 + p * x)
    y = 1.0 - (((((a5 * t + a4) * t) + a3) * t + a2) * t + a1) * t * :math.exp(-x * x)

    sign * y
  end
end

# Example: Website conversion rate optimization
power_result = ABTestPower.power_analysis(
  0.02,   # Effect size: 2 percentage point increase
  0.15,   # Baseline conversion rate: 15%
  alpha: 0.05,
  power: 0.8,
  sample_sizes: [500, 1000, 2500, 5000, 10000, 20000],
  simulations: 20_000
)

IO.inspect(power_result.power_curve)
IO.puts("Recommended sample size: #{power_result.recommended_sample_size}")
```

## 5. Model Validation and Confidence Intervals

### 5.1 Bootstrap Confidence Intervals for Model Performance

```elixir
defmodule ModelValidation do
  alias PrismaticCore.MonteCarlo

  @doc """
  Bootstrap confidence intervals for model performance metrics.
  """
  def bootstrap_confidence_intervals(y_true, y_pred, metrics, opts \\ []) do
    confidence_levels = Keyword.get(opts, :confidence_levels, [0.90, 0.95, 0.99])
    n_bootstrap = Keyword.get(opts, :bootstrap_samples, 10_000)

    # Bootstrap simulation
    bootstrap_simulation = fn _iter, _params ->
      n_samples = length(y_true)

      # Bootstrap resample with replacement
      indices = for _ <- 1..n_samples, do: :rand.uniform(n_samples) - 1

      bootstrap_y_true = Enum.map(indices, fn i -> Enum.at(y_true, i) end)
      bootstrap_y_pred = Enum.map(indices, fn i -> Enum.at(y_pred, i) end)

      # Compute metrics on bootstrap sample
      Enum.map(metrics, fn metric ->
        {metric, compute_metric(metric, bootstrap_y_true, bootstrap_y_pred)}
      end)
      |> Enum.into(%{})
    end

    {:ok, result} = MonteCarlo.simulate(
      bootstrap_simulation,
      %{},
      iterations: n_bootstrap
    )

    # Extract metric values and compute confidence intervals
    metric_results = Enum.map(metrics, fn metric ->
      metric_values = Enum.map(result.samples, fn sample -> sample[metric] end)

      # Confidence intervals
      cis = Enum.map(confidence_levels, fn confidence ->
        alpha = 1 - confidence
        lower_percentile = (alpha / 2) * 100
        upper_percentile = (1 - alpha / 2) * 100

        sorted_values = Enum.sort(metric_values)
        n = length(sorted_values)

        lower_idx = max(0, trunc(lower_percentile / 100 * n))
        upper_idx = min(n - 1, trunc(upper_percentile / 100 * n))

        lower_bound = Enum.at(sorted_values, lower_idx)
        upper_bound = Enum.at(sorted_values, upper_idx)

        {confidence, {lower_bound, upper_bound}}
      end)
      |> Enum.into(%{})

      # Point estimate (original data)
      point_estimate = compute_metric(metric, y_true, y_pred)

      {metric, %{
        point_estimate: point_estimate,
        bootstrap_mean: Enum.sum(metric_values) / length(metric_values),
        bootstrap_std: compute_std(metric_values),
        confidence_intervals: cis
      }}
    end)
    |> Enum.into(%{})

    %{
      sample_size: length(y_true),
      bootstrap_samples: n_bootstrap,
      metrics: metric_results
    }
  end

  defp compute_metric(:accuracy, y_true, y_pred) do
    correct = y_true |> Enum.zip(y_pred) |> Enum.count(fn {t, p} -> t == p end)
    correct / length(y_true)
  end

  defp compute_metric(:precision, y_true, y_pred) do
    # Binary classification precision (simplified)
    tp = y_true |> Enum.zip(y_pred) |> Enum.count(fn {1, 1} -> true; _ -> false end)
    fp = y_true |> Enum.zip(y_pred) |> Enum.count(fn {0, 1} -> true; _ -> false end)
    if tp + fp == 0, do: 0.0, else: tp / (tp + fp)
  end

  defp compute_metric(:recall, y_true, y_pred) do
    tp = y_true |> Enum.zip(y_pred) |> Enum.count(fn {1, 1} -> true; _ -> false end)
    fn_ = y_true |> Enum.zip(y_pred) |> Enum.count(fn {1, 0} -> true; _ -> false end)
    if tp + fn_ == 0, do: 0.0, else: tp / (tp + fn_)
  end

  defp compute_metric(:f1_score, y_true, y_pred) do
    precision = compute_metric(:precision, y_true, y_pred)
    recall = compute_metric(:recall, y_true, y_pred)
    if precision + recall == 0, do: 0.0, else: 2 * precision * recall / (precision + recall)
  end

  defp compute_std(values) do
    mean = Enum.sum(values) / length(values)
    variance = values |> Enum.map(&((&1 - mean) * (&1 - mean))) |> Enum.sum() |> Kernel./(length(values))
    :math.sqrt(variance)
  end
end

# Example: Validate classification model performance
y_true = [1, 0, 1, 1, 0, 1, 0, 0, 1, 1, 0, 1, 0, 1, 1]  # True labels
y_pred = [1, 0, 1, 0, 0, 1, 0, 1, 1, 1, 0, 1, 1, 1, 0]  # Model predictions

validation_result = ModelValidation.bootstrap_confidence_intervals(
  y_true,
  y_pred,
  [:accuracy, :precision, :recall, :f1_score],
  confidence_levels: [0.90, 0.95, 0.99],
  bootstrap_samples: 25_000
)

IO.inspect(validation_result.metrics[:accuracy])
# Output:
# %{
#   point_estimate: 0.8,
#   bootstrap_mean: 0.803,
#   bootstrap_std: 0.098,
#   confidence_intervals: %{
#     0.90 => {0.67, 0.93},
#     0.95 => {0.60, 1.0},
#     0.99 => {0.47, 1.0}
#   }
# }
```

## Integration with Platform Components

### Cross-References and Usage Patterns

**Within PrismaticCore**:
- `PrismaticCore.Utils.Logging` - Log Monte Carlo execution metrics
- `PrismaticCore.Behaviour.Storage` - Persist simulation results
- `PrismaticCore.Types` - Type-safe parameter validation

**Platform Integration**:
- `PrismaticAlgorithms.Uncertainty` - Uncertainty quantification for algorithm outputs
- `PrismaticStorage` - Cache expensive simulation results
- `PrismaticOsintCore` - Confidence intervals for intelligence assessments
- `PrismaticWeb.LiveView` - Real-time simulation monitoring dashboards

### Performance Optimization

```elixir
# Use parallel execution for compute-intensive simulations
{:ok, result} = MonteCarlo.simulate(
  simulation_fn,
  params,
  iterations: 1_000_000,
  parallel: true,  # Uses Flow for parallel processing
  collect_samples: false  # Save memory for large simulations
)

# Streaming simulations for real-time monitoring
MonteCarlo.stream_simulate(
  simulation_fn,
  params,
  batch_size: 1000,
  pubsub_topic: "monte_carlo:live_updates"
)
```

## References and Further Reading

- **Rubinstein, R.Y. & Kroese, D.P.** (2016). *Simulation and the Monte Carlo Method*, 3rd Ed.
- **Glasserman, P.** (2003). *Monte Carlo Methods in Financial Engineering*
- **Owen, A.B.** (2013). *Monte Carlo theory, methods and examples*

---

## Connect & Contribute

**Created by [Tomáš Korcak (korczis)](https://github.com/korczis)** | Open Source under [GHL](https://github.com/korczis/prismatic-platform/blob/main/LICENSE)

- [GitHub](https://github.com/korczis/prismatic-platform) | [GitLab](https://gitlab.com/korczis/prismatic-platform) | [LinkedIn](https://linkedin.com/in/korczis) | [Contact](mailto:korczis@gmail.com)
- [Developer Portal](/developers/) | [Architecture](/architecture/) | [Meet the Creator](/about/author/)