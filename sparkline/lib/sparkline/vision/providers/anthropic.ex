defmodule Sparkline.Vision.Providers.Anthropic do
  @moduledoc """
  Anthropic Claude Vision provider implementation.

  Handles communication with Anthropic's Claude API for image analysis.
  Tracks costs based on token usage and API response headers.
  """

  require Logger

  @api_base "https://api.anthropic.com/v1"
  @vision_model "claude-3-haiku-20240307"
  @max_retries 3
  @retry_delay 1000

  # Token pricing (as of 2025)
  # $0.015 per 1K input tokens
  @input_token_price 0.015 / 1000
  # $0.075 per 1K output tokens
  @output_token_price 0.075 / 1000

  @doc """
  Analyze an image using Anthropic's Claude Vision model.

  Returns scene description, detected objects, and extracted text with cost tracking.
  """
  @spec analyze(binary(), keyword()) :: {:ok, map()} | {:error, term()}
  def analyze(image_data, opts \\ []) do
    api_key = get_api_key()

    if is_nil(api_key) do
      {:error, :missing_api_key}
    else
      do_analyze(image_data, api_key, opts)
    end
  end

  @doc """
  Analyze image with standardized contract matching OpenAI provider.

  This is the PRIMARY interface for Perception pipeline integration.
  Returns Perception-compatible structure with proper text extraction.
  """
  @spec analyze_image(binary(), keyword()) :: {:ok, map()} | {:error, term()}
  def analyze_image(image_data, opts \\ []) do
    with {:ok, raw_result} <- analyze(image_data, opts),
         {:ok, standardized} <- standardize_result(raw_result) do
      {:ok, standardized}
    end
  end

  @doc """
  Analyze image directly from URL without downloading.

  This is the OPTIMIZED interface for Cloudinary URLs.
  Claude API fetches the image directly, eliminating server-side downloads.
  """
  @spec analyze_image_url(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def analyze_image_url(image_url, opts \\ []) do
    api_key = get_api_key()

    if is_nil(api_key) do
      {:error, :missing_api_key}
    else
      do_analyze_url(image_url, api_key, opts)
    end
  end

  defp do_analyze(image_data, api_key, opts) do
    request_body = build_request(image_data, opts)

    case make_request(request_body, api_key, @max_retries) do
      {:ok, response} ->
        parse_response(response)

      {:error, _reason} = error ->
        error
    end
  end

  defp do_analyze_url(image_url, api_key, opts) do
    request_body = build_request_url(image_url, opts)

    case make_request(request_body, api_key, @max_retries) do
      {:ok, response} ->
        parse_response(response)

      {:error, _reason} = error ->
        error
    end
  end

  defp build_request(image_data, opts) do
    base64_image = Base.encode64(image_data)
    prompt = opts[:prompt] || default_prompt()

    %{
      model: @vision_model,
      max_tokens: opts[:max_tokens] || 1024,
      messages: [
        %{
          role: "user",
          content: [
            %{
              type: "image",
              source: %{
                type: "base64",
                media_type: detect_media_type(image_data),
                data: base64_image
              }
            },
            %{
              type: "text",
              text: prompt
            }
          ]
        }
      ],
      temperature: opts[:temperature] || 0.7
    }
  end

  defp build_request_url(image_url, opts) do
    prompt = opts[:prompt] || default_prompt()

    %{
      model: @vision_model,
      max_tokens: opts[:max_tokens] || 1024,
      messages: [
        %{
          role: "user",
          content: [
            %{
              type: "image",
              source: %{
                type: "url",
                url: image_url
              }
            },
            %{
              type: "text",
              text: prompt
            }
          ]
        }
      ],
      temperature: opts[:temperature] || 0.7
    }
  end

  defp default_prompt do
    """
    Analyze this image with PRIMARY FOCUS on extracting ALL visible text.

    Your response must be JSON with the following structure:
    {
      "scene_description": "Brief description of what you see",
      "objects_detected": ["list", "of", "visible", "objects"],
      "text_content": "ALL text visible in the image - THIS IS CRITICAL",
      "context": "overall context/purpose of the image",
      "confidence": 0.85
    }

    CRITICAL TEXT EXTRACTION REQUIREMENTS:
    1. Extract EVERY piece of visible text, including:
       - Main text, headlines, titles
       - Body text, paragraphs, quotes
       - Captions, labels, annotations
       - Watermarks, credits, sources
       - Text overlays on images/memes
       - Small text, footnotes, disclaimers
       - Text in tables, charts, diagrams

    2. For memes and quote images:
       - Extract the COMPLETE message/quote
       - Include any attribution
       - Capture text overlays exactly as shown

    3. Preserve text structure:
       - Use newlines between distinct text blocks
       - Maintain relative positioning

    4. If any text is unclear:
       - Still extract what you can see
       - Mark unclear parts with [unclear]

    Remember: The text_content field is CRITICAL and must contain ALL visible text.
    """
  end

  defp detect_media_type(image_data) do
    # Simple magic byte detection for common formats
    case image_data do
      <<0xFF, 0xD8, 0xFF, _::binary>> -> "image/jpeg"
      <<0x89, 0x50, 0x4E, 0x47, _::binary>> -> "image/png"
      <<0x47, 0x49, 0x46, _::binary>> -> "image/gif"
      <<0x42, 0x4D, _::binary>> -> "image/bmp"
      # Default fallback
      _ -> "image/jpeg"
    end
  end

  defp make_request(body, api_key, retries_left) when retries_left > 0 do
    headers = [
      {"x-api-key", api_key},
      {"anthropic-version", "2023-06-01"},
      {"Content-Type", "application/json"}
    ]

    json_body = Jason.encode!(body)

    case Req.post("#{@api_base}/messages",
           body: json_body,
           headers: headers,
           receive_timeout: 60_000
         ) do
      {:ok, %{status: 200, body: response_body, headers: headers}} ->
        {:ok, %{body: response_body, headers: headers}}

      {:ok, %{status: 429, headers: headers}} ->
        # Rate limit - check retry-after header
        retry_after = get_retry_after(headers)
        # Intentional delay for HTTP retry with exponential backoff
        # credo:disable-for-next-line Prismatic.Credo.Check.ProcessSleepInLib
        Process.sleep(retry_after || @retry_delay * (4 - retries_left))
        make_request(body, api_key, retries_left - 1)

      {:ok, %{status: status, body: error_body}} ->
        Logger.error("Anthropic API error (#{status}): #{inspect(error_body)}")
        {:error, {:api_error, status, error_body}}

      {:error, reason} ->
        Logger.error("HTTP request failed: #{inspect(reason)}")

        if retries_left > 1 do
          # Intentional delay for HTTP retry
          # credo:disable-for-next-line Prismatic.Credo.Check.ProcessSleepInLib
          Process.sleep(@retry_delay)
          make_request(body, api_key, retries_left - 1)
        else
          {:error, {:http_error, reason}}
        end
    end
  end

  defp make_request(_, _, 0) do
    {:error, :max_retries_exceeded}
  end

  defp get_retry_after(headers) do
    headers
    |> Enum.find(fn {key, _} -> String.downcase(key) == "retry-after" end)
    |> case do
      {_, value} -> String.to_integer(value) * 1000
      nil -> nil
    end
  end

  defp parse_response(%{body: body, headers: headers}) do
    # body may already be decoded by Req
    decoded_body =
      case body do
        body when is_binary(body) -> Jason.decode(body)
        body when is_map(body) -> {:ok, body}
      end

    case decoded_body do
      {:ok, %{"content" => [%{"text" => content} | _], "usage" => usage}} ->
        # Try to parse the content as JSON first
        result =
          case Jason.decode(content) do
            {:ok, parsed} -> parsed
            {:error, _} -> parse_text_response(content)
          end

        cost = calculate_cost(usage)

        {:ok,
         %{
           scene_description: result["scene_description"] || result["description"],
           objects_detected: result["objects_detected"] || [],
           text_summary: result["text_content"] || result["text"],
           confidence: parse_confidence(result["confidence"]),
           cost: cost,
           provider: :anthropic,
           metadata: %{
             model: @vision_model,
             tokens_used: format_usage(usage),
             processing_time_ms: extract_processing_time(headers)
           }
         }}

      {:ok, data} ->
        Logger.warning("Unexpected Anthropic response format: #{inspect(data)}")
        {:error, :invalid_response_format}

      {:error, reason} ->
        {:error, {:json_decode_error, reason}}
    end
  end

  defp parse_text_response(text) do
    # Fallback parser for non-JSON responses
    %{
      "scene_description" => text,
      "objects_detected" => extract_objects_from_text(text),
      "text_content" => extract_quoted_text(text),
      # Default confidence for fallback parsing
      "confidence" => 0.75
    }
  end

  defp extract_objects_from_text(text) do
    # Extract potential object names from the text
    ~r/\b(?:image|photo|document|text|diagram|chart|table|figure|person|object|item)\b/i
    |> Regex.scan(text)
    |> Enum.map(&List.first/1)
    |> Enum.uniq()
    |> Enum.take(10)
  end

  defp extract_quoted_text(text) do
    # Extract text within quotes as potential OCR content
    ~r/"([^"]+)"|'([^']+)'/
    |> Regex.scan(text)
    |> Enum.map(fn matches -> Enum.find(tl(matches), &(&1 != nil)) end)
    |> Enum.filter(&(&1 != nil))
    |> Enum.join(" ")
  end

  defp parse_confidence(nil), do: 0.85
  defp parse_confidence(conf) when is_number(conf), do: conf

  defp parse_confidence(conf) when is_binary(conf) do
    # Use safe coercion and clamp to [0.0, 1.0]
    value = Sparkline.Util.Coerce.to_float(conf, 0.85)
    min(max(value, 0.0), 1.0)
  end

  defp parse_confidence(_), do: 0.85

  defp format_usage(%{"input_tokens" => input, "output_tokens" => output}) do
    %{
      input: input,
      output: output,
      total: input + output
    }
  end

  defp format_usage(_), do: %{input: 0, output: 0, total: 0}

  defp calculate_cost(%{"input_tokens" => input, "output_tokens" => output}) do
    input * @input_token_price + output * @output_token_price
  end

  # Default cost estimate
  defp calculate_cost(_), do: 0.008

  defp extract_processing_time(headers) do
    # Look for processing time in headers
    headers
    |> Enum.find(fn {key, _} ->
      String.downcase(key) in ["x-processing-time-ms", "x-compute-time-ms"]
    end)
    |> case do
      {_, time} -> String.to_integer(time)
      nil -> 0
    end
  end

  defp get_api_key do
    System.get_env("ANTHROPIC_API_KEY") || Application.get_env(:sparkline, :anthropic_api_key)
  end

  # Standardize result to match Perception pipeline contract
  defp standardize_result(raw_result) do
    # Extract text content with proper fallbacks
    extracted_text = raw_result[:text_summary] || raw_result[:text_content] || ""

    # Parse text into regions with confidence scores
    text_regions =
      if extracted_text != "" do
        extracted_text
        |> String.split("\n", trim: true)
        |> Enum.with_index()
        |> Enum.map(fn {line, index} ->
          %{
            text: String.trim(line),
            bbox: %{x: 0, y: index * 20, width: 100, height: 20},
            confidence: raw_result[:confidence] || 0.85
          }
        end)
        |> Enum.filter(fn region -> region.text != "" end)
      else
        []
      end

    # Calculate OCR confidence from vision confidence
    ocr_confidence = calculate_ocr_confidence(raw_result[:confidence])

    standardized = %{
      scene_description: raw_result[:scene_description] || "",
      extracted_text: extracted_text,
      text_regions: text_regions,
      ocr_confidence: ocr_confidence,
      vision_confidence: raw_result[:confidence] || 0.85,
      warnings: build_warnings(raw_result),
      # ENFORCEMENT: Always set provider as :anthropic (atom)
      provider: :anthropic,
      provenance: %{
        provider: "anthropic",
        mode: "llm",
        model: @vision_model,
        steps: [
          %{
            action: "vision_analysis",
            provider: "anthropic",
            cost: raw_result[:cost] || 0.0,
            timestamp: DateTime.utc_now()
          }
        ]
      },
      metadata:
        Map.merge(
          raw_result[:metadata] || %{},
          %{
            objects_detected: raw_result[:objects_detected] || [],
            has_extracted_text: extracted_text != "",
            text_regions_count: Enum.count(text_regions),
            budget_used: raw_result[:cost] || 0.0,
            # ENFORCEMENT: Add provider metadata
            vision_provider: "anthropic"
          }
        )
    }

    {:ok, standardized}
  end

  # Calculate OCR confidence as conservative estimate from vision confidence
  defp calculate_ocr_confidence(nil), do: 0.75

  defp calculate_ocr_confidence(vision_conf) when is_number(vision_conf) do
    # Conservative: OCR is slightly less confident than overall vision
    max(vision_conf * 0.9, 0.0) |> min(1.0)
  end

  defp calculate_ocr_confidence(_), do: 0.75

  # Build warnings list from analysis
  defp build_warnings(raw_result) do
    warnings = []

    # Add warning if low confidence
    warnings =
      if raw_result[:confidence] && raw_result[:confidence] < 0.7 do
        ["Low confidence analysis: #{Float.round(raw_result[:confidence], 2)}" | warnings]
      else
        warnings
      end

    # Add warning if no text extracted
    warnings =
      if !raw_result[:text_summary] || raw_result[:text_summary] == "" do
        ["No text extracted from image" | warnings]
      else
        warnings
      end

    warnings
  end
end
