defmodule PrismaticOsintSources.Adapters.Global.DuckDuckGo do
  @moduledoc """
  DuckDuckGo OSINT adapter for privacy-focused web search.

  DuckDuckGo Instant Answer API provides search results and
  instant answers without tracking users.

  ## Features

  - **Instant Answers**: Quick factual responses
  - **Web Search**: Standard search results
  - **Related Topics**: Topic exploration
  - **Definitions**: Dictionary and encyclopedia
  - **Privacy**: No user tracking

  ## API Documentation

  - https://duckduckgo.com/api
  - Rate Limits: Fair use (no official limits)

  ## Usage

      {:ok, state} = DuckDuckGo.init([])
      {:ok, findings} = DuckDuckGo.run("query terms", state)

  Note: DuckDuckGo's API is free and doesn't require authentication.
  However, it returns Instant Answers, not full web results.

  """

  @behaviour PrismaticOsintCore.Behaviours.Provider

  alias PrismaticOsintCore.Schemas.Finding
  alias PrismaticOsintCore.Infrastructure.RateLimiter

  require Logger

  @type state :: %{
          base_url: String.t(),
          timeout: non_neg_integer()
        }

  @default_base_url "https://api.duckduckgo.com"
  @default_timeout 30_000

  # ============================================================================
  # Provider Callbacks
  # ============================================================================

  @impl true
  @spec name() :: atom()
  def name, do: :duckduckgo

  @impl true
  @spec init(keyword()) :: {:ok, state()} | {:error, term()}
  @doc """
  Initializes  given opts.

    iex> PrismaticOsintSources.Adapters.Global.DuckDuckGo.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.DuckDuckGo.init([])
    result

    iex> PrismaticOsintSources.Adapters.Global.DuckDuckGo.init([])
    result
  """
  def init(opts) do
    {:ok,
     %{
       base_url: Keyword.get(opts, :base_url, @default_base_url),
       timeout: Keyword.get(opts, :timeout, @default_timeout)
     }}
  end

  @impl true
  @spec run(String.t() | map(), state()) :: {:ok, [Finding.t()]} | {:error, term()}
  @doc """
  Executes run.

    iex> PrismaticOsintSources.Adapters.Global.DuckDuckGo.run(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DuckDuckGo.run(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DuckDuckGo.run(arg_3, %{})
    result
  """
  def run(subject, state) do
    start_time = System.monotonic_time()

    result =
      with :ok <- RateLimiter.check_rate_limit("duckduckgo"),
           {:ok, query} <- parse_subject(subject),
           {:ok, data} <- instant_answer(query, state) do
        findings = build_findings(query, data)
        {:ok, findings}
      end

    emit_telemetry(result, start_time)
    result
  end

  # ============================================================================
  # Public API Functions
  # ============================================================================

  @doc """
  Get instant answer for a query.
  """
  @spec instant_answer(String.t(), state()) :: {:ok, map()} | {:error, term()}
  @doc """
  Executes instant answer.

    iex> PrismaticOsintSources.Adapters.Global.DuckDuckGo.instant_answer(arg_1, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DuckDuckGo.instant_answer(arg_2, %{})
    result

    iex> PrismaticOsintSources.Adapters.Global.DuckDuckGo.instant_answer(arg_3, %{})
    result
  """
  def instant_answer(query, state) do
    params = [
      {"q", query},
      {"format", "json"},
      {"no_html", "1"},
      {"skip_disambig", "1"}
    ]

    query_string = URI.encode_query(params)
    url = "#{state.base_url}/?#{query_string}"

    get_request(url, state)
  end

  # ============================================================================
  # Internal Functions
  # ============================================================================

  @spec get_request(String.t(), state()) :: {:ok, map()} | {:error, term()}
  defp get_request(url, state) do
    headers = [
      {~c"Accept", ~c"application/json"},
      {~c"User-Agent", ~c"PrismaticOSINT/1.0"}
    ]

    case :httpc.request(:get, {String.to_charlist(url), headers}, [timeout: state.timeout], []) do
      {:ok, {{_, 200, _}, _headers, body}} ->
        {:ok, Jason.decode!(List.to_string(body))}

      {:ok, {{_, 429, _}, _, _}} ->
        {:error, :rate_limited}

      {:ok, {{_, status, _}, _, body}} ->
        Logger.warning("DuckDuckGo API error: #{status} - #{body}")
        {:error, {:api_error, status}}

      {:error, reason} ->
        Logger.error("DuckDuckGo HTTP error: #{inspect(reason)}")
        {:error, {:http_error, reason}}
    end
  end

  # ============================================================================
  # Subject Parsing
  # ============================================================================

  @spec parse_subject(String.t() | map()) :: {:ok, String.t()} | {:error, term()}
  defp parse_subject(subject) when is_binary(subject) and byte_size(subject) > 0 do
    {:ok, subject}
  end

  defp parse_subject(%{query: query}), do: {:ok, query}
  defp parse_subject(_), do: {:error, :invalid_subject}

  # ============================================================================
  # Finding Generation
  # ============================================================================

  @spec build_findings(String.t(), map()) :: [Finding.t()]
  defp build_findings(query, data) do
    # Extract key fields
    abstract = Map.get(data, "Abstract", "")
    abstract_text = Map.get(data, "AbstractText", "")
    abstract_source = Map.get(data, "AbstractSource", "")
    abstract_url = Map.get(data, "AbstractURL", "")

    heading = Map.get(data, "Heading", "")
    answer = Map.get(data, "Answer", "")
    answer_type = Map.get(data, "AnswerType", "")

    definition = Map.get(data, "Definition", "")
    definition_source = Map.get(data, "DefinitionSource", "")

    # Related topics
    related_topics = Map.get(data, "RelatedTopics") || []

    topics =
      related_topics
      |> flatten_topics()
      |> Enum.take(10)
      |> Enum.map(fn topic ->
        %{
          text: Map.get(topic, "Text"),
          first_url: Map.get(topic, "FirstURL"),
          icon: get_in(topic, ["Icon", "URL"])
        }
      end)

    # Results
    results = Map.get(data, "Results") || []

    result_items =
      results
      |> Enum.take(10)
      |> Enum.map(fn r ->
        %{
          text: Map.get(r, "Text"),
          first_url: Map.get(r, "FirstURL")
        }
      end)

    # Determine result type
    result_type =
      cond do
        answer != "" -> :answer
        abstract_text != "" -> :abstract
        definition != "" -> :definition
        not Enum.empty?(topics) -> :related
        true -> :empty
      end

    [
      Finding.new(
        title: "DDG: #{heading || truncate(query, 40)}",
        snippet: build_snippet(result_type, abstract_text, answer, definition, topics),
        category: :information,
        risk_level: :low,
        confidence: 0.80,
        source_type: :search_engine,
        source_ref: "https://duckduckgo.com/?q=#{URI.encode(query)}",
        metadata: %{
          provider: "duckduckgo",
          query: query,
          result_type: result_type,
          heading: heading,
          abstract: abstract,
          abstract_text: abstract_text,
          abstract_source: abstract_source,
          abstract_url: abstract_url,
          answer: answer,
          answer_type: answer_type,
          definition: definition,
          definition_source: definition_source,
          related_topics: topics,
          results: result_items,
          image: Map.get(data, "Image"),
          entity: Map.get(data, "Entity"),
          type: Map.get(data, "Type")
        }
      )
    ]
  end

  @spec flatten_topics([map()]) :: [map()]
  defp flatten_topics(topics) do
    Enum.flat_map(topics, fn topic ->
      case Map.get(topic, "Topics") do
        nil -> [topic]
        nested when is_list(nested) -> nested
        _ -> [topic]
      end
    end)
  end

  @spec build_snippet(atom(), String.t(), String.t(), String.t(), [map()]) :: String.t()
  defp build_snippet(:answer, _abstract, answer, _def, _topics) do
    "Answer: #{truncate(answer, 200)}"
  end

  defp build_snippet(:abstract, abstract, _answer, _def, _topics) do
    truncate(abstract, 200)
  end

  defp build_snippet(:definition, _abstract, _answer, definition, _topics) do
    "Definition: #{truncate(definition, 200)}"
  end

  defp build_snippet(:related, _abstract, _answer, _def, topics) do
    topic_texts =
      topics
      |> Enum.take(3)
      |> Enum.map(fn t -> truncate(t.text || "", 50) end)
      |> Enum.join("; ")

    "Related: #{topic_texts}"
  end

  defp build_snippet(:empty, _abstract, _answer, _def, _topics) do
    "No instant answer available. Try web search for more results."
  end

  @spec truncate(String.t(), integer()) :: String.t()
  defp truncate(nil, _length), do: ""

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
      %{provider: :duckduckgo, result: status} |> Map.merge(metadata)
    )

    :ok
  end
end
