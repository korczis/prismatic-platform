# monte_carlo/dsl/ - Domain-Specific Language

Expressive DSL for defining Monte Carlo simulations, sampling strategies, and statistical tests without boilerplate.

## Modules

| Module | Purpose |
|--------|---------|
| `simulation.ex` | Workflow DSL: `simulation "name" do ... end` blocks with `parameters`, `run`, `analyze`, `on_complete` |
| `sampling.ex` | Sampling strategy DSL: stratified, importance, MCMC chain definitions |
| `testing.ex` | Statistical testing DSL: hypothesis tests, power analysis, significance checks |

## Simulation Workflow DSL

```elixir
import PrismaticCore.MonteCarlo.DSL.Simulation

result = simulation "portfolio_risk" do
  parameters initial: 1_000_000, annual_return: 0.08, volatility: 0.2

  setup do
    %{trading_days: 252}
  end

  run fn iteration, params ->
    daily_return = sample normal(mean: params.annual_return / 252,
                                std: params.volatility / :math.sqrt(252))
    params.initial * (1 + daily_return)
  end

  analyze do
    statistics [:mean, :std, :var, :percentiles]
    risk_metrics [:var_95, :var_99, :cvar_95, :cvar_99]
    bootstrap iterations: 1000, confidence: 0.95
    convergence_check threshold: 0.01
  end
end
```

## Design

The DSL compiles to standard Monte Carlo engine calls at macro expansion time, so there is zero runtime overhead compared to direct API usage.
