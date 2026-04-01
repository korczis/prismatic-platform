defmodule PrismaticIntelligence.Decision.Strategy do
  @moduledoc """
  Behaviour for pluggable decision-making strategies.

  Each strategy implements a different approach to evaluating competing
  hypotheses and selecting an outcome. All strategies must produce
  deterministic, reproducible results given the same inputs.

  ## Built-in Strategies

  - `PrismaticIntelligence.Decision.Strategies.Bayesian` - Bayesian evidence weighting
  - `PrismaticIntelligence.Decision.Strategies.CompetingHypotheses` - Analysis of Competing Hypotheses (ACH)
  - `PrismaticIntelligence.Decision.Strategies.MonteCarlo` - Simulation-based confidence estimation

  ## Implementing a Custom Strategy

      defmodule MyStrategy do
        @behaviour PrismaticIntelligence.Decision.Strategy

        @impl true
        def name, do: :my_strategy

        @impl true
        def evaluate(hypotheses, evidence, opts) do
          # Custom evaluation logic
          selected = hd(hypotheses)
          {:ok, selected, 0.75, [%{step: 0, note: "selected first"}]}
        end

        @impl true
        def supports_context?(_context), do: true
      end

  """

  alias PrismaticIntelligence.Types.Hypothesis

  @type evidence :: [Hypothesis.evidence_item()]
  @type trace :: [map()]

  @doc """
  Returns the unique name of this strategy.
  """
  @callback name() :: atom()

  @doc """
  Evaluates competing hypotheses against evidence and selects one.

  Returns `{:ok, selected_hypothesis, confidence, reasoning_trace}` or
  `{:error, reason}`.

  The evaluation must be:
  - Deterministic given the same inputs (with fixed seed for stochastic methods)
  - Traceable via the returned reasoning trace
  - Bounded in execution time
  """
  @callback evaluate([Hypothesis.t()], evidence(), keyword()) ::
              {:ok, Hypothesis.t(), float(), trace()} | {:error, term()}

  @doc """
  Returns whether this strategy is appropriate for the given context.

  Strategies may decline contexts they're not suited for (e.g., Monte Carlo
  might not be appropriate for simple binary decisions).
  """
  @callback supports_context?(map()) :: boolean()
end
