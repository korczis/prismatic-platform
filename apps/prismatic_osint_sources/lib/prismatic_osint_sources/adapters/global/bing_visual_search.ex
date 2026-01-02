defmodule PrismaticOsintSources.Adapters.Global.BingVisualSearch do
  @moduledoc """
  Bing Visual Search OSINT adapter for image intelligence.

  Bing Visual Search API provides image recognition, similar
  image discovery, and visual entity extraction.

  ## Features

  - **Similar Images**: Find visually similar images
  - **Entity Recognition**: Identify products, landmarks, celebrities
  - **Shopping**: Product matching and pricing
  - **Related Searches**: Visual context suggestions
  - **Text Extraction**: OCR from images

  ## API Documentation

  - https://docs.microsoft.com/en-us/azure/cognitive-services/bing-visual-search/
  - Rate Limits: Based on Azure subscription

  ## Usage

      {:ok, state} = BingVisualSearch.init(api_key: "your-key")
      {:ok, findings} = BingVisualSearch.run("https://example.com/image.jpg", state)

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

  @default_base_url "https://api.bing.microsoft.com/v7.0/images/visualsearch"
  @default_timeout 60_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :bing_visual_search

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.BingVisualSearch.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.BingVisualSearch.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.BingVisualSearch.init([])
    result
  """
  def init(opts) do
    api_key = Keyword.get(opts, :api_key) || System.get_env("BING_SEARCH_API_KEY")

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

    iex> PrismaticOsintSources.Adapters.Global.BingVisualSearch.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BingVisualSearch.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BingVisualSearch.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("bing_visual_search"),
           {:ok, image_url} <- parse_subject(subject),
           {:ok, data} <- visual_search(image_url, state) do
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
  Perform visual search on image URL.
  """
  @spec visual_search(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes visual search.

    iex> PrismaticOsintSources.Adapters.Global.BingVisualSearch.visual_search("https://example.com/1", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BingVisualSearch.visual_search("https://example.com/2", %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.BingVisualSearch.visual_search("https://example.com/3", %{})
    result
  """
  def visual_search(image_url, state) do
    # Bing Visual Search uses form data with knowledgeRequest
    knowledge_request = %{
      "imageInfo" => %{
        "url" => image_url
      }
    }

    post_visual_search(knowledge_request, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec post_visual_search(map(), state()) :: {:ok, map()} | {:error, term()}
  defp post_visual_search(knowledge_request, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"Ocp-Apim-Subscription-Key", String.to_charlist(state.api_key)},
      {~c"Content-Type", ~c"application/json"},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    body = Jason.encode!(%{"knowledgeRequest" => knowledge_request})

    case :httpc.request(
           :post,
           {String.to_charlist(state.base_url), headers, ~c"application/json", body},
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
        Logger.warning("Bing Visual Search API error: #{status} - #{resp_body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("Bing Visual Search HTTP error: #{inspect(reason)}")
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
    tags = Map.get(data, "tags") || []

    # Extract visual entities
    entities = extract_entities(tags)

    # Extract similar images
    similar_images = extract_similar_images(tags)

    # Extract related searches
    related_searches = extract_related_searches(tags)

    # Extract products
    products = extract_products(tags)

    [
      Finding.new(
        title: "Bing Visual: #{truncate(image_url, 40)} - #{length(entities)} entities",
        snippet: build_snippet(entities, similar_images, products),
        category: :technical,
        risk_level: :low,
        confidence: 0.88,
        source_type: :search_engine,
        source_ref: "https://www.bing.com/visualsearch",
        metadata: %{
          provider: "bing_visual_search",
          image_url: image_url,
          entities: Enum.take(entities, 20),
          entity_count: length(entities),
          similar_images: Enum.take(similar_images, 20),
          similar_count: length(similar_images),
          related_searches: related_searches,
          products: Enum.take(products, 10),
          product_count: length(products)
        }
      )
    ]
  end

  @spec extract_entities([map()]) :: [map()]
  defp extract_entities(tags) do
    tags
    |> Enum.flat_map(fn tag ->
      actions = Map.get(tag, "actions") || []

      actions
      |> Enum.filter(fn a -> Map.get(a, "actionType") == "Entity" end)
      |> Enum.flat_map(fn a ->
        data = Map.get(a, "data") || %{}
        entities = Map.get(data, "entities") || [data]

        Enum.map(entities, fn e ->
          %{
            name: Map.get(e, "name"),
            description: Map.get(e, "description"),
            web_search_url: Map.get(e, "webSearchUrl"),
            entity_type: get_in(e, ["entityPresentationInfo", "entityTypeHints"]) || []
          }
        end)
      end)
    end)
    |> Enum.filter(fn e -> e.name end)
  end

  @spec extract_similar_images([map()]) :: [map()]
  defp extract_similar_images(tags) do
    tags
    |> Enum.flat_map(fn tag ->
      actions = Map.get(tag, "actions") || []

      actions
      |> Enum.filter(fn a -> Map.get(a, "actionType") == "VisualSearch" end)
      |> Enum.flat_map(fn a ->
        data = Map.get(a, "data") || %{}
        images = Map.get(data, "value") || []

        Enum.map(images, fn img ->
          %{
            name: Map.get(img, "name"),
            content_url: Map.get(img, "contentUrl"),
            host_page_url: Map.get(img, "hostPageUrl"),
            width: Map.get(img, "width"),
            height: Map.get(img, "height")
          }
        end)
      end)
    end)
  end

  @spec extract_related_searches([map()]) :: [String.t()]
  defp extract_related_searches(tags) do
    tags
    |> Enum.flat_map(fn tag ->
      actions = Map.get(tag, "actions") || []

      actions
      |> Enum.filter(fn a -> Map.get(a, "actionType") == "RelatedSearches" end)
      |> Enum.flat_map(fn a ->
        data = Map.get(a, "data") || %{}
        searches = Map.get(data, "value") || []
        Enum.map(searches, fn s -> Map.get(s, "text") end)
      end)
    end)
    |> Enum.filter(& &1)
  end

  @spec extract_products([map()]) :: [map()]
  defp extract_products(tags) do
    tags
    |> Enum.flat_map(fn tag ->
      actions = Map.get(tag, "actions") || []

      actions
      |> Enum.filter(fn a -> Map.get(a, "actionType") == "ProductVisualSearch" end)
      |> Enum.flat_map(fn a ->
        data = Map.get(a, "data") || %{}
        products = Map.get(data, "value") || []

        Enum.map(products, fn p ->
          %{
            name: Map.get(p, "name"),
            price: get_in(p, ["offers", Access.at(0), "price"]),
            currency: get_in(p, ["offers", Access.at(0), "priceCurrency"]),
            seller: get_in(p, ["offers", Access.at(0), "seller", "name"]),
            url: Map.get(p, "hostPageUrl")
          }
        end)
      end)
    end)
  end

  @spec build_snippet([map()], [map()], [map()]) :: String.t()
  defp build_snippet(entities, similar_images, products) do
    entity_str =
      entities
      |> Enum.take(3)
      |> Enum.map(& &1.name)
      |> Enum.join(", ")

    product_str =
      if Enum.empty?(products), do: "No products", else: "#{length(products)} products found"

    """
    Entities: #{entity_str}
    Similar images: #{length(similar_images)}
    #{product_str}
    """
    |> String.trim()
  end

  @spec truncate(String.t(), integer()) :: String.t()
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
      %{provider: :bing_visual_search, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
