defmodule Sparkline.Analysis.Input do
  @moduledoc """
  Canonical input model for analysis requests.

  Determines input type based on available content and provides
  a unified interface for all analysis modes.
  """

  defstruct [
    :content,
    :image_url,
    :image_base64,
    :input_type,
    :platform,
    :timing,
    :input_metadata,
    :has_image,
    :request_id
  ]

  @type input_type :: :text | :image | :combined

  @type t :: %__MODULE__{
          content: String.t() | nil,
          image_url: String.t() | nil,
          image_base64: String.t() | nil,
          input_type: input_type(),
          platform: String.t(),
          timing: integer(),
          input_metadata: map(),
          has_image: boolean(),
          request_id: String.t()
        }

  # Note: "threads" is accepted in input but canonicalized to "facebook"
  # These are the canonical platform names after normalization
  @canonical_platforms ["x", "linkedin", "instagram", "tiktok", "facebook"]
  # These are the accepted input values (including aliases)
  @valid_platforms [
    "x",
    "linkedin",
    "instagram",
    "tiktok",
    "facebook",
    "threads",
    "twitter",
    "fb"
  ]

  @doc """
  Creates a canonical input from request parameters.

  Automatically determines input_type based on available fields:
  - TEXT: Only content provided
  - IMAGE: Only image_url or image_base64 provided
  - COMBINED: Both content and image provided

  Supports legacy field names with deprecation handling.
  """
  def from_params(params, opts \\ []) do
    content = params["content"]

    # Handle image input with backward compatibility
    {image_url, image_base64, legacy_warning} = parse_image_inputs(params)

    # Canonicalize platform name (threads -> facebook)
    raw_platform = params["platform"] || "x"
    platform = Sparkline.Core.PlatformLimits.normalize_platform(raw_platform)
    timing = params["timing"] || "now"

    # Determine input type
    input_type = determine_input_type(content, image_url, image_base64)
    has_image = input_type in [:image, :combined]

    # Convert timing to hour
    timing_hour = timing_to_hour(timing)

    # Generate request ID
    request_id = Keyword.get(opts, :request_id, generate_request_id())

    # Build metadata - merge with any provided metadata
    # Store both raw and canonical platform for telemetry/debugging
    base_metadata = %{
      "platform" => platform,
      "raw_platform" => raw_platform,
      "current_hour" => timing_hour,
      "target_audience" => "professional",
      "content_goal" => "engagement",
      "simulation_iterations" => 1000,
      "target_archetypes" => ["builders", "managers"],
      "has_image" => has_image,
      "input_type" => to_string(input_type)
    }

    # Add legacy warning if present
    base_metadata =
      if legacy_warning do
        Map.put(base_metadata, "input_type_legacy", legacy_warning)
      else
        base_metadata
      end

    # Merge in any custom metadata from params
    custom_metadata = Map.get(params, "metadata", %{})
    input_metadata = Map.merge(base_metadata, custom_metadata)

    %__MODULE__{
      content: normalize_content(content),
      image_url: image_url,
      image_base64: image_base64,
      input_type: input_type,
      platform: platform,
      timing: timing_hour,
      input_metadata: input_metadata,
      has_image: has_image,
      request_id: request_id
    }
  end

  @doc """
  Determines if the input requires vision analysis.
  """
  def requires_vision?(%__MODULE__{input_type: type}) do
    type in [:image, :combined]
  end

  @doc """
  Determines if the input has text content.
  """
  def has_text?(%__MODULE__{input_type: type}) do
    type in [:text, :combined]
  end

  @doc """
  Gets the image source (URL or base64) if available.
  Returns {:url, url} or {:base64, data} or nil.
  """
  def get_image_source(%__MODULE__{image_url: url}) when is_binary(url), do: {:url, url}
  def get_image_source(%__MODULE__{image_base64: data}) when is_binary(data), do: {:base64, data}
  def get_image_source(_), do: nil

  @doc """
  Validates the input according to business rules.
  Enforces XOR constraint for image inputs.
  """
  def validate(%__MODULE__{input_type: :text, content: nil}), do: {:error, :invalid_content}
  def validate(%__MODULE__{input_type: :text, content: ""}), do: {:error, :invalid_content}

  def validate(%__MODULE__{input_type: :image, image_url: nil, image_base64: nil}) do
    {:error, :no_image_provided}
  end

  def validate(%__MODULE__{input_type: :image} = input) do
    case validate_image_xor(input) do
      {:ok, _} ->
        # Also validate platform
        if input.platform in @valid_platforms do
          {:ok, input}
        else
          {:error, :invalid_platform}
        end

      error ->
        error
    end
  end

  def validate(%__MODULE__{input_type: :combined, content: nil}), do: {:error, :invalid_content}
  def validate(%__MODULE__{input_type: :combined, content: ""}), do: {:error, :invalid_content}

  def validate(%__MODULE__{input_type: :combined, image_url: nil, image_base64: nil}) do
    {:error, :no_image_provided}
  end

  def validate(%__MODULE__{input_type: :combined} = input) do
    case validate_image_xor(input) do
      {:ok, _} ->
        # Continue with standard validation
        validate_content_and_platform(input)

      error ->
        error
    end
  end

  def validate(%__MODULE__{content: content} = input) when is_binary(content) do
    validate_content_and_platform(input)
  end

  def validate(%__MODULE__{platform: platform} = input) do
    # Platform should already be canonicalized by from_params/2
    if platform in @canonical_platforms do
      {:ok, input}
    else
      {:error, :invalid_platform}
    end
  end

  defp validate_content_and_platform(%__MODULE__{content: content, platform: platform} = input) do
    cond do
      is_binary(content) && String.length(content) > 10_000 ->
        {:error, :content_too_long}

      platform not in @canonical_platforms ->
        {:error, :invalid_platform}

      true ->
        {:ok, input}
    end
  end

  # Private functions

  defp parse_image_inputs(params) do
    cond do
      # Preferred: image_url and image_base64
      params["image_url"] || params["image_base64"] ->
        {params["image_url"], parse_base64(params["image_base64"]), nil}

      # Legacy: image_data (data URI)
      params["image_data"] ->
        case parse_data_uri(params["image_data"]) do
          {:ok, base64} ->
            {nil, base64, "image_data_deprecated"}

          {:error, _} ->
            {nil, nil, nil}
        end

      true ->
        {nil, nil, nil}
    end
  end

  defp parse_base64(nil), do: nil

  defp parse_base64(base64) when is_binary(base64) do
    # Validate it's valid base64 (not a data URI)
    if String.starts_with?(base64, "data:") do
      # Reject data URIs in image_base64 field
      nil
    else
      base64
    end
  end

  defp parse_data_uri(nil), do: {:error, :no_data}

  defp parse_data_uri(data) when is_binary(data) do
    if String.starts_with?(data, "data:image/") do
      # Extract base64 portion from data URI
      case String.split(data, ",", parts: 2) do
        [_header, base64] -> {:ok, base64}
        _ -> {:error, :invalid_data_uri}
      end
    else
      {:error, :not_data_uri}
    end
  end

  defp determine_input_type(content, image_url, image_base64) do
    has_content = is_binary(content) && String.trim(content) != ""
    has_image = is_binary(image_url) || is_binary(image_base64)

    cond do
      has_content && has_image -> :combined
      has_content -> :text
      has_image -> :image
      # Default fallback
      true -> :text
    end
  end

  defp validate_image_xor(%__MODULE__{image_url: url, image_base64: base64}) do
    cond do
      is_binary(url) && is_binary(base64) ->
        {:error, :image_url_and_base64_exclusive}

      is_binary(url) || is_binary(base64) ->
        {:ok, %{}}

      true ->
        {:error, :no_image_provided}
    end
  end

  defp normalize_content(nil), do: nil
  defp normalize_content(content) when is_binary(content), do: String.trim(content)
  defp normalize_content(_), do: nil

  defp timing_to_hour("morning"), do: 9
  defp timing_to_hour("evening"), do: 18
  defp timing_to_hour("now"), do: DateTime.utc_now().hour
  defp timing_to_hour(_), do: 14

  defp generate_request_id do
    "sparkline_" <>
      (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end
end
