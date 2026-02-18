defmodule PrismaticDd.Capital.Frame do
  @moduledoc """
  Deterministic Capital Executive Frame.

  Represents the algorithmic risk assessment output for a capital
  due diligence case. Fully deterministic: same inputs always produce
  identical output. No randomness, no LLM, no narrative drift.

  ## Fields

  - `case_id` - Reference to the parent case
  - `generated_at` - UTC timestamp of generation
  - `engine_version` - Semantic version of the FrameEngine that produced this frame
  - `scoring_hash` - SHA-256 of scoring parameters (weights, thresholds, keyword lists)
  - `inputs_hash` - SHA-256 of normalized intake payload (determinism proof)
  - `structural_fragility_score` - 0..100 structural risk assessment
  - `reputational_instability_score` - 0..100 reputational risk assessment
  - `capital_exposure_summary` - Structured capital risk summary
  - `conflict_vector_map` - List of identified conflict vectors
  - `scenarios` - Three mandatory projections: conservative, realistic, stress
  - `red_flags` - List of flagged risk indicators with severity and evidence
  - `recommendation` - Enum: proceed | proceed_with_conditions | halt
  - `insufficiency` - Whether intake data was insufficient for full assessment
  - `insufficiency_reasons` - List of reasons if insufficient
  - `osint_enhanced` - Whether OSINT findings were incorporated
  - `findings_hash` - SHA-256 of normalized OSINT findings (nil if not enhanced)
  - `osint_findings_summary` - Structured summary of OSINT findings used (nil if not enhanced)
  """

  @type recommendation :: :proceed | :proceed_with_conditions | :halt
  @type severity :: :low | :medium | :high | :critical

  @type scenario :: %{
          type: :conservative | :realistic | :stress,
          title: String.t(),
          probability_hint: String.t(),
          bullets: [String.t()]
        }

  @type red_flag :: %{
          name: String.t(),
          severity: severity(),
          evidence_refs: [String.t()]
        }

  @type conflict_vector :: %{
          source: String.t(),
          target: String.t(),
          type: String.t(),
          severity: severity()
        }

  @type t :: %__MODULE__{
          case_id: String.t(),
          generated_at: DateTime.t(),
          engine_version: String.t(),
          scoring_hash: String.t(),
          inputs_hash: String.t(),
          structural_fragility_score: non_neg_integer(),
          reputational_instability_score: non_neg_integer(),
          capital_exposure_summary: String.t(),
          conflict_vector_map: [conflict_vector()],
          scenarios: [scenario()],
          red_flags: [red_flag()],
          recommendation: recommendation(),
          insufficiency: boolean(),
          insufficiency_reasons: [String.t()],
          osint_enhanced: boolean(),
          findings_hash: String.t() | nil,
          osint_findings_summary: map() | nil
        }

  @enforce_keys [
    :case_id,
    :generated_at,
    :engine_version,
    :scoring_hash,
    :inputs_hash,
    :structural_fragility_score,
    :reputational_instability_score,
    :capital_exposure_summary,
    :conflict_vector_map,
    :scenarios,
    :red_flags,
    :recommendation,
    :insufficiency,
    :insufficiency_reasons
  ]

  defstruct [
    :case_id,
    :generated_at,
    :engine_version,
    :scoring_hash,
    :inputs_hash,
    :structural_fragility_score,
    :reputational_instability_score,
    :capital_exposure_summary,
    conflict_vector_map: [],
    scenarios: [],
    red_flags: [],
    recommendation: :halt,
    insufficiency: false,
    insufficiency_reasons: [],
    osint_enhanced: false,
    findings_hash: nil,
    osint_findings_summary: nil
  ]

  @recommendations ~w(proceed proceed_with_conditions halt)a

  @doc """
  Serializes a frame to a JSON-encodable map.
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = frame) do
    base = %{
      case_id: frame.case_id,
      generated_at: DateTime.to_iso8601(frame.generated_at),
      engine_version: frame.engine_version,
      scoring_hash: frame.scoring_hash,
      inputs_hash: frame.inputs_hash,
      structural_fragility_score: frame.structural_fragility_score,
      reputational_instability_score: frame.reputational_instability_score,
      capital_exposure_summary: frame.capital_exposure_summary,
      conflict_vector_map: frame.conflict_vector_map,
      scenarios: frame.scenarios,
      red_flags: frame.red_flags,
      recommendation: to_string(frame.recommendation),
      insufficiency: frame.insufficiency,
      insufficiency_reasons: frame.insufficiency_reasons,
      osint_enhanced: frame.osint_enhanced
    }

    base =
      if frame.findings_hash do
        Map.put(base, :findings_hash, frame.findings_hash)
      else
        base
      end

    if frame.osint_findings_summary do
      Map.put(base, :osint_findings_summary, frame.osint_findings_summary)
    else
      base
    end
  end

  @doc """
  Deserializes a frame from a map (e.g., loaded from JSON).
  """
  @spec from_map(map()) :: t()
  def from_map(data) when is_map(data) do
    %__MODULE__{
      case_id: get_val(data, :case_id),
      generated_at: parse_datetime(get_val(data, :generated_at)),
      engine_version: get_val(data, :engine_version) || "0.0.0",
      scoring_hash: get_val(data, :scoring_hash) || "unknown",
      inputs_hash: get_val(data, :inputs_hash),
      structural_fragility_score: get_val(data, :structural_fragility_score),
      reputational_instability_score: get_val(data, :reputational_instability_score),
      capital_exposure_summary: get_val(data, :capital_exposure_summary) || "",
      conflict_vector_map: get_val(data, :conflict_vector_map) || [],
      scenarios: get_val(data, :scenarios) || [],
      red_flags: get_val(data, :red_flags) || [],
      recommendation: parse_recommendation(get_val(data, :recommendation)),
      insufficiency: get_val(data, :insufficiency) || false,
      insufficiency_reasons: get_val(data, :insufficiency_reasons) || [],
      osint_enhanced: get_val(data, :osint_enhanced) || false,
      findings_hash: get_val(data, :findings_hash),
      osint_findings_summary: get_val(data, :osint_findings_summary)
    }
  end

  @doc """
  Returns valid recommendation values.
  """
  @spec recommendations() :: [recommendation()]
  def recommendations, do: @recommendations

  @doc """
  Returns human-readable recommendation label.
  """
  @spec recommendation_label(recommendation()) :: String.t()
  def recommendation_label(:proceed), do: "Proceed"
  def recommendation_label(:proceed_with_conditions), do: "Proceed with Conditions"
  def recommendation_label(:halt), do: "Halt"

  defp get_val(map, key) when is_atom(key) do
    Map.get(map, key) || Map.get(map, Atom.to_string(key))
  end

  defp parse_datetime(nil), do: nil

  defp parse_datetime(%DateTime{} = dt), do: dt

  defp parse_datetime(str) when is_binary(str) do
    case DateTime.from_iso8601(str) do
      {:ok, dt, _} -> dt
      _ -> nil
    end
  end

  defp parse_recommendation(nil), do: :halt
  defp parse_recommendation(atom) when atom in @recommendations, do: atom

  defp parse_recommendation(str) when is_binary(str) do
    atom = String.to_existing_atom(str)
    if atom in @recommendations, do: atom, else: :halt
  rescue
    ArgumentError -> :halt
  end
end
