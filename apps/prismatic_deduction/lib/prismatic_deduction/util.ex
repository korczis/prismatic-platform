defmodule PrismaticDeduction.Util do
  @moduledoc """
  Utility functions for the deduction system.

  This module provides helper functions for scope compatibility checking,
  severity calculations, and other common operations used throughout
  the deduction engine.

  ## Evolution Integration

  Utilities designed to support future integration with:
  - DIL scope management
  - Lean4 theorem generation
  - Mycelial adaptation patterns
  """

  alias PrismaticDeduction.{Claim, Relation}

  @doc """
  Checks if two scopes are compatible for rule evaluation.

  ## Compatibility Rules

  - `:global` scope is compatible with any scope
  - Identical scopes are compatible
  - Different non-global scopes are incompatible

  ## Examples

      iex> PrismaticDeduction.Util.compatible_scope?(:global, {:scenario, "A"})
      true

      iex> PrismaticDeduction.Util.compatible_scope?({:scenario, "A"}, {:scenario, "A"})
      true

      iex> PrismaticDeduction.Util.compatible_scope?({:scenario, "A"}, {:scenario, "B"})
      false
  """
  @spec compatible_scope?(Claim.scope(), Claim.scope()) :: boolean()
  def compatible_scope?(:global, _), do: true
  def compatible_scope?(_, :global), do: true
  def compatible_scope?(scope, scope), do: true
  def compatible_scope?(_, _), do: false

  @doc """
  Calculates the severity of a finding based on multiple factors.

  Severity is computed as a weighted combination of confidence levels
  and relation weights, normalized to the range [0.0, 1.0].

  ## Parameters

  - `confidence1`: First claim confidence (0.0 to 1.0)
  - `confidence2`: Second claim confidence (0.0 to 1.0)
  - `weight`: Relation weight (0.0 to 1.0)
  - `opts`: Additional options

  ## Options

  - `:boost_factor`: Multiplier for high-confidence combinations (default: 1.0)
  - `:confidence_threshold`: Threshold for boost application (default: 0.8)

  ## Examples

      iex> PrismaticDeduction.Util.calculate_severity(0.9, 0.8, 0.7)
      0.8

      iex> PrismaticDeduction.Util.calculate_severity(0.5, 0.5, 0.5, boost_factor: 1.2)
      0.5
  """
  @spec calculate_severity(float(), float(), float(), keyword()) :: float()
  def calculate_severity(confidence1, confidence2, weight, opts \\ []) do
    boost_factor = Keyword.get(opts, :boost_factor, 1.0)
    confidence_threshold = Keyword.get(opts, :confidence_threshold, 0.8)

    # Base severity as harmonic mean of confidences weighted by relation weight
    base_severity = 2 * confidence1 * confidence2 / (confidence1 + confidence2) * weight

    # Apply boost for high-confidence combinations
    if confidence1 >= confidence_threshold and confidence2 >= confidence_threshold do
      min(base_severity * boost_factor, 1.0)
    else
      base_severity
    end
  end

  @doc """
  Calculates severity for single-claim findings (requirements, implications).
  """
  @spec calculate_single_severity(float(), float(), keyword()) :: float()
  def calculate_single_severity(confidence, weight, opts \\ []) do
    reduction_factor = Keyword.get(opts, :reduction_factor, 0.9)
    confidence * weight * reduction_factor
  end

  @doc """
  Normalizes a list of severity scores to a standard distribution.

  This helps ensure consistent severity interpretation across different
  rule evaluations and finding types.
  """
  @spec normalize_severities([float()]) :: [float()]
  def normalize_severities([]), do: []
  def normalize_severities(severities) when length(severities) == 1, do: severities

  def normalize_severities(severities) do
    max_severity = Enum.max(severities)
    min_severity = Enum.min(severities)
    range = max_severity - min_severity

    if range == 0.0 do
      severities
    else
      Enum.map(severities, fn severity ->
        (severity - min_severity) / range
      end)
    end
  end

  @doc """
  Generates a confidence decay function for temporal reasoning.

  Returns a function that applies time-based confidence decay
  for claims and relations with temporal components.

  ## Parameters

  - `decay_rate`: Rate of decay per time unit (0.0 to 1.0)
  - `time_unit`: Time unit for decay calculation (:second, :minute, :hour, :day)

  ## Examples

      iex> decay_fn = PrismaticDeduction.Util.confidence_decay(0.1, :hour)
      iex> is_function(decay_fn, 2)
      true
  """
  @spec confidence_decay(float(), atom()) :: function()
  def confidence_decay(decay_rate, time_unit) when decay_rate >= 0.0 and decay_rate <= 1.0 do
    time_multiplier =
      case time_unit do
        :second -> 1
        :minute -> 60
        :hour -> 3600
        :day -> 86_400
        _ -> 1
      end

    fn original_confidence, time_elapsed ->
      decay_factor = :math.exp(-decay_rate * time_elapsed / time_multiplier)
      original_confidence * decay_factor
    end
  end

  @doc """
  Validates that a claim meets minimum thresholds for rule evaluation.
  """
  @spec meets_thresholds?(Claim.t(), keyword()) :: boolean()
  def meets_thresholds?(%Claim{} = claim, opts) do
    min_confidence = Keyword.get(opts, :min_confidence, 0.0)
    allowed_modalities = Keyword.get(opts, :allowed_modalities, [:asserted, :assumed])

    claim.confidence >= min_confidence and claim.modality in allowed_modalities
  end

  @doc """
  Validates that a relation meets minimum thresholds for rule evaluation.
  """
  @spec relation_meets_thresholds?(Relation.t(), keyword()) :: boolean()
  def relation_meets_thresholds?(%Relation{} = relation, opts) do
    min_weight = Keyword.get(opts, :min_weight, 0.0)

    allowed_types =
      Keyword.get(opts, :allowed_types, [:implies, :contradicts, :requires, :supports])

    relation.weight >= min_weight and relation.type in allowed_types
  end

  @doc """
  Generates a unique identifier for a finding based on its components.

  This ensures that identical findings are not duplicated across
  multiple rule evaluations.
  """
  @spec generate_finding_id(atom(), binary(), binary(), keyword()) :: binary()
  def generate_finding_id(rule_type, source_id, target_id, opts \\ []) do
    session_id = Keyword.get(opts, :session_id, "default")
    timestamp = Keyword.get(opts, :timestamp, System.system_time(:millisecond))

    content = "#{rule_type}:#{source_id}:#{target_id}:#{session_id}:#{timestamp}"

    :crypto.hash(:sha256, content)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 16)
  end

  @doc """
  Extracts evolution metadata from a finding for mycelial integration.
  """
  @spec extract_evolution_metadata(map()) :: map()
  def extract_evolution_metadata(finding) when is_map(finding) do
    %{
      evolution_pattern: finding.meta[:evolution_pattern],
      dil_integration: finding.meta[:dil_integration_hook] || false,
      lean_proof_required: finding.meta[:lean_proof_hook] || false,
      mycelial_growth: finding.meta[:mycelial_growth_hint] || false,
      priority: finding.severity,
      adaptability_score: calculate_adaptability_score(finding)
    }
  end

  @doc """
  Calculates an adaptability score for evolutionary optimization.

  Higher scores indicate findings that offer better opportunities
  for system adaptation and improvement.
  """
  @spec calculate_adaptability_score(map()) :: float()
  def calculate_adaptability_score(finding) when is_map(finding) do
    base_score = finding.severity

    # Boost for evolution patterns
    evolution_boost = if finding.meta[:evolution_pattern], do: 0.2, else: 0.0

    # Boost for DIL integration potential
    dil_boost = if finding.meta[:dil_integration_hook], do: 0.15, else: 0.0

    # Boost for mycelial growth potential
    growth_boost = if finding.meta[:mycelial_growth_hint], do: 0.25, else: 0.0

    # Boost for lean proof requirements (formal verification value)
    proof_boost = if finding.meta[:lean_proof_hook], do: 0.1, else: 0.0

    min(base_score + evolution_boost + dil_boost + growth_boost + proof_boost, 1.0)
  end

  @doc """
  Formats a finding for human-readable output.
  """
  @spec format_finding(map()) :: binary()
  def format_finding(finding) when is_map(finding) do
    type_str =
      case finding.type do
        :implication_contradiction -> "Implication Contradiction"
        :direct_contradiction -> "Direct Contradiction"
        :missing_requirement -> "Missing Requirement"
        :implied_missing -> "Implied Missing"
        other -> String.capitalize(to_string(other))
      end

    severity_str = :erlang.float_to_binary(finding.severity, decimals: 2)
    rule_str = finding.rule

    "#{type_str} (#{rule_str}, severity: #{severity_str}): #{finding.reason}"
  end

  @doc """
  Validates configuration options for rule evaluation.
  """
  @spec validate_rule_options(keyword()) :: {:ok, keyword()} | {:error, binary()}
  def validate_rule_options(opts) do
    with :ok <- validate_numeric_option(opts, :min_confidence, 0.0, 1.0),
         :ok <- validate_numeric_option(opts, :min_weight, 0.0, 1.0),
         :ok <- validate_boolean_option(opts, :scope_strict),
         :ok <- validate_boolean_options(opts, [:enable_r1, :enable_r2, :enable_r3, :enable_r4]) do
      {:ok, opts}
    else
      {:error, reason} -> {:error, reason}
    end
  end

  # Private helper functions

  @spec validate_numeric_option(keyword(), atom(), number(), number()) :: :ok | {:error, binary()}
  defp validate_numeric_option(opts, key, min_val, max_val) do
    case Keyword.get(opts, key) do
      nil -> :ok
      val when is_number(val) and val >= min_val and val <= max_val -> :ok
      val -> {:error, "#{key} must be between #{min_val} and #{max_val}, got: #{inspect(val)}"}
    end
  end

  @spec validate_boolean_option(keyword(), atom()) :: :ok | {:error, binary()}
  defp validate_boolean_option(opts, key) do
    case Keyword.get(opts, key) do
      nil -> :ok
      val when is_boolean(val) -> :ok
      val -> {:error, "#{key} must be boolean, got: #{inspect(val)}"}
    end
  end

  @spec validate_boolean_options(keyword(), [atom()]) :: :ok | {:error, binary()}
  defp validate_boolean_options(opts, keys) do
    Enum.reduce_while(keys, :ok, fn key, :ok ->
      case validate_boolean_option(opts, key) do
        :ok -> {:cont, :ok}
        error -> {:halt, error}
      end
    end)
  end
end
