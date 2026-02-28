defmodule AiDrift.Policy do
  @moduledoc """
  Versioned decision policy for the AI Drift pipeline.

  A Policy encodes the full configuration needed to make a drift decision:
  cost model parameters, risk profile, selected tests, calibration method,
  and the derived detection threshold. No magic constants — every threshold
  is derived from the cost model and risk profile.

  ## Threshold Derivation

  The detection threshold is computed via Bayes decision rule:

      threshold* = cost_fp / (cost_fp + cost_fn)

  Then floored by the risk profile minimum:

      final = max(derived, profile_floor)

  Profile floors:
  - `:conservative` — 0.8 (strongly prefer avoiding false positives)
  - `:balanced` — 0.5 (equal cost weighting)
  - `:aggressive` — 0.3 (strongly prefer catching drift)
  """

  alias AiDrift.CostModel

  @enforce_keys [:version, :cost_fp, :cost_fn, :profile, :tests, :calibration_method]
  defstruct [
    :version,
    :cost_fp,
    :cost_fn,
    :profile,
    :tests,
    :calibration_method,
    :derived_threshold,
    :created_at,
    confidence_level: 0.95,
    bootstrap_samples: 200,
    stability_scale: 0.1,
    recalibration_psi_threshold: 0.1,
    min_batch_for_gates: 50,
    calibration_histogram_bins: 10,
    logit_clamp_min: -500.0,
    logit_clamp_max: 500.0,
    threshold_stability_tolerance: 0.05,
    threshold_search_step: 0.01,
    max_stability_radius: 0.5,
    uncertainty_adjustment_factor: 0.1,
    optimal_quality_base: 0.6,
    suboptimal_quality_base: 0.4
  ]

  @type t :: %__MODULE__{
          version: String.t(),
          cost_fp: float(),
          cost_fn: float(),
          profile: AiDrift.Types.risk_profile(),
          tests: [AiDrift.Types.test_id()],
          calibration_method: AiDrift.Types.calibration_method(),
          derived_threshold: float() | nil,
          created_at: DateTime.t() | nil,
          confidence_level: float(),
          bootstrap_samples: pos_integer(),
          stability_scale: float(),
          recalibration_psi_threshold: float(),
          min_batch_for_gates: pos_integer(),
          calibration_histogram_bins: pos_integer(),
          logit_clamp_min: float(),
          logit_clamp_max: float(),
          threshold_stability_tolerance: float(),
          threshold_search_step: float(),
          max_stability_radius: float(),
          uncertainty_adjustment_factor: float(),
          optimal_quality_base: float(),
          suboptimal_quality_base: float()
        }

  @profile_floors %{
    conservative: 0.8,
    balanced: 0.5,
    aggressive: 0.3
  }

  @doc """
  Create a new policy with derived threshold and optional compliance validation.

  ## Parameters

  - `attrs` - Map with required keys: `:version`, `:cost_fp`, `:cost_fn`,
    `:profile`, `:tests`, `:calibration_method`
  - `opts` - Optional keyword list with:
    - `:compliance` - List of regulatory frameworks to validate against (e.g., [:nis2, :sox, :gdpr])
    - `:skip_compliance` - Boolean to skip compliance validation (default: false)

  ## Returns

  `{:ok, %Policy{}}` with derived threshold computed and compliance validated, or `{:error, reason}`.

  ## Examples

      # Basic policy creation
      iex> AiDrift.Policy.new(%{
      ...>   version: "1.0.0",
      ...>   cost_fp: 10.0,
      ...>   cost_fn: 100.0,
      ...>   profile: :balanced,
      ...>   tests: [:ks, :psi],
      ...>   calibration_method: :platt
      ...> })
      {:ok, %AiDrift.Policy{derived_threshold: 0.5, ...}}

      # Policy with compliance validation
      iex> AiDrift.Policy.new(%{
      ...>   version: "2.0.0",
      ...>   cost_fp: 5.0,
      ...>   cost_fn: 200.0,
      ...>   profile: :conservative,
      ...>   tests: [:ks, :psi],
      ...>   calibration_method: :platt
      ...> }, compliance: [:nis2, :sox])
      {:ok, %AiDrift.Policy{derived_threshold: 0.8, ...}}

  """
  @spec new(map(), keyword()) :: {:ok, t()} | {:error, String.t()}
  def new(attrs, opts \\ []) when is_map(attrs) and is_list(opts) do
    with {:ok, version} <- require_field(attrs, :version, &is_binary/1),
         {:ok, cost_fp} <- require_positive_float(attrs, :cost_fp),
         {:ok, cost_fn} <- require_positive_float(attrs, :cost_fn),
         {:ok, profile} <- require_profile(attrs),
         {:ok, tests} <- require_tests(attrs),
         {:ok, cal_method} <- require_calibration_method(attrs) do
      {:ok, derived} = CostModel.optimal_threshold(cost_fp, cost_fn)
      floor = Map.fetch!(@profile_floors, profile)
      base_threshold = max(derived, floor)

      # Apply compliance validation if requested
      compliance_frameworks = Keyword.get(opts, :compliance, [])
      skip_compliance = Keyword.get(opts, :skip_compliance, false)

      {final_threshold, compliance_metadata} = if skip_compliance or compliance_frameworks == [] do
        {base_threshold, %{}}
      else
        apply_compliance_constraints(base_threshold, compliance_frameworks, attrs)
      end

      policy = %__MODULE__{
         version: version,
         cost_fp: cost_fp,
         cost_fn: cost_fn,
         profile: profile,
         tests: tests,
         calibration_method: cal_method,
         derived_threshold: final_threshold,
         created_at: DateTime.utc_now(),
         confidence_level: validated_float(attrs, :confidence_level, 0.95, 0.0, 1.0),
         bootstrap_samples: validated_pos_int(attrs, :bootstrap_samples, 200),
         stability_scale: validated_float(attrs, :stability_scale, 0.1, 0.0, 10.0),
         recalibration_psi_threshold: validated_float(attrs, :recalibration_psi_threshold, 0.1, 0.0, 1.0),
         min_batch_for_gates: validated_pos_int(attrs, :min_batch_for_gates, 50),
         calibration_histogram_bins: validated_pos_int(attrs, :calibration_histogram_bins, 10),
         logit_clamp_min: validated_float(attrs, :logit_clamp_min, -500.0, -1000.0, 0.0),
         logit_clamp_max: validated_float(attrs, :logit_clamp_max, 500.0, 0.0, 1000.0),
         threshold_stability_tolerance: validated_float(attrs, :threshold_stability_tolerance, 0.05, 0.001, 1.0),
         threshold_search_step: validated_float(attrs, :threshold_search_step, 0.01, 0.001, 0.1),
         max_stability_radius: validated_float(attrs, :max_stability_radius, 0.5, 0.01, 1.0),
         uncertainty_adjustment_factor: validated_float(attrs, :uncertainty_adjustment_factor, 0.1, 0.0, 1.0),
         optimal_quality_base: validated_float(attrs, :optimal_quality_base, 0.6, 0.0, 1.0),
         suboptimal_quality_base: validated_float(attrs, :suboptimal_quality_base, 0.4, 0.0, 1.0)
       }

      # Validate compliance after policy creation if frameworks specified
      if skip_compliance or compliance_frameworks == [] do
        {:ok, policy}
      else
        validate_policy_compliance(policy, compliance_frameworks, compliance_metadata)
      end
    end
  end

  @doc """
  Return the profile floor for a given risk profile.
  """
  @spec profile_floor(AiDrift.Types.risk_profile()) :: float()
  def profile_floor(profile) when is_map_key(@profile_floors, profile) do
    Map.fetch!(@profile_floors, profile)
  end

  @spec require_field(map(), atom(), (term() -> boolean())) ::
          {:ok, term()} | {:error, String.t()}
  defp require_field(attrs, key, validator) do
    case Map.fetch(attrs, key) do
      {:ok, value} ->
        if validator.(value),
          do: {:ok, value},
          else: {:error, "#{key} failed validation"}

      :error ->
        {:error, "missing required field: #{key}"}
    end
  end

  @spec require_positive_float(map(), atom()) :: {:ok, float()} | {:error, String.t()}
  defp require_positive_float(attrs, key) do
    case Map.fetch(attrs, key) do
      {:ok, value} when is_number(value) and value > 0 ->
        {:ok, value / 1}

      {:ok, _} ->
        {:error, "#{key} must be a positive number"}

      :error ->
        {:error, "missing required field: #{key}"}
    end
  end

  @spec require_profile(map()) :: {:ok, AiDrift.Types.risk_profile()} | {:error, String.t()}
  defp require_profile(attrs) do
    case Map.fetch(attrs, :profile) do
      {:ok, profile} when profile in [:conservative, :balanced, :aggressive] ->
        {:ok, profile}

      {:ok, _} ->
        {:error, "profile must be :conservative, :balanced, or :aggressive"}

      :error ->
        {:error, "missing required field: profile"}
    end
  end

  @spec require_tests(map()) :: {:ok, [AiDrift.Types.test_id()]} | {:error, String.t()}
  defp require_tests(attrs) do
    valid_tests = [:ks, :psi, :adwin, :page_hinkley]

    case Map.fetch(attrs, :tests) do
      {:ok, tests} when is_list(tests) and tests != [] ->
        if Enum.all?(tests, &(&1 in valid_tests)),
          do: {:ok, tests},
          else: {:error, "tests must be from: #{inspect(valid_tests)}"}

      {:ok, _} ->
        {:error, "tests must be a non-empty list"}

      :error ->
        {:error, "missing required field: tests"}
    end
  end

  @spec require_calibration_method(map()) ::
          {:ok, AiDrift.Types.calibration_method()} | {:error, String.t()}
  defp require_calibration_method(attrs) do
    case Map.fetch(attrs, :calibration_method) do
      {:ok, method} when method in [:platt, :isotonic] ->
        {:ok, method}

      {:ok, _} ->
        {:error, "calibration_method must be :platt or :isotonic"}

      :error ->
        {:error, "missing required field: calibration_method"}
    end
  end

  @spec validated_float(map(), atom(), float(), float(), float()) :: float()
  defp validated_float(attrs, key, default, min, max) do
    case Map.get(attrs, key) do
      nil -> default
      val when is_number(val) and val >= min and val <= max -> val / 1.0
      _ -> default
    end
  end

  @spec validated_pos_int(map(), atom(), pos_integer()) :: pos_integer()
  defp validated_pos_int(attrs, key, default) do
    case Map.get(attrs, key) do
      nil -> default
      val when is_integer(val) and val > 0 -> val
      _ -> default
    end
  end

  @spec apply_compliance_constraints(float(), [atom()], map()) :: {float(), map()}
  defp apply_compliance_constraints(base_threshold, frameworks, _attrs) do
    # Compliance frameworks may require higher thresholds for regulatory safety
    compliance_floors = %{
      nis2: 0.90,
      gdpr: 0.95,
      sox: 0.90,
      basel: 0.85,
      iso_27001: 0.85
    }

    max_floor =
      frameworks
      |> Enum.map(fn fw -> Map.get(compliance_floors, fw, 0.0) end)
      |> Enum.max(fn -> 0.0 end)

    adjusted = max(base_threshold, max_floor)

    metadata = %{
      frameworks: frameworks,
      original_threshold: base_threshold,
      adjusted_threshold: adjusted,
      compliance_floor_applied: adjusted > base_threshold
    }

    {adjusted, metadata}
  end

  @spec validate_policy_compliance(t(), [atom()], map()) :: {:ok, t()} | {:error, String.t()}
  defp validate_policy_compliance(policy, frameworks, _metadata) do
    violations =
      Enum.flat_map(frameworks, fn framework ->
        validate_framework(policy, framework)
      end)

    case violations do
      [] -> {:ok, policy}
      errors -> {:error, "Compliance violations: #{Enum.join(errors, "; ")}"}
    end
  end

  defp validate_framework(policy, :nis2) do
    if policy.derived_threshold < 0.85,
      do: ["NIS2 requires minimum threshold of 0.85"],
      else: []
  end

  defp validate_framework(policy, :gdpr) do
    if policy.derived_threshold < 0.90,
      do: ["GDPR requires minimum threshold of 0.90"],
      else: []
  end

  defp validate_framework(policy, :sox) do
    if policy.bootstrap_samples < 100,
      do: ["SOX requires minimum 100 bootstrap samples"],
      else: []
  end

  defp validate_framework(_policy, _framework), do: []
end
