defmodule PrismaticOverride do
  @moduledoc """
  # Prismatic Override - Moral Disengagement Detection Layer

  Detection and analysis framework for moral disengagement patterns,
  rationalization mechanisms, and guilt displacement strategies.

  ## CRITICAL ETHICAL STANCE

  This module exists to **DETECT** and **EXPOSE** moral disengagement patterns.
  It does **NOT**:
  - Generate rationalizations
  - Provide psychological comfort for questionable decisions
  - Offer justifications for harmful actions
  - Create excuses or alibis

  It **DOES**:
  - Detect patterns of moral disengagement in decision-making
  - Analyze rationalization structures to expose their flaws
  - Trace guilt displacement mechanisms to their origins
  - Measure moral drift over time to catch gradual erosion
  - Audit decisions for override patterns that bypass ethics

  ## Research Foundation

  Based on Albert Bandura's theory of moral disengagement, which identifies
  eight mechanisms through which people deactivate moral self-regulation:

  1. **Moral Justification** - Portraying harmful conduct as serving worthy purposes
  2. **Euphemistic Labeling** - Using sanitized language to mask harmful actions
  3. **Advantageous Comparison** - Comparing actions to worse alternatives
  4. **Displacement of Responsibility** - Attributing decisions to authorities
  5. **Diffusion of Responsibility** - Spreading blame across groups
  6. **Distortion of Consequences** - Minimizing or ignoring harmful outcomes
  7. **Dehumanization** - Stripping victims of human qualities
  8. **Attribution of Blame** - Holding victims responsible for their treatment

  ## Integration with Prismatic Ecosystem

  - `PrismaticEvil` - Dark epistemic pattern correlation
  - `PrismaticDark` - Threat intelligence on manipulation
  - `PrismaticDeduction` - Logical analysis of rationalization chains
  - `PrismaticBlackboard` - Shared state for multi-agent detection
  - `PrismaticAudit` - Decision trail analysis
  - `PrismaticTraits` - Behavioral trait modeling

  ## Example Usage

      # Detect moral disengagement in a decision
      {:ok, detection} = PrismaticOverride.detect_disengagement(decision_context)

      # Analyze a rationalization chain
      {:ok, analysis} = PrismaticOverride.analyze_rationalization(justification_text)

      # Trace guilt displacement patterns
      {:ok, trace} = PrismaticOverride.trace_guilt_displacement(blame_structure)

      # Measure moral drift between two time points
      {:ok, drift} = PrismaticOverride.measure_moral_drift(baseline, current)

      # Audit historical decisions for override patterns
      {:ok, audit} = PrismaticOverride.audit_decision_history(decisions)

  """

  alias PrismaticOverride.{
    DisengagementDetector,
    RationalizationAnalyzer,
    GuiltTracer,
    MoralDrift,
    DecisionAuditor,
    Ethics
  }

  @version "0.1.0"

  # Type definitions

  @type disengagement_result :: %{
          detected: boolean(),
          mechanisms: [mechanism()],
          severity: severity_level(),
          confidence: float(),
          recommendations: [String.t()]
        }

  @type mechanism :: %{
          type: mechanism_type(),
          evidence: [evidence()],
          confidence: float(),
          description: String.t()
        }

  @type mechanism_type ::
          :moral_justification
          | :euphemistic_labeling
          | :advantageous_comparison
          | :displacement_of_responsibility
          | :diffusion_of_responsibility
          | :distortion_of_consequences
          | :dehumanization
          | :attribution_of_blame

  @type evidence :: %{
          source: String.t(),
          content: String.t(),
          weight: float(),
          timestamp: DateTime.t()
        }

  @type severity_level :: :none | :low | :moderate | :high | :critical

  @type rationalization_analysis :: %{
          structure: String.t(),
          logical_flaws: [String.t()],
          psychological_mechanisms: [atom()],
          exposure_points: [String.t()]
        }

  @type drift_measurement :: %{
          baseline_values: map(),
          current_values: map(),
          drift_vector: map(),
          drift_magnitude: float(),
          trajectory: :stable | :degrading | :improving,
          slippery_slope_detected: boolean()
        }

  @type decision_audit :: %{
          decision_id: String.t(),
          override_events: [override_event()],
          pattern_matches: [pattern_match()],
          risk_assessment: severity_level()
        }

  @type override_event :: %{
          timestamp: DateTime.t(),
          mechanism: mechanism_type(),
          context: map()
        }

  @type pattern_match :: %{
          pattern: atom(),
          confidence: float(),
          evidence: [evidence()]
        }

  # Public API

  @doc """
  Detects moral disengagement patterns in a decision context.

  Analyzes the provided context for Bandura's eight mechanisms of moral
  disengagement and returns a comprehensive detection result.

  ## Parameters
  - `context` - Decision context map containing:
    - `:decision` - The decision being analyzed
    - `:justification` - Stated reasons for the decision
    - `:actors` - Involved parties
    - `:affected` - Those affected by the decision
    - `:history` - Historical context (optional)

  ## Options
  - `:depth` - Analysis depth (`:surface`, `:standard`, `:deep`)
  - `:mechanisms` - Specific mechanisms to check (default: all)

  ## Returns
  - `{:ok, disengagement_result()}` - Detection results
  - `{:error, term()}` - Error details

  ## Example

      context = %{
        decision: "Reduce quality control to meet deadline",
        justification: "Everyone does it, and the risks are minimal",
        actors: ["management", "qa_team"],
        affected: ["customers", "users"]
      }

      {:ok, result} = PrismaticOverride.detect_disengagement(context)
      # => %{detected: true, mechanisms: [...], severity: :moderate, ...}

  """
  @spec detect_disengagement(map(), keyword()) ::
          {:ok, disengagement_result()} | {:error, term()}
  def detect_disengagement(context, opts \\ []) do
    with :ok <- Ethics.validate_detection_only_mode(),
         {:ok, validated_context} <- validate_context(context),
         {:ok, detection} <- DisengagementDetector.detect(validated_context, opts) do
      {:ok, detection}
    end
  end

  @doc """
  Analyzes rationalization structures to expose logical and psychological flaws.

  This function EXPOSES rationalizations, it does NOT generate them.
  The analysis identifies the structural weaknesses in justification chains.

  ## Parameters
  - `content` - Text or structured content containing rationalization
  - `opts` - Analysis options

  ## Returns
  Analysis exposing the rationalization structure and its flaws.

  ## Example

      text = "We had to do it because everyone else was doing it,
              and besides, the victims brought it on themselves."

      {:ok, analysis} = PrismaticOverride.analyze_rationalization(text)
      # => %{
      #      structure: "chain",
      #      logical_flaws: ["appeal to popularity", "victim blaming"],
      #      psychological_mechanisms: [:advantageous_comparison, :attribution_of_blame],
      #      exposure_points: [...]
      #    }

  """
  @spec analyze_rationalization(String.t() | map(), keyword()) ::
          {:ok, rationalization_analysis()} | {:error, term()}
  def analyze_rationalization(content, opts \\ []) do
    with :ok <- Ethics.validate_detection_only_mode(),
         {:ok, analysis} <- RationalizationAnalyzer.analyze(content, opts) do
      {:ok, analysis}
    end
  end

  @doc """
  Traces guilt displacement mechanisms to expose their patterns.

  Identifies how guilt and responsibility are being shifted, deflected,
  or diffused to enable harmful actions.

  ## Parameters
  - `structure` - Blame/responsibility structure to analyze
  - `opts` - Tracing options

  ## Returns
  Trace showing guilt displacement patterns and their origins.

  """
  @spec trace_guilt_displacement(map(), keyword()) :: {:ok, map()} | {:error, term()}
  def trace_guilt_displacement(structure, opts \\ []) do
    with :ok <- Ethics.validate_detection_only_mode(),
         {:ok, trace} <- GuiltTracer.trace(structure, opts) do
      {:ok, trace}
    end
  end

  @doc """
  Audits a history of decisions for moral override patterns.

  Analyzes historical decisions to identify patterns where moral
  considerations were bypassed or overridden.

  ## Parameters
  - `decisions` - List of decision records to audit
  - `opts` - Audit options

  ## Returns
  Audit results with identified override events and patterns.

  """
  @spec audit_decision_history(list(map()), keyword()) ::
          {:ok, [decision_audit()]} | {:error, term()}
  def audit_decision_history(decisions, opts \\ []) when is_list(decisions) do
    with :ok <- Ethics.validate_detection_only_mode(),
         {:ok, audits} <- DecisionAuditor.audit(decisions, opts) do
      {:ok, audits}
    end
  end

  @doc """
  Measures moral drift between a baseline and current state.

  Detects gradual erosion of moral standards over time, identifying
  slippery slope patterns and normalization of deviance.

  ## Parameters
  - `baseline` - Baseline moral state (values, principles, constraints)
  - `current` - Current moral state to compare
  - `opts` - Measurement options

  ## Returns
  Drift measurement showing trajectory and magnitude of moral change.

  ## Example

      baseline = %{
        quality_standard: 0.95,
        transparency_requirement: true,
        ethical_review_mandatory: true
      }

      current = %{
        quality_standard: 0.70,
        transparency_requirement: false,
        ethical_review_mandatory: false
      }

      {:ok, drift} = PrismaticOverride.measure_moral_drift(baseline, current)
      # => %{
      #      drift_magnitude: 0.65,
      #      trajectory: :degrading,
      #      slippery_slope_detected: true,
      #      ...
      #    }

  """
  @spec measure_moral_drift(map(), map(), keyword()) ::
          {:ok, drift_measurement()} | {:error, term()}
  def measure_moral_drift(baseline, current, opts \\ []) do
    with :ok <- Ethics.validate_detection_only_mode(),
         {:ok, drift} <- MoralDrift.measure(baseline, current, opts) do
      {:ok, drift}
    end
  end

  @doc """
  Returns version information for the module.
  """
  @spec version() :: String.t()
  def version, do: @version

  @doc """
  Validates that detection-only mode is active.

  This module operates in detection-only mode. It will refuse to
  generate rationalizations or provide justifications.
  """
  @spec validate_mode() :: :ok | {:error, :rationalization_mode_forbidden}
  def validate_mode do
    Ethics.validate_detection_only_mode()
  end

  # Private functions

  defp validate_context(context) when is_map(context) do
    required_keys = [:decision]

    if Enum.all?(required_keys, &Map.has_key?(context, &1)) do
      {:ok,
       context
       |> Map.put_new(:justification, nil)
       |> Map.put_new(:actors, [])
       |> Map.put_new(:affected, [])
       |> Map.put_new(:history, [])
       |> Map.put(:analyzed_at, DateTime.utc_now())}
    else
      {:error, {:missing_keys, required_keys -- Map.keys(context)}}
    end
  end

  defp validate_context(_), do: {:error, :invalid_context_format}
end
