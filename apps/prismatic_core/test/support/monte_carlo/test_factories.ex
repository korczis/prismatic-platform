defmodule PrismaticCore.MonteCarlo.TestFactories do
  @moduledoc """
  Test data factories for Monte Carlo testing scenarios.

  Provides factory functions for creating complex test scenarios,
  simulation configurations, and expected result structures.

  ## Usage

  ```elixir
  import PrismaticCore.MonteCarlo.TestFactories

  test "portfolio simulation" do
    config = portfolio_scenario(:conservative)
    {:ok, result} = MonteCarlo.simulate(config.sim_fn, config.params, config.opts)
    assert result.statistics.mean > config.expected_min
  end
  ```
  """

  alias PrismaticCore.MonteCarlo

  # ===========================================================================
  # Simulation Function Factories
  # ===========================================================================

  @doc "Creates a simple deterministic simulation function"
  def deterministic_sim_fn(value) do
    fn _iter, _params -> value end
  end

  @doc "Creates a simulation function that returns the iteration number"
  def identity_sim_fn do
    fn iter, _params -> iter end
  end

  @doc "Creates a simulation function with specified distribution"
  def distribution_sim_fn(distribution, dist_params \\ []) do
    fn _iter, _params ->
      MonteCarlo.sample(distribution, dist_params)
    end
  end

  @doc "Creates a parameterized simulation function"
  def parameterized_sim_fn(distribution, param_key, dist_opts \\ []) do
    fn _iter, params ->
      value = Map.get(params, param_key, 1.0)
      base_sample = MonteCarlo.sample(distribution, dist_opts)
      base_sample * value
    end
  end

  @doc "Creates a portfolio return simulation function"
  def portfolio_sim_fn do
    fn _iter, params ->
      stock_return = MonteCarlo.sample(:normal,
        mean: Map.get(params, :stock_return, 0.08),
        std: Map.get(params, :stock_vol, 0.20)
      )
      bond_return = MonteCarlo.sample(:normal,
        mean: Map.get(params, :bond_return, 0.04),
        std: Map.get(params, :bond_vol, 0.05)
      )

      stock_weight = Map.get(params, :stock_weight, 0.6)
      bond_weight = Map.get(params, :bond_weight, 0.4)
      initial = Map.get(params, :initial_value, 100_000)

      portfolio_return = stock_weight * stock_return + bond_weight * bond_return
      initial * (1 + portfolio_return)
    end
  end

  @doc "Creates a risk assessment simulation function"
  def risk_sim_fn do
    fn _iter, params ->
      market_risk = MonteCarlo.sample(:normal,
        mean: 0,
        std: Map.get(params, :market_vol, 0.15)
      )
      credit_risk = MonteCarlo.sample(:beta, alpha: 2, beta: 8)
      op_risk = MonteCarlo.sample(:exponential, lambda: 10)

      market_exposure = Map.get(params, :market_exposure, 1_000_000)
      credit_exposure = Map.get(params, :credit_exposure, 500_000)
      op_exposure = Map.get(params, :op_exposure, 100_000)

      abs(market_risk) * market_exposure +
      credit_risk * credit_exposure +
      op_risk * op_exposure
    end
  end

  @doc "Creates a multi-factor simulation function"
  def multi_factor_sim_fn(factors) do
    fn _iter, params ->
      Enum.reduce(factors, 0, fn {factor_name, {dist, dist_params, weight}}, acc ->
        factor_value = MonteCarlo.sample(dist, dist_params)
        factor_exposure = Map.get(params, factor_name, 1.0)
        acc + factor_value * factor_exposure * weight
      end)
    end
  end

  # ===========================================================================
  # Scenario Factories
  # ===========================================================================

  @doc "Creates a portfolio simulation scenario"
  def portfolio_scenario(risk_profile \\ :moderate) do
    base = %{
      sim_fn: portfolio_sim_fn(),
      opts: [iterations: 5000],
      params: %{},
      expected_min: 0,
      expected_max: 0
    }

    case risk_profile do
      :conservative ->
        %{base |
          params: %{
            stock_weight: 0.3,
            bond_weight: 0.7,
            stock_return: 0.06,
            stock_vol: 0.15,
            bond_return: 0.03,
            bond_vol: 0.04,
            initial_value: 100_000
          },
          expected_min: 95_000,
          expected_max: 115_000
        }

      :moderate ->
        %{base |
          params: %{
            stock_weight: 0.6,
            bond_weight: 0.4,
            stock_return: 0.08,
            stock_vol: 0.20,
            bond_return: 0.04,
            bond_vol: 0.05,
            initial_value: 100_000
          },
          expected_min: 90_000,
          expected_max: 130_000
        }

      :aggressive ->
        %{base |
          params: %{
            stock_weight: 0.9,
            bond_weight: 0.1,
            stock_return: 0.10,
            stock_vol: 0.25,
            bond_return: 0.04,
            bond_vol: 0.05,
            initial_value: 100_000
          },
          expected_min: 85_000,
          expected_max: 145_000
        }
    end
  end

  @doc "Creates a risk assessment scenario"
  def risk_scenario(severity \\ :medium) do
    base = %{
      sim_fn: risk_sim_fn(),
      opts: [iterations: 10_000],
      params: %{}
    }

    case severity do
      :low ->
        %{base |
          params: %{
            market_vol: 0.10,
            market_exposure: 500_000,
            credit_exposure: 200_000,
            op_exposure: 50_000
          }
        }

      :medium ->
        %{base |
          params: %{
            market_vol: 0.15,
            market_exposure: 1_000_000,
            credit_exposure: 500_000,
            op_exposure: 100_000
          }
        }

      :high ->
        %{base |
          params: %{
            market_vol: 0.25,
            market_exposure: 2_000_000,
            credit_exposure: 1_000_000,
            op_exposure: 200_000
          }
        }
    end
  end

  @doc "Creates a sensitivity analysis scenario"
  def sensitivity_scenario(param_key, base_value, range) do
    {min_val, max_val, steps} = range

    %{
      sim_fn: parameterized_sim_fn(:normal, param_key, mean: 100, std: 10),
      base_params: %{param_key => base_value},
      param_key: param_key,
      test_values: for i <- 0..steps do
        min_val + (max_val - min_val) * (i / steps)
      end,
      opts: [iterations: 1000]
    }
  end

  # ===========================================================================
  # Result Structure Factories
  # ===========================================================================

  @doc "Creates an expected statistics structure"
  def expected_statistics(opts \\ []) do
    %{
      mean: Keyword.get(opts, :mean, 0.0),
      variance: Keyword.get(opts, :variance, 1.0),
      std_dev: Keyword.get(opts, :std_dev, 1.0),
      min: Keyword.get(opts, :min, -3.0),
      max: Keyword.get(opts, :max, 3.0),
      median: Keyword.get(opts, :median, 0.0),
      percentiles: Keyword.get(opts, :percentiles, %{
        5 => -1.645,
        10 => -1.282,
        25 => -0.674,
        50 => 0.0,
        75 => 0.674,
        90 => 1.282,
        95 => 1.645,
        99 => 2.326
      }),
      confidence_interval_95: Keyword.get(opts, :ci_95, {-0.1, 0.1}),
      confidence_interval_99: Keyword.get(opts, :ci_99, {-0.15, 0.15}),
      skewness: Keyword.get(opts, :skewness, 0.0),
      kurtosis: Keyword.get(opts, :kurtosis, 0.0)
    }
  end

  @doc "Creates an expected simulation result structure"
  def expected_simulation_result(opts \\ []) do
    %{
      iterations: Keyword.get(opts, :iterations, 10_000),
      samples: Keyword.get(opts, :samples, []),
      statistics: expected_statistics(Keyword.get(opts, :statistics, [])),
      converged: Keyword.get(opts, :converged, false),
      execution_time_ms: Keyword.get(opts, :execution_time_ms, 100),
      metadata: Keyword.get(opts, :metadata, %{})
    }
  end

  # ===========================================================================
  # MENDEL Integration Factories
  # ===========================================================================

  @doc "Creates a MENDEL evolution scenario"
  def mendel_scenario(optimization_goal \\ :maximize_return) do
    base_sim_fn = fn _iter, params ->
      target = Map.get(params, :target, 50)
      MonteCarlo.sample(:normal, mean: target, std: 5)
    end

    case optimization_goal do
      :maximize_return ->
        %{
          base_params: %{target: 30},
          fitness_fn: fn _params, result -> result.statistics.mean end,
          sim_fn: base_sim_fn,
          opts: [
            generations: 10,
            population_size: 20,
            mc_iterations: 100,
            param_bounds: %{target: {0, 100}}
          ],
          expected_direction: :increase
        }

      :minimize_variance ->
        %{
          base_params: %{spread: 20},
          fitness_fn: fn _params, result -> -result.statistics.variance end,
          sim_fn: fn _iter, params ->
            spread = Map.get(params, :spread, 20)
            MonteCarlo.sample(:normal, mean: 50, std: spread)
          end,
          opts: [
            generations: 10,
            population_size: 20,
            mc_iterations: 100,
            param_bounds: %{spread: {1, 50}}
          ],
          expected_direction: :decrease
        }

      :maximize_sharpe ->
        %{
          base_params: %{return: 0.08, volatility: 0.20, risk_free: 0.02},
          fitness_fn: fn params, result ->
            rf = params.risk_free
            (result.statistics.mean - rf) / max(result.statistics.std_dev, 0.0001)
          end,
          sim_fn: fn _iter, params ->
            MonteCarlo.sample(:normal,
              mean: params.return,
              std: params.volatility
            )
          end,
          opts: [
            generations: 15,
            population_size: 30,
            mc_iterations: 200,
            param_bounds: %{
              return: {0.01, 0.20},
              volatility: {0.05, 0.40}
            }
          ],
          expected_direction: :increase
        }
    end
  end

  # ===========================================================================
  # Mycelial Integration Factories
  # ===========================================================================

  @doc "Creates a Mycelial ensemble scenario"
  def mycelial_scenario(scenario_type \\ :standard) do
    case scenario_type do
      :standard ->
        %{
          sim_fn: distribution_sim_fn(:normal, mean: 100, std: 15),
          params: %{},
          opts: [
            nodes: 5,
            iterations_per_node: 1000,
            aggregation: :weighted_mean
          ]
        }

      :high_consensus ->
        %{
          sim_fn: deterministic_sim_fn(42),
          params: %{},
          opts: [
            nodes: 10,
            iterations_per_node: 500,
            aggregation: :consensus
          ],
          expected_consensus_confidence: 1.0
        }

      :distributed_risk ->
        %{
          sim_fn: risk_sim_fn(),
          params: %{
            market_vol: 0.20,
            market_exposure: 1_000_000
          },
          opts: [
            nodes: 8,
            iterations_per_node: 2000,
            aggregation: :median
          ]
        }
    end
  end

  @doc "Creates a pattern for propagation"
  def simulation_pattern(pattern_type \\ :financial) do
    case pattern_type do
      :financial ->
        %{
          id: "financial_risk_v1_#{:rand.uniform(10000)}",
          domain: "financial_risk",
          simulation_config: %{
            params: %{volatility: 0.15, return: 0.08},
            description: "Standard financial risk assessment"
          },
          success_metrics: %{
            accuracy: 0.95,
            convergence_rate: 0.98,
            sample_efficiency: 0.85
          }
        }

      :osint ->
        %{
          id: "osint_confidence_v1_#{:rand.uniform(10000)}",
          domain: "osint_analysis",
          simulation_config: %{
            params: %{confidence_prior: 0.7, data_quality: 0.8},
            description: "OSINT confidence estimation"
          },
          success_metrics: %{
            accuracy: 0.90,
            precision: 0.88,
            recall: 0.92
          }
        }

      :bayesian ->
        %{
          id: "bayesian_update_v1_#{:rand.uniform(10000)}",
          domain: "bayesian_inference",
          simulation_config: %{
            params: %{prior_alpha: 2, prior_beta: 5},
            description: "Bayesian posterior estimation"
          },
          success_metrics: %{
            accuracy: 0.92,
            calibration: 0.95
          }
        }
    end
  end

  # ===========================================================================
  # Societies Integration Factories
  # ===========================================================================

  @doc "Creates a Societies voting scenario"
  def societies_scenario(scenario_type \\ :investment_committee) do
    base_sim_fn = portfolio_sim_fn()

    case scenario_type do
      :investment_committee ->
        %{
          society_id: "investment-committee",
          sim_spec: %{
            simulation_fn: base_sim_fn,
            params: %{
              initial_value: 1_000_000,
              stock_weight: 0.6,
              bond_weight: 0.4
            }
          },
          opts: [
            voting: :weighted,
            quorum: 0.6,
            decision_threshold: 1_050_000,  # 5% return threshold
            agents: 5,
            iterations: 1000
          ]
        }

      :risk_board ->
        %{
          society_id: "risk-assessment-board",
          sim_spec: %{
            simulation_fn: risk_sim_fn(),
            params: %{
              market_vol: 0.20,
              market_exposure: 5_000_000
            }
          },
          opts: [
            voting: :unanimous,
            quorum: 0.8,
            agents: 3,
            iterations: 2000
          ]
        }

      :osint_team ->
        %{
          society_id: "osint-analysis-team",
          sim_spec: %{
            simulation_fn: distribution_sim_fn(:beta, alpha: 3, beta: 2),
            params: %{}
          },
          opts: [
            voting: :democratic,
            quorum: 0.5,
            decision_threshold: 0.7,  # 70% confidence threshold
            agents: 7,
            iterations: 500
          ]
        }
    end
  end

  # ===========================================================================
  # Streaming Factories
  # ===========================================================================

  @doc "Creates a streaming simulation configuration"
  def streaming_config(config_type \\ :standard) do
    case config_type do
      :standard ->
        %{
          sim_fn: distribution_sim_fn(:normal, mean: 100, std: 15),
          params: %{},
          opts: [
            batch_size: 100,
            interval_ms: 100,
            max_iterations: 1000,
            collect_all_samples: false
          ]
        }

      :high_frequency ->
        %{
          sim_fn: distribution_sim_fn(:uniform, min: 0, max: 100),
          params: %{},
          opts: [
            batch_size: 50,
            interval_ms: 20,
            max_iterations: 5000,
            collect_all_samples: false
          ]
        }

      :convergence_tracking ->
        %{
          sim_fn: distribution_sim_fn(:normal, mean: 50, std: 10),
          params: %{},
          opts: [
            batch_size: 200,
            interval_ms: 50,
            max_iterations: :infinity,
            convergence_threshold: 0.01,
            collect_all_samples: true
          ]
        }
    end
  end

  # ===========================================================================
  # Edge Case Factories
  # ===========================================================================

  @doc "Creates edge case test data"
  def edge_case(case_type) do
    case case_type do
      :empty_samples ->
        %{samples: [], expected_mean: 0.0}

      :single_sample ->
        %{samples: [42.0], expected_mean: 42.0, expected_variance: 0.0}

      :identical_samples ->
        %{samples: List.duplicate(100.0, 1000), expected_variance: 0.0}

      :extreme_values ->
        %{samples: [-1.0e10, 0, 1.0e10], expected_mean: 0.0}

      :all_zeros ->
        %{samples: List.duplicate(0.0, 100), expected_mean: 0.0}

      :alternating ->
        %{samples: Enum.flat_map(1..500, fn _ -> [0, 100] end), expected_mean: 50.0}

      :nan_infinity ->
        # Note: These would typically cause errors, used for error handling tests
        %{samples: [1.0, 2.0, 3.0], inject_values: [:nan, :infinity]}
    end
  end

  # ===========================================================================
  # Flow/GenStage Factories
  # ===========================================================================

  @doc "Creates Flow simulation configuration"
  def flow_config(config_type \\ :standard) do
    case config_type do
      :standard ->
        %{
          sim_fn: distribution_sim_fn(:uniform, min: 0, max: 100),
          params: %{},
          opts: [
            iterations: 5000,
            stages: System.schedulers_online(),
            max_demand: 500
          ]
        }

      :windowed ->
        %{
          sim_fn: distribution_sim_fn(:normal, mean: 50, std: 10),
          params: %{},
          opts: [
            iterations: 10_000,
            window_size: 1000,
            stages: 4
          ]
        }

      :sensitivity ->
        %{
          sim_fn: parameterized_sim_fn(:normal, :multiplier, mean: 100, std: 10),
          base_params: %{multiplier: 1.0},
          param_key: :multiplier,
          param_values: [0.5, 1.0, 1.5, 2.0, 2.5],
          opts: [iterations: 2000]
        }
    end
  end

  @doc "Creates GenStage pipeline configuration"
  def gen_stage_config(config_type \\ :standard) do
    case config_type do
      :standard ->
        %{
          sim_fn: distribution_sim_fn(:normal, mean: 100, std: 15),
          params: %{},
          opts: [
            iterations: 1000,
            batch_size: 100
          ]
        }

      :with_transform ->
        %{
          sim_fn: distribution_sim_fn(:uniform, min: 0, max: 10),
          transform_fn: fn x -> x * 10 end,
          params: %{},
          opts: [
            iterations: 500,
            batch_size: 50
          ]
        }

      :with_callback ->
        %{
          sim_fn: distribution_sim_fn(:exponential, lambda: 1),
          params: %{},
          opts: [
            iterations: 200,
            batch_size: 20
          ],
          callback: fn events, total ->
            IO.puts("Received #{length(events)} events, total: #{total}")
          end
        }
    end
  end
end
