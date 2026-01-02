defmodule PrismaticOsintSources.Adapters.Global.GoogleVision do
  @moduledoc """
  Google Vision OSINT adapter for image intelligence.

  Google Cloud Vision API provides comprehensive image
  analysis including labels, faces, text, and web detection.

  ## Features

  - **Label Detection**: Identify objects and concepts
  - **Face Detection**: Detect faces and emotions
  - **Text Detection**: OCR for images
  - **Web Detection**: Find similar images online
  - **Safe Search**: Content moderation

  ## API Documentation

  - https://cloud.google.com/vision/docs
  - Rate Limits: 1800 requests/minute

  ## Usage

      {:ok, state} = GoogleVision.init(api_key: "your-key")
      {:ok, findings} = GoogleVision.run("https://example.com/image.jpg", state)

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          api_key: String.t(),
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://vision.googleapis.com/v1"
  @default_timeout 60_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :google_vision

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.GoogleVision.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleVision.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleVision.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("GOOGLE_VISION_API_KEY")

    if is_nil(api_key) or api_key == "" do
      {:error, :missing_api_key}
    else
      {:ok,
       %{
         api_key: api_key,
         base_url: Keyword.get(opts, :base_url, @default_base_url),
         timeout: Keyword.get(opts, :timeout, @default_timeout)
       }}
    end
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.GoogleVision.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleVision.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleVision.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("google_vision"),
           {:ok, image_url} <- parse_subject(subject),
           {:ok, data} <- analyze_image(image_url, state) do
        findings = build_findings(image_url, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Analyze image with multiple detection types.
  """
  @spec analyze_image(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes analyze image.

    iex> PrismaticOsintSources.Adapters.Global.GoogleVision.analyze_image("https://example.com/1", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleVision.analyze_image("https://example.com/2", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.GoogleVision.analyze_image("https://example.com/3", %{})
    result
  """
  def analyze_image(image_url, state) do
    url = "#{state.base_url}/images:annotate?key=#{state.api_key}"

    body = %{
      "requests" => [
        %{
          "image" => %{"source" => %{"imageUri" => image_url}},
          "features" => [
            %{"type" => "LABEL_DETECTION", "maxResults" => 20},
            %{"type" => "FACE_DETECTION", "maxResults" => 10},
            %{"type" => "TEXT_DETECTION"},
            %{"type" => "WEB_DETECTION", "maxResults" => 20},
            %{"type" => "SAFE_SEARCH_DETECTION"}
          ]
        }
      ]
    }

    post_request(url, body, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec post_request(String.t(), map(), state()) :: {:ok, map()} | {:error, term()}
  defp post_request(url, body, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"Content-Type", ~c"application/json"},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    body_json = Jason.encode!(body)

    case :httpc.request(
           :post,
           {String.to_charlist(url), headers, ~c"application/json", body_json},
           [timeout: state.timeout],
           []
         ) do
      {:ok, {{_, 200, _}, _headers, resp_body}} ->
        {:ok, Jason.decode!(List.to_string(resp_body))}

      {:ok, {{_, 401, _}, _, _}} ->
        {:error, :unauthorized}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, resp_body}} ->
        Logger.warning("Google Vision API error: #{status} - #{resp_body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Google Vision HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) do
    if String.starts_with?(subject, "http") do
      {:ok, subject}
    else
      {:error, :invalid_url}
    end
  end

  defp parse_subject(%{url: url}), do: parse_subject(url)
  defp parse_subject(%{image_url: url}), do: parse_subject(url)
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(image_url, data) do
    responses = Map.get(data, "responses") || []
    response = List.first(responses) || %{}

    labels = Map.get(response, "labelAnnotations") || []
    faces = Map.get(response, "faceAnnotations") || []
    text = Map.get(response, "textAnnotations") || []
    web = Map.get(response, "webDetection") || %{}
    safe_search = Map.get(response, "safeSearchAnnotation") || %{}

    # Extract top labels
    top_labels =
      labels
      |> Enum.take(5)
      |> Enum.map(&Map.get(&1, "description"))

    # Extract detected text
    full_text =
      case text do
        [first | _] -> Map.get(first, "description")
        _ -> nil
      end

    # Web entities
    web_entities = Map.get(web, "webEntities") || []
    web_pages = Map.get(web, "pagesWithMatchingImages") || []

    [
      Finding.new(
        title: "Vision: #{truncate(image_url, 40)} - #{length(labels)} labels",
        snippet: build_snippet(top_labels, length(faces), full_text, safe_search),
        category: :technical,
        risk_level: assess_safe_search(safe_search),
        confidence: 0.92,
        source_type: :tech_analysis,
        source_ref: "https://cloud.google.com/vision",
        metadata: %{
          provider: "google_vision",
          image_url: image_url,
          labels:
            labels
            |> Enum.map(fn l ->
              %{
                description: Map.get(l, "description"),
                score: Map.get(l, "score"),
                topicality: Map.get(l, "topicality")
              }
            end),
          face_count: length(faces),
          faces:
            faces
            |> Enum.take(5)
            |> Enum.map(fn f ->
              %{
                joy: Map.get(f, "joyLikelihood"),
                sorrow: Map.get(f, "sorrowLikelihood"),
                anger: Map.get(f, "angerLikelihood"),
                surprise: Map.get(f, "surpriseLikelihood"),
                headwear: Map.get(f, "headwearLikelihood")
              }
            end),
          text: truncate(full_text, 1000),
          text_detected: not is_nil(full_text),
          web_entities:
            web_entities
            |> Enum.take(10)
            |> Enum.map(fn e ->
              %{
                entity_id: Map.get(e, "entityId"),
                description: Map.get(e, "description"),
                score: Map.get(e, "score")
              }
            end),
          matching_pages_count: length(web_pages),
          matching_pages: Enum.take(web_pages, 10) |> Enum.map(&Map.get(&1, "url")),
          safe_search: safe_search
        }
      )
    ]
  end

  @spec build_snippet([String.t()], integer(), String.t() | nil, map()) :: String.t()
  defp build_snippet(labels, face_count, text, safe_search) do
    labels_str = Enum.join(labels, ", ")
    face_str = if face_count > 0, do: "#{face_count} faces detected", else: "No faces"
    text_str = if text, do: "Text detected", else: "No text"

    adult = Map.get(safe_search, "adult", "UNKNOWN")
    violence = Map.get(safe_search, "violence", "UNKNOWN")

    safety_str =
      if adult in ["LIKELY", "VERY_LIKELY"] or violence in ["LIKELY", "VERY_LIKELY"] do
        "⚠️ Flagged content"
      else
        "✅ Safe"
      end

    """
    Labels: #{labels_str}
    #{face_str} | #{text_str}
    Safety: #{safety_str}
    """
    |> String.trim()
  end

  @spec assess_safe_search(map()) :: atom()
  defp assess_safe_search(safe_search) do
    adult = Map.get(safe_search, "adult", "UNKNOWN")
    violence = Map.get(safe_search, "violence", "UNKNOWN")

    cond do
      adult in ["VERY_LIKELY"] or violence in ["VERY_LIKELY"] -> :critical
      adult in ["LIKELY"] or violence in ["LIKELY"] -> :high
      adult in ["POSSIBLE"] or violence in ["POSSIBLE"] -> :medium
      true -> :low
    end
  end

  @spec truncate(String.t() | nil, integer()) :: String.t() | nil
  defp truncate(nil, _length), do: nil

  defp truncate(string, length) do
    if String.length(string) > length do
      String.slice(string, 0, length) <> "..."
    else
      string
    end
  end

  # ============================================================================
  # Telemetry
  # ============================================================================

  @spec emit_telemetry(term(), integer()) :: :ok
  defp emit_telemetry(result, start_time) do
    duration = System.monotonic_time() - start_time

    {status, metadata} =
      case result do
        {:ok, findings} -> {:success, %{findings_count: length(findings)}}
        {:error, reason} -> {:error, %{error_reason: inspect(reason)}}
      end

    :telemetry.execute(
      [:prismatic, :osint, :provider, :run],
      %{duration: duration},
      %{provider: :google_vision, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
