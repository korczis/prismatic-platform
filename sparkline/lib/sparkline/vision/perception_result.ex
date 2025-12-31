defmodule Sparkline.Vision.PerceptionResult do
  @moduledoc """
  Structure representing the unified perception analysis result.

  Combines OCR and Vision LLM outputs with confidence scores and cost tracking.
  """

  @type t :: %__MODULE__{
    text_regions: list(map()),
    scene_description: String.t() | nil,
    ocr_confidence: float(),
    vision_confidence: float(),
    cost_breakdown: map(),
    provider_metadata: map()
  }

  defstruct [
    :text_regions,       # OCR extracted text with positions
    :scene_description,  # LLM vision scene understanding
    :ocr_confidence,     # Overall OCR confidence (0.0-1.0)
    :vision_confidence,  # LLM vision confidence (0.0-1.0)
    :cost_breakdown,     # Detailed cost tracking
    :provider_metadata   # API response metadata
  ]
end