defmodule Sparkline.Vision.Providers.Anthropic do
  @moduledoc """
  Anthropic Claude Vision provider implementation.

  Handles communication with Anthropic's Claude API for image analysis.
  Tracks costs based on token usage and API response headers.
  """

  require Logger

  @api_base "https://api.anthropic.com/v1"
  @vision_model "claude-3-opus-20240229"
  @max_retries 3
  @retry_delay 1000

  # Token pricing (as of 2025)
  @input_token_price 0.015 / 1000    # $0.015 per 1K input tokens
  @output_token_price 0.075 / 1000   # $0.075 per 1K output tokens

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

  defp do_analyze(image_data, api_key, opts) do
    request_body = build_request(image_data, opts)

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

  defp default_prompt do
    """
    Please analyze this image comprehensively. Provide:
    1. A detailed description of what you see
    2. List of main objects or elements detected
    3. Any text visible in the image (perform OCR)
    4. Overall context and purpose of the image
    5. Your confidence level in the analysis

    Please format your response as JSON with these keys:
    - scene_description: detailed description of the scene
    - objects_detected: array of detected objects
    - text_content: any text found in the image
    - context: overall context or purpose
    - confidence: confidence score from 0.0 to 1.0
    """
  end

  defp detect_media_type(image_data) do
    # Simple magic byte detection for common formats
    case image_data do
      <<0xFF, 0xD8, 0xFF, _::binary>> -> "image/jpeg"
      <<0x89, 0x50, 0x4E, 0x47, _::binary>> -> "image/png"
      <<0x47, 0x49, 0x46, _::binary>> -> "image/gif"
      <<0x42, 0x4D, _::binary>> -> "image/bmp"
      _ -> "image/jpeg"  # Default fallback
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
                   receive_timeout: 60_000) do
      {:ok, %{status: 200, body: response_body, headers: headers}} ->
        {:ok, %{body: response_body, headers: headers}}

      {:ok, %{status: 429, headers: headers}} ->
        # Rate limit - check retry-after header
        retry_after = get_retry_after(headers)
        Process.sleep(retry_after || @retry_delay * (4 - retries_left))
        make_request(body, api_key, retries_left - 1)

      {:ok, %{status: status, body: error_body}} ->
        Logger.error("Anthropic API error (#{status}): #{inspect(error_body)}")
        {:error, {:api_error, status, error_body}}

      {:error, reason} ->
        Logger.error("HTTP request failed: #{inspect(reason)}")
        if retries_left > 1 do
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
    decoded_body = case body do
      body when is_binary(body) -> Jason.decode(body)
      body when is_map(body) -> {:ok, body}
    end

    case decoded_body do
      {:ok, %{"content" => [%{"text" => content} | _], "usage" => usage}} ->
        # Try to parse the content as JSON first
        result = case Jason.decode(content) do
          {:ok, parsed} -> parsed
          {:error, _} -> parse_text_response(content)
        end

        cost = calculate_cost(usage)

        {:ok, %{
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
      "confidence" => 0.75  # Default confidence for fallback parsing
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
    case Float.parse(conf) do
      {value, _} -> min(max(value, 0.0), 1.0)
      :error -> 0.85
    end
  end

  defp format_usage(%{"input_tokens" => input, "output_tokens" => output}) do
    %{
      input: input,
      output: output,
      total: input + output
    }
  end
  defp format_usage(_), do: %{input: 0, output: 0, total: 0}

  defp calculate_cost(%{"input_tokens" => input, "output_tokens" => output}) do
    (input * @input_token_price) + (output * @output_token_price)
  end
  defp calculate_cost(_), do: 0.008  # Default cost estimate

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
end