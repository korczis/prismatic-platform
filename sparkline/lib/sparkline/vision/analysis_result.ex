defmodule Sparkline.Vision.AnalysisResult do
  @moduledoc """
  Comprehensive result structure for vision analysis pipeline.

  Contains all data from the complete analysis pipeline including perception,
  safety checks, confidence fusion, and cost tracking.
  """

  defstruct [
    # Original inputs
    :image_url,
    :base_epistemic_confidence,
    :epistemic_context,

    # Vision input metadata (safety limits)
    :vision_input,

    # Perception layer results
    :perception,
    :ocr_results,
    :vision_llm_results,

    # Safety layer results
    :hallucination_guard,
    :truth_laundering,

    # Algorithmic analysis (educational)
    :algorithmic_analysis,

    # Confidence integration
    :confidence,

    # Cost tracking
    :cost,

    # Warnings and recommendations
    :warnings,
    :recommendations,

    # Metadata
    :timestamp,
    :request_id,
    :processing_time_ms
  ]

  @type t :: %__MODULE__{
          # Original inputs
          image_url: String.t() | nil,
          base_epistemic_confidence: float(),
          epistemic_context: map(),

          # Vision input metadata
          vision_input: vision_input_metadata() | nil,

          # Perception layer results
          perception: perception_result(),
          ocr_results: ocr_result() | nil,
          vision_llm_results: vision_llm_result() | nil,

          # Safety layer results
          hallucination_guard: hallucination_result(),
          truth_laundering: laundering_result(),

          # Algorithmic analysis (educational)
          algorithmic_analysis: algorithmic_result() | nil,

          # Confidence integration
          confidence: confidence_result(),

          # Cost tracking
          cost: cost_breakdown(),

          # Warnings and recommendations
          warnings: [warning()],
          recommendations: recommendations(),

          # Vision safety metadata
          vision_input: map() | nil,

          # Metadata
          timestamp: DateTime.t(),
          request_id: String.t(),
          processing_time_ms: integer()
        }

  @type vision_input_metadata :: %{
          status: :accepted | :downscaled | :downscale_failed | :rejected | atom(),
          input_type: :binary | :url | atom(),
          original_size_bytes: integer() | nil,
          original_dimensions: {integer(), integer()} | nil,
          target_dimensions: {integer(), integer()} | nil
        }

  @type perception_result :: %{
          text_regions: [map()],
          scene_description: String.t() | nil,
          ocr_confidence: float(),
          vision_confidence: float(),
          visual_elements: map(),
          extracted_content: map()
        }

  @type ocr_result :: %{
          text: String.t(),
          regions: [map()],
          confidence: float(),
          provider: atom()
        }

  @type vision_llm_result :: %{
          scene_description: String.t(),
          objects_detected: [String.t()],
          text_summary: String.t(),
          confidence: float(),
          provider: atom()
        }

  @type hallucination_result :: %{
          marked_regions: [map()],
          unreadable_count: integer(),
          warnings: [String.t()],
          audit_trail: map(),
          guard_applied: boolean()
        }

  @type laundering_result :: %{
          risk_level: :none | :low | :medium | :high | :critical,
          visual_authority_score: float(),
          evidence_strength_score: float(),
          authority_gap: float(),
          warning_message: String.t(),
          educational_context: String.t(),
          specific_concerns: [String.t()]
        }

  @type confidence_result :: %{
          base: float(),
          final: float(),
          adjustments: [map()],
          provenance: String.t(),
          transparency_report: String.t()
        }

  @type algorithmic_result :: %{
          amplification_potential: float(),
          detected_signals: map(),
          category_scores: map(),
          educational_insights: [String.t()],
          recommendations: map(),
          warnings: [String.t()],
          disclaimer: String.t(),
          metadata: map()
        }

  @type cost_breakdown :: %{
          ocr: Decimal.t(),
          vision_llm: Decimal.t(),
          total: Decimal.t(),
          currency: String.t()
        }

  @type warning :: %{
          type: atom(),
          severity: :low | :medium | :high | :critical,
          message: String.t(),
          source: atom()
        }

  @type recommendations :: %{
          for_creators: [String.t()],
          for_consumers: [String.t()],
          verification_steps: [String.t()]
        }

  @doc """
  Creates a new AnalysisResult with default values.
  """
  @spec new() :: t()
  def new do
    %__MODULE__{
      base_epistemic_confidence: 0.5,
      epistemic_context: %{},
      vision_input: nil,
      perception: %{
        text_regions: [],
        scene_description: nil,
        ocr_confidence: 0.0,
        vision_confidence: 0.0,
        visual_elements: %{},
        extracted_content: %{}
      },
      hallucination_guard: %{
        marked_regions: [],
        unreadable_count: 0,
        warnings: [],
        audit_trail: %{},
        guard_applied: false
      },
      truth_laundering: %{
        risk_level: :none,
        visual_authority_score: 0.0,
        evidence_strength_score: 0.0,
        authority_gap: 0.0,
        warning_message: "",
        educational_context: "",
        specific_concerns: []
      },
      algorithmic_analysis: nil,
      confidence: %{
        base: 0.5,
        final: 0.5,
        adjustments: [],
        provenance: "",
        transparency_report: ""
      },
      cost: %{
        ocr: Decimal.new("0"),
        vision_llm: Decimal.new("0"),
        total: Decimal.new("0"),
        currency: "USD"
      },
      warnings: [],
      recommendations: %{
        for_creators: [],
        for_consumers: [],
        verification_steps: []
      },
      timestamp: DateTime.utc_now(),
      request_id: "",
      processing_time_ms: 0
    }
  end

  @doc """
  Validates an AnalysisResult to ensure all required fields are present.
  """
  @spec valid?(t()) :: boolean()
  def valid?(%__MODULE__{} = result) do
    result.request_id != "" and
      result.timestamp != nil and
      result.cost.total != nil and
      result.confidence.final >= 0.0 and
      result.confidence.final <= 1.0
  end

  @doc """
  Returns a summary of the analysis result.
  """
  @spec summary(t()) :: String.t()
  def summary(%__MODULE__{} = result) do
    """
    Vision Analysis Summary
    =======================
    Request ID: #{result.request_id}
    Time: #{result.timestamp}
    Processing: #{result.processing_time_ms}ms

    Confidence:
    - Base: #{Float.round(result.base_epistemic_confidence * 100, 1)}%
    - Final: #{Float.round(result.confidence.final * 100, 1)}%

    Safety Checks:
    - Hallucination Guard: #{if result.hallucination_guard.guard_applied, do: "✓", else: "✗"}
    - Truth Laundering Risk: #{result.truth_laundering.risk_level}

    Cost: $#{Decimal.to_string(result.cost.total)} #{result.cost.currency}
    Warnings: #{Enum.count(result.warnings)}
    """
  end

  @doc """
  Returns the highest severity warning if any exist.
  """
  @spec highest_severity_warning(t()) :: warning() | nil
  def highest_severity_warning(%__MODULE__{warnings: warnings}) do
    warnings
    |> Enum.sort_by(&severity_to_number(&1.severity), :desc)
    |> List.first()
  end

  defp severity_to_number(:critical), do: 4
  defp severity_to_number(:high), do: 3
  defp severity_to_number(:medium), do: 2
  defp severity_to_number(:low), do: 1

  @doc """
  Converts the AnalysisResult struct to a JSON-safe map for API responses.
  This prevents struct leakage and ensures all data is serializable.
  """
  @spec to_public_map(t()) :: map()
  def to_public_map(%__MODULE__{} = result) do
    # Convert struct to plain map, preserving all fields
    result
    |> Map.from_struct()
    |> Enum.into(%{}, fn {k, v} ->
      key = if is_atom(k), do: Atom.to_string(k), else: k
      value = convert_value_to_json_safe(v)
      {key, value}
    end)
  end

  # Convert specific types to JSON-safe formats
  defp convert_value_to_json_safe(%Decimal{} = decimal), do: Decimal.to_string(decimal)
  defp convert_value_to_json_safe(%DateTime{} = datetime), do: DateTime.to_iso8601(datetime)
  defp convert_value_to_json_safe(%Date{} = date), do: Date.to_iso8601(date)
  defp convert_value_to_json_safe(%Time{} = time), do: Time.to_iso8601(time)

  # Handle nested maps
  defp convert_value_to_json_safe(map) when is_map(map) and not is_struct(map) do
    Enum.into(map, %{}, fn {k, v} ->
      key = if is_atom(k), do: Atom.to_string(k), else: k
      {key, convert_value_to_json_safe(v)}
    end)
  end

  # Handle structs (convert to maps first)
  defp convert_value_to_json_safe(struct) when is_struct(struct) do
    struct
    |> Map.from_struct()
    |> convert_value_to_json_safe()
  end

  # Handle lists
  defp convert_value_to_json_safe(list) when is_list(list) do
    Enum.map(list, &convert_value_to_json_safe/1)
  end

  # Pass through primitives
  defp convert_value_to_json_safe(value), do: value
end
