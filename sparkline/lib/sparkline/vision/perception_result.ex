defmodule Sparkline.Vision.PerceptionResult do
  @moduledoc """
  Structure representing the unified perception analysis result.

  Combines OCR and Vision LLM outputs with confidence scores and cost tracking.
  """

  require Logger

  @type t :: %__MODULE__{
          text_regions: list(map()),
          scene_description: String.t() | nil,
          extracted_text: String.t() | nil,
          ocr_confidence: float(),
          vision_confidence: float(),
          cost_breakdown: map(),
          provider_metadata: map()
        }

  defstruct [
    # OCR extracted text with positions
    :text_regions,
    # LLM vision scene understanding
    :scene_description,
    # All extracted text combined
    :extracted_text,
    # Overall OCR confidence (0.0-1.0)
    :ocr_confidence,
    # LLM vision confidence (0.0-1.0)
    :vision_confidence,
    # Detailed cost tracking
    :cost_breakdown,
    # API response metadata
    :provider_metadata
  ]

  @doc """
  Converts PerceptionResult struct to a plain map for JSON encoding and template access.
  Recursively normalizes nested structs to ensure full map compatibility.

  Handles all possible input types defensively:
  - PerceptionResult structs
  - Plain maps (already converted)
  - nil values
  - Lists of perception results
  - Any other unexpected types
  """
  @spec to_map(t() | map() | nil | list() | any()) :: map() | nil
  def to_map(nil), do: nil

  # Handle PerceptionResult struct
  def to_map(%__MODULE__{} = result) do
    result
    |> Map.from_struct()
    |> ensure_extracted_text()
    |> normalize_nested_values()
  end

  # Handle plain maps (already converted or from analyzer)
  def to_map(map) when is_map(map) and not is_struct(map) do
    # Already a map, just normalize nested values
    normalize_nested_values(map)
  end

  # Handle other struct types (convert to map first)
  def to_map(struct) when is_struct(struct) do
    struct
    |> Map.from_struct()
    |> normalize_nested_values()
  end

  # Handle lists (multiple perception results)
  def to_map(list) when is_list(list) do
    # Convert each element and return as a list
    # But since the function expects a single map result, we'll take the first valid one
    # or return nil if empty
    case list do
      [] -> nil
      [first | _] -> to_map(first)
    end
  end

  # Handle any other unexpected input types
  def to_map(other) do
    # Log unexpected input and return nil to prevent crashes
    Logger.warning(
      "PerceptionResult.to_map/1 called with unexpected input type: #{inspect(other, pretty: true, limit: :infinity)}"
    )

    nil
  end

  # Ensure extracted_text field exists (for backward compatibility)
  defp ensure_extracted_text(map) do
    if Map.has_key?(map, :extracted_text) do
      map
    else
      # Try to extract text from text_regions if available
      extracted =
        case map[:text_regions] do
          regions when is_list(regions) and length(regions) > 0 ->
            regions
            |> Enum.map(fn r -> Map.get(r, :text, "") end)
            |> Enum.join("\n")

          _ ->
            ""
        end

      Map.put(map, :extracted_text, extracted)
    end
  end

  defp normalize_nested_values(map) when is_map(map) do
    Map.new(map, fn {key, value} ->
      {key, normalize_value(value)}
    end)
  end

  defp normalize_value(value) when is_struct(value),
    do: value |> Map.from_struct() |> normalize_nested_values()

  defp normalize_value(value) when is_list(value), do: Enum.map(value, &normalize_value/1)
  defp normalize_value(value) when is_map(value), do: normalize_nested_values(value)
  defp normalize_value(value), do: value
end
