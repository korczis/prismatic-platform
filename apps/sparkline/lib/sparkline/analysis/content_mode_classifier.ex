defmodule Sparkline.Analysis.ContentModeClassifier do
  @moduledoc """
  Classifies content mode to determine appropriate scoring strategy.

  Content Modes:
  - :image_first - Images are primary, text is supplementary (memes, infographics, screenshots)
  - :text_first - Text is primary, images are supportive (articles with headers, long-form posts)
  - :hybrid - Equal importance of text and image content

  This module ensures that image-dominant content is not penalized when vision analysis fails.
  """

  require Logger

  @doc """
  Classifies content based on available signals.

  Returns {:ok, mode} where mode is :image_first | :text_first | :hybrid
  """
  def classify(analysis_data) do
    has_image = Map.get(analysis_data, :has_image, false)
    input_type = Map.get(analysis_data, :input_type, "text")
    content = Map.get(analysis_data, :input_content, "")
    metadata = Map.get(analysis_data, :input_metadata, %{})

    # Extract signals - ensure content is always a string
    content_str = normalize_to_string(content)
    text_length = String.length(content_str)
    word_count = Enum.count(String.split(content_str, ~r/\s+/))
    _has_caption = Map.get(metadata, "vision_caption") != nil
    caption_str = normalize_to_string(Map.get(metadata, "vision_caption"))
    caption_length = String.length(caption_str)
    platform = Map.get(metadata, "platform", "unknown")

    # Platform-specific heuristics
    platform_hints = get_platform_hints(platform)

    cond do
      # Pure text - no image at all
      not has_image and input_type == "text" ->
        {:ok, :text_first}

      # Pure image - no text or minimal caption
      has_image and text_length < 50 and caption_length < 50 ->
        {:ok, :image_first}

      # Meme/screenshot detection - short punchy text with image
      has_image and word_count < 20 and platform_hints.favors_visual ->
        {:ok, :image_first}

      # Long-form content with supporting images
      has_image and word_count > 100 ->
        {:ok, :text_first}

      # Instagram/TikTok - almost always image-first
      has_image and platform in ["instagram", "tiktok"] ->
        {:ok, :image_first}

      # LinkedIn/Medium - typically text-first even with images
      has_image and platform in ["linkedin", "medium"] ->
        {:ok, :text_first}

      # Twitter/X with image and moderate text
      has_image and platform in ["twitter", "x"] and word_count < 50 ->
        {:ok, :image_first}

      # Default hybrid for ambiguous cases
      has_image ->
        {:ok, :hybrid}

      # Fallback
      true ->
        {:ok, :text_first}
    end
  end

  @doc """
  Determines scoring strategy based on content mode and vision status.

  Returns a map of scoring adjustments to apply.
  """
  def get_scoring_strategy(content_mode, vision_status) do
    case {content_mode, vision_status} do
      # Image-first with failed/unavailable vision - apply generous heuristics
      {:image_first, status}
      when status in [:failed, :provider_unavailable, :timeout, :not_applicable] ->
        %{
          # Don't penalize for vision failure
          base_confidence_boost: 0.15,
          # Ignore weak caption signals
          weak_caption_tolerance: true,
          # Use image-aware scoring
          apply_visual_heuristics: true,
          # Never go below this
          min_confidence_floor: 0.45,
          reason: "Image-dominant content with vision unavailable"
        }

      # Image-first with successful vision
      {:image_first, :ok} ->
        %{
          # Vision dominates scoring
          vision_weight: 0.7,
          # Text is supplementary
          text_weight: 0.3,
          # Captions less important
          weak_caption_tolerance: true,
          reason: "Image-dominant content with vision analysis"
        }

      # Text-first with any vision status
      {:text_first, _} ->
        %{
          # Vision is supplementary
          vision_weight: 0.3,
          # Text dominates
          text_weight: 0.7,
          weak_caption_tolerance: false,
          reason: "Text-dominant content"
        }

      # Hybrid - balanced approach
      {:hybrid, :ok} ->
        %{
          vision_weight: 0.5,
          text_weight: 0.5,
          weak_caption_tolerance: false,
          reason: "Balanced text and image content"
        }

      {:hybrid, _} ->
        %{
          # Rely more on text when vision fails
          text_weight: 0.8,
          vision_weight: 0.2,
          apply_visual_heuristics: true,
          min_confidence_floor: 0.4,
          reason: "Hybrid content with vision unavailable"
        }
    end
  end

  @doc """
  Apply image-aware heuristics when vision analysis is unavailable.
  These prevent image posts from being scored as weak text posts.
  """
  def apply_image_heuristics(result, content_mode) when content_mode == :image_first do
    current_confidence = Map.get(result, :confidence_score, 0.3)

    # Image-first content gets baseline confidence boost
    boosted_confidence = maximum(current_confidence, 0.5)

    # Add specific reasons for image content
    image_reasons = [
      "Visual content likely contains information not captured in text",
      "Image-dominant format typical for this platform",
      "Caption brevity is expected for visual posts"
    ]

    existing_reasons = Map.get(result, :top_reasons, [])

    result
    |> Map.put(:confidence_score, boosted_confidence)
    |> Map.put(:content_mode, :image_first)
    |> Map.put(:top_reasons, image_reasons ++ existing_reasons)
    |> Map.put(:scoring_note, "Image-first scoring applied due to vision unavailability")
  end

  def apply_image_heuristics(result, _content_mode), do: result

  # Helper function to normalize any value to a string safely
  defp normalize_to_string(nil), do: ""
  defp normalize_to_string(value) when is_binary(value), do: value
  defp normalize_to_string(value) when is_integer(value), do: Integer.to_string(value)
  defp normalize_to_string(value) when is_atom(value), do: Atom.to_string(value)
  defp normalize_to_string(_value), do: ""

  # Private functions

  defp get_platform_hints(platform) do
    case platform do
      p when p in ["instagram", "tiktok", "pinterest"] ->
        %{favors_visual: true, typical_caption_length: :short}

      p when p in ["youtube", "vimeo"] ->
        %{favors_visual: true, typical_caption_length: :medium}

      p when p in ["twitter", "x"] ->
        %{favors_visual: false, typical_caption_length: :short}

      p when p in ["linkedin", "medium", "substack"] ->
        %{favors_visual: false, typical_caption_length: :long}

      _ ->
        %{favors_visual: false, typical_caption_length: :medium}
    end
  end

  # Get maximum of two numbers (renamed to avoid conflict with Kernel.max)
  defp maximum(a, b) when a > b, do: a
  defp maximum(_, b), do: b
end
