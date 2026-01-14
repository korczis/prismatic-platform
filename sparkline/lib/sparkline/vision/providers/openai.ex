defmodule Sparkline.Vision.Providers.OpenAI do
  @moduledoc """
  OpenAI GPT-4V Vision provider implementation.

  Handles communication with OpenAI's vision API for image analysis.
  Tracks costs based on token usage and API response headers.
  """

  require Logger

  @api_base "https://api.openai.com/v1"
  @vision_model "gpt-4-vision-preview"
  @max_retries 3
  @retry_delay 1000

  # Token pricing (as of 2025)
  # $0.01 per 1K input tokens
  @input_token_price 0.01 / 1000
  # $0.03 per 1K output tokens
  @output_token_price 0.03 / 1000

  @doc """
  Analyze an image using OpenAI's GPT-4V model.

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
      messages: [
        %{
          role: "user",
          content: [
            %{
              type: "text",
              text: prompt
            },
            %{
              type: "image_url",
              image_url: %{
                url: "data:image/jpeg;base64,#{base64_image}",
                detail: opts[:detail] || "high"
              }
            }
          ]
        }
      ],
      max_tokens: opts[:max_tokens] || 500,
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

  defp make_request(body, api_key, retries_left) when retries_left > 0 do
    headers = [
      {"Authorization", "Bearer #{api_key}"},
      {"Content-Type", "application/json"}
    ]

    json_body = Jason.encode!(body)

    case Req.post("#{@api_base}/chat/completions",
           body: json_body,
           headers: headers,
           receive_timeout: 30_000
         ) do
      {:ok, %{status: 200, body: response_body, headers: headers}} ->
        {:ok, %{body: response_body, headers: headers}}

      {:ok, %{status: 429}} ->
        # Rate limit - retry with exponential backoff
        # Intentional delay for HTTP retry with exponential backoff
        # credo:disable-for-next-line Prismatic.Credo.Check.ProcessSleepInLib
        Process.sleep(@retry_delay * (4 - retries_left))
        make_request(body, api_key, retries_left - 1)

      {:ok, %{status: status, body: error_body}} ->
        Logger.error("OpenAI API error (#{status}): #{inspect(error_body)}")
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

  defp parse_response(%{body: body, headers: headers}) do
    # body may already be decoded by Req
    decoded_body =
      case body do
        body when is_binary(body) -> Jason.decode(body)
        body when is_map(body) -> {:ok, body}
      end

    case decoded_body do
      {:ok, %{"choices" => [%{"message" => %{"content" => content}} | _], "usage" => usage}} ->
        # Try to parse the content as JSON first (if model followed instructions)
        result =
          case Jason.decode(content) do
            {:ok, parsed} -> parsed
            {:error, _} -> parse_text_response(content)
          end

        cost = calculate_cost(usage)

        # Prioritize text_content field for text extraction
        extracted_text = result["text_content"] || result["text"] || ""

        {:ok,
         %{
           scene_description:
             result["scene_description"] || result["description"] || "Image analyzed",
           objects_detected: result["objects_detected"] || [],
           text_summary: extracted_text,
           # Ensure text_content field is present
           text_content: extracted_text,
           confidence: parse_confidence(result["confidence"]),
           cost: cost,
           provider: :openai,
           metadata: %{
             model: @vision_model,
             tokens_used: usage,
             processing_time_ms: extract_processing_time(headers),
             # For debugging
             raw_response_keys: Map.keys(result)
           }
         }}

      {:ok, data} ->
        Logger.warning("Unexpected OpenAI response format: #{inspect(data)}")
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
      "confidence" => 0.7
    }
  end

  defp extract_objects_from_text(text) do
    # Simple extraction of noun phrases that might be objects
    text
    |> String.downcase()
    |> String.split(~r/[,.\n]/)
    |> Enum.filter(&(String.length(&1) > 3))
    |> Enum.take(10)
  end

  defp extract_quoted_text(text) do
    # Extract text within quotes as potential OCR content
    ~r/"([^"]+)"/
    |> Regex.scan(text)
    |> Enum.map(&List.last/1)
    |> Enum.join(" ")
  end

  defp parse_confidence(nil), do: 0.8
  defp parse_confidence(conf) when is_number(conf), do: conf

  defp parse_confidence(conf) when is_binary(conf) do
    # Use safe coercion
    Sparkline.Util.Coerce.to_float(conf, 0.8)
  end

  defp parse_confidence(_), do: 0.8

  defp calculate_cost(%{"prompt_tokens" => input, "completion_tokens" => output}) do
    input * @input_token_price + output * @output_token_price
  end

  # Default cost estimate
  defp calculate_cost(_), do: 0.01

  defp extract_processing_time(headers) do
    # Look for processing time in headers (if provided)
    headers
    |> Enum.find(fn {key, _} -> String.downcase(key) == "x-processing-time-ms" end)
    |> case do
      {_, time} -> String.to_integer(time)
      nil -> 0
    end
  end

  defp get_api_key do
    System.get_env("OPENAI_API_KEY") || Application.get_env(:sparkline, :openai_api_key)
  end
end
