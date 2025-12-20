defmodule PrismaticCore.MonteCarlo.DSL do
  @moduledoc """
  # Monte Carlo Domain-Specific Language

  An elegant, expressive DSL for Monte Carlo simulations providing natural
  syntax for distribution sampling, statistical testing, simulation workflows,
  parameter validation, benchmarking, and data pipelines.

  ## Overview

  This DSL transforms verbose Monte Carlo code into concise, readable expressions:

  ```elixir
  use PrismaticCore.MonteCarlo.DSL

  # Distribution sampling with natural syntax
  sample normal(mean: 100, std: 15), count: 1000
  sample beta(alpha: 2, beta: 5) |> take(500)

  # Statistical hypothesis testing
  test samples do
    hypothesis one_sample_t(mu: 100)
    confidence 0.95
    effect_size :cohens_d
  end

  # Simulation workflows
  simulation "portfolio_risk" do
    parameters initial: 1_000_000, return: 0.08, vol: 0.2

    run fn _iter, params ->
      market_return = sample normal(mean: params.return, std: params.vol)
      params.initial * (1 + market_return)
    end

    analyze do
      statistics [:mean, :var, :percentiles]
      risk_metrics [:var_95, :cvar_95]
      bootstrap iterations: 1000
    end
  end

  # Parameter validation
  validate params do
    ensure mean >= 0
    ensure std > 0, message: "Standard deviation must be positive"
    ensure alpha > 0 and beta > 0
  end
  ```

  ## Components

  - `PrismaticCore.MonteCarlo.DSL.Sampling` - Distribution sampling macros
  - `PrismaticCore.MonteCarlo.DSL.Testing` - Statistical hypothesis testing
  - `PrismaticCore.MonteCarlo.DSL.Simulation` - Simulation workflow DSL
  - `PrismaticCore.MonteCarlo.DSL.Validation` - Parameter validation
  - `PrismaticCore.MonteCarlo.DSL.Benchmark` - Performance benchmarking
  - `PrismaticCore.MonteCarlo.DSL.Pipeline` - Data transformation pipelines

  ## Architecture

  ```
  ┌──────────────────────────────────────────────────────────────────────────┐
  │                        Monte Carlo DSL                                    │
  │  ┌──────────────┐ ┌──────────────┐ ┌──────────────┐ ┌──────────────────┐ │
  │  │   Sampling   │ │   Testing    │ │  Simulation  │ │   Validation     │ │
  │  │  - normal    │ │  - t-test    │ │  - workflow  │ │  - constraints   │ │
  │  │  - beta      │ │  - chi-sq    │ │  - analyze   │ │  - bounds        │ │
  │  │  - uniform   │ │  - anova     │ │  - bootstrap │ │  - types         │ │
  │  └──────────────┘ └──────────────┘ └──────────────┘ └──────────────────┘ │
  │  ┌──────────────┐ ┌──────────────────────────────────────────────────┐   │
  │  │  Benchmark   │ │                   Pipeline                        │   │
  │  │  - timing    │ │  - transform -> filter -> aggregate -> collect   │   │
  │  │  - memory    │ │                                                   │   │
  │  └──────────────┘ └──────────────────────────────────────────────────┘   │
  └──────────────────────────────────────────────────────────────────────────┘
                                      ▲
                                      │
                           ┌──────────┴──────────┐
                           │ PrismaticCore.      │
                           │ MonteCarlo          │
                           │ (Core Engine)       │
                           └─────────────────────┘
  ```

  ## AIAD Integration

  This DSL is fully integrated with AIAD agents for:
  - Automated simulation generation from specifications
  - Risk assessment pipeline automation
  - Statistical validation workflows
  """

  @doc """
  Imports all DSL macros and functions for Monte Carlo operations.

  ## Usage

      use PrismaticCore.MonteCarlo.DSL

  This imports:
  - Sampling macros: `sample/2`, `normal/1`, `beta/1`, `uniform/1`, etc.
  - Testing macros: `test/2`, `hypothesis/1`, `confidence/1`
  - Simulation macros: `simulation/2`, `parameters/1`, `run/1`, `analyze/1`
  - Validation macros: `validate/2`, `ensure/1`
  - Benchmark macros: `benchmark/2`, `measure/1`
  - Pipeline macros: `pipeline/2`, `transform/1`, `filter/1`, `aggregate/1`
  """
  defmacro __using__(_opts) do
    quote do
      import PrismaticCore.MonteCarlo.DSL.Sampling
      import PrismaticCore.MonteCarlo.DSL.Testing
      import PrismaticCore.MonteCarlo.DSL.Simulation
      import PrismaticCore.MonteCarlo.DSL.Validation
      import PrismaticCore.MonteCarlo.DSL.Benchmark
      import PrismaticCore.MonteCarlo.DSL.Pipeline

      alias PrismaticCore.MonteCarlo
      alias PrismaticCore.MonteCarlo.DSL
    end
  end
end
