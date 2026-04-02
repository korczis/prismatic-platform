defmodule PrismaticDd.Decision.Strategy do
  @moduledoc """
  Behaviour for domain-specific decision strategies.

  Each domain (DD, OSINT, CER, etc.) implements this behaviour to define
  how evidence is scored, how uncertainty modifies confidence, what
  verdict thresholds apply, and what expected outcomes look like.

  The Decision Pipeline calls these callbacks to produce domain-appropriate
  decisions without hardcoding domain logic.

  ## Implementing a Strategy

      defmodule MyApp.Decision.Strategies.OSINT do
        @behaviour PrismaticDd.Decision.Strategy

        @impl true
        def domain, do: "osint"

        @impl true
        def scoring_weights do
          %{
            source_reliability: 0.30,
            corroboration: 0.25,
            timeliness: 0.25,
            relevance: 0.20
          }
        end

        # ... implement remaining callbacks
      end

  """

  @type verdict :: :approve | :reject | :escalate | :risk | :monitor | :insufficient_evidence
  @type threshold_config :: %{
          approve_max_score: number(),
          reject_min_score: number(),
          escalate_min_contradiction: float(),
          min_confidence: float(),
          min_evidence_count: non_neg_integer()
        }

  @doc "Returns the domain identifier (e.g., \"dd\", \"osint\", \"cer\")."
  @callback domain() :: String.t()

  @doc "Returns scoring dimension weights (must sum to ~1.0)."
  @callback scoring_weights() :: %{atom() => float()}

  @doc "Returns verdict threshold configuration."
  @callback verdict_thresholds() :: threshold_config()

  @doc """
  Extracts scoring factors from evidence items for this domain.

  Returns a map of {dimension_name, score} pairs.
  """
  @callback extract_factors([map()]) :: %{atom() => float()}

  @doc """
  Domain-specific uncertainty modifiers.

  Returns additional uncertainty penalties or adjustments specific to this domain.
  """
  @callback uncertainty_modifiers([map()]) :: %{atom() => float()}

  @doc """
  Generates a default expected outcome based on the verdict and score.

  Called when persisting a decision to attach an explicit expectation.
  """
  @callback default_expected_outcome(verdict(), float(), float()) :: map()

  @doc """
  Returns the scoring engine version identifier for audit trail.
  """
  @callback scoring_version() :: String.t()

  @doc """
  Optional: determines the verdict from score, confidence, and uncertainty.

  Default implementation uses threshold_config. Override for complex logic.
  """
  @callback determine_verdict(float(), float(), float(), threshold_config()) :: verdict()

  @optional_callbacks [determine_verdict: 4]
end
