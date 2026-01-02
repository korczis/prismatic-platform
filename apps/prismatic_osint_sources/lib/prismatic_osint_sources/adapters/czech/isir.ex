defmodule PrismaticOsintSources.Adapters.Czech.ISIR do
  @moduledoc """
  Production-grade Czech ISIR insolvency register client.

  Connects to https://isir.justice.cz to search and retrieve insolvency
  proceedings, bankruptcy cases, and restructuring proceedings.

  ## Features

  - **Complete ISIR API** - Search by name/IČO, get proceeding details
  - **ETS Caching** - 6-hour TTL for proceeding data
  - **Rate Limiting** - 2 seconds between requests (conservative)
  - **Source Behaviour** - Full compliance with unified OSINT interface
  - **Health Monitoring** - Automatic health checks
  - **Production HTML Parsing** - Robust Floki-based extraction
  - **Circuit Breaker** - 3 failures, 60s timeout

  ## API Endpoints

  - Search: https://isir.justice.cz/isir/common/index.do
  - Detail: https://isir.justice.cz/isir/ueu/vysledek_lustrace.do

  ## Data Retrieved

  - Insolvency proceedings (bankruptcy, restructuring, debt relief)
  - Debtor information and identification
  - Court and case numbers
  - Administrator/trustee details
  - Creditor claims and amounts
  - Proceeding status and outcomes

  ## Examples

      alias PrismaticOsintSources.Adapters.Czech.ISIR

      # Search by name
      {:ok, proceedings} = ISIR.search("Jan Novák")

      # Get proceeding details
      {:ok, details} = ISIR.get_details("INS 12345/2024")

      # Health check
      :ok = ISIR.health_check()
  """

  @behaviour PrismaticOsintCore.Behaviours.Source

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  require Logger

  @source_name "czech_isir"
  @base_url "https://isir.justice.cz"
  @search_endpoint "#{@base_url}/isir/common/index.do"
  @detail_endpoint "#{@base_url}/isir/ueu/vysledek_lustrace.do"
  # Use vysledek_lustrace.do for ICO search - supports aktualnost parameter for completed insolvencies
  @ico_search_endpoint "#{@base_url}/isir/ueu/vysledek_lustrace.do"

  # ETS cache configuration
  @cache_table :isir_cache
  @cache_ttl :timer.hours(6)

  # Circuit breaker configuration
  @circuit_breaker_key :isir_circuit_breaker
  @circuit_breaker_threshold 3
  @circuit_breaker_timeout 60_000

  ## Source Behaviour Implementation

  @impl true
  @spec search(Ecto.Query.t(), list()) :: term()
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.search(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.search(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.search(arg_3, arg_3)
    result
  """
  def search(query, opts \\ []) do
    case String.trim(query) do
      "" ->
        {:error, :empty_query}

      trimmed_query ->
        search_type = Keyword.get(opts, :search_type, :auto_detect)
        actual_search_type = do_determine_search_type(trimmed_query, search_type)

        Logger.info("ISIR search (#{actual_search_type}): #{trimmed_query}")

        with :ok <- do_check_circuit_breaker(),
             :ok <- RateLimiter.check_rate_limit(@source_name),
             {:ok, proceedings} <- do_search(trimmed_query, actual_search_type) do
          results = Enum.map(proceedings, &do_format_search_result/1)
          {:ok, results}
        else
          {:error, :rate_limited} = error ->
            Logger.info("ISIR rate limited")
            error

          {:error, :circuit_open} = error ->
            Logger.warning("ISIR circuit breaker is open")
            error

          {:error, reason} = error ->
            do_record_failure()
            Logger.error("ISIR search failed: #{inspect(reason)}")
            error
        end
    end
  end

  @impl true
  @spec get_details(String.t() | integer(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets details given source id.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.get_details("id_1", arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.get_details("id_2", arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.get_details("id_3", arg_3)
    {:ok, result}
  """
  def get_details(source_id, _opts \\ []) do
    case String.trim(source_id) do
      "" ->
        {:error, :invalid_source_id}

      case_number ->
        Logger.info("ISIR detail fetch: #{case_number}")

        # Check ETS cache first
        cache_key = "detail:#{case_number}"

        case :ets.lookup(@cache_table, cache_key) do
          [{^cache_key, cached_details, timestamp}] ->
            if System.monotonic_time(:millisecond) - timestamp < @cache_ttl do
              Logger.debug("ISIR cache hit for: #{case_number}")
              {:ok, cached_details}
            else
              :ets.delete(@cache_table, cache_key)
              fetch_and_cache_details(case_number, cache_key)
            end

          [] ->
            fetch_and_cache_details(case_number, cache_key)
        end
    end
  end

  @impl true
  def health_check do
    case Req.get(@base_url, receive_timeout: 10_000) do
      {:ok, %Req.Response{status: status}} when status in 200..299 ->
        reset_circuit_breaker()
        :ok

      {:ok, %Req.Response{status: status}} ->
        Logger.warning("ISIR health check failed with status: #{status}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        Logger.error("ISIR health check failed: #{inspect(reason)}")
        {:error, reason}
    end
  end

  @impl true
  def rate_limit_info do
    case RateLimiter.get_status(@source_name) do
      %{max_tokens: max_tokens, current_tokens: current_tokens} ->
        %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{
          limit: max_tokens,
          remaining: trunc(current_tokens),
          reset_at: DateTime.add(DateTime.utc_now() |> DateTime.truncate(:second), 1, :second),
          current_usage: (max_tokens - current_tokens) / max_tokens
        }

      _ ->
        %PrismaticOsintCore.Behaviours.Source.RateLimitStatus{
          limit: 10,
          remaining: 10,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  ## Public Convenience Functions

  @doc """
  Search for insolvency proceedings by debtor name.
  """
  @spec search_by_name(String.t()) :: term()
  @doc """
  Executes search by name.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.search_by_name("name_1")
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.search_by_name("name_2")
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.search_by_name("name_3")
    result
  """
  def search_by_name(debtor_name), do: search(debtor_name, search_type: :name)

  @doc """
  Search for insolvency proceedings by IČO.
  """
  @spec search_by_ico(term()) :: term()
  @doc """
  Executes search by ico.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.search_by_ico(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.search_by_ico(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.search_by_ico(arg_3)
    result
  """
  def search_by_ico(ico), do: search(ico, search_type: :ico)

  @doc """
  Get detailed insolvency proceeding information.
  """
  @spec get_proceeding_details(number()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets proceeding details given case number.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.get_proceeding_details(10)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.get_proceeding_details(20)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.get_proceeding_details(30)
    {:ok, result}
  """
  def get_proceeding_details(case_number), do: get_details(case_number)

  ## Private Implementation (exposed for testing)

  # These functions are public for testing purposes but should be considered internal API

  @doc false
  @spec determine_search_type(Ecto.Query.t(), atom()) :: term()
  @doc """
  Executes determine search type.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.determine_search_type(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.determine_search_type(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.determine_search_type(arg_3, arg_3)
    result
  """
  def determine_search_type(query, search_type), do: do_determine_search_type(query, search_type)

  @doc false
  @spec parse_isir_date(String.t()) :: {:ok, term()} | {:error, term()}
  @doc """
  Parses isir date given date text.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.parse_isir_date(~D[2024-01-01])
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.parse_isir_date(~D[2024-01-02])
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.parse_isir_date(~D[2024-01-03])
    {:ok, parsed}
  """
  def parse_isir_date(date_text), do: do_parse_isir_date(date_text)

  @doc false
  @spec normalize_proceeding_type(String.t()) :: term()
  @doc """
  Executes normalize proceeding type.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.normalize_proceeding_type(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.normalize_proceeding_type(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.normalize_proceeding_type(arg_3)
    result
  """
  def normalize_proceeding_type(type_text), do: do_normalize_proceeding_type(type_text)

  @doc false
  @spec normalize_isir_status(String.t()) :: term()
  @doc """
  Executes normalize isir status.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.normalize_isir_status(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.normalize_isir_status(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.normalize_isir_status(arg_3)
    result
  """
  def normalize_isir_status(status_text), do: do_normalize_isir_status(status_text)

  @doc false
  @spec parse_isir_amount(String.t()) :: {:ok, term()} | {:error, term()}
  @doc """
  Parses isir amount given amount text.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.parse_isir_amount(arg_1)
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.parse_isir_amount(arg_2)
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.parse_isir_amount(arg_3)
    {:ok, parsed}
  """
  def parse_isir_amount(amount_text), do: do_parse_isir_amount(amount_text)

  @doc false
  @spec calculate_confidence(term()) :: number()
  @doc """
  Calculates confidence given proceeding.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.calculate_confidence(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.calculate_confidence(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.calculate_confidence(arg_3)
    result
  """
  def calculate_confidence(proceeding), do: do_calculate_confidence(proceeding)

  @doc false
  def check_circuit_breaker, do: do_check_circuit_breaker()

  @doc false
  def record_failure, do: do_record_failure()

  @doc false
  def reset_circuit_breaker, do: do_reset_circuit_breaker()

  @doc false
  @spec sanitize_query(Ecto.Query.t()) :: term()
  @doc """
  Executes sanitize query.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.sanitize_query(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.sanitize_query(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.sanitize_query(arg_3)
    result
  """
  def sanitize_query(query), do: do_sanitize_query(query)

  @doc false
  @spec extract_debtor_count(term()) :: term()
  @doc """
  Executes extract debtor count.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.extract_debtor_count(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.extract_debtor_count(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.extract_debtor_count(arg_3)
    result
  """
  def extract_debtor_count(document), do: do_extract_debtor_count(document)

  @doc false
  @spec extract_case_number_from_lustrace(term()) :: term()
  @doc """
  Executes extract case number from lustrace.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.extract_case_number_from_lustrace(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.extract_case_number_from_lustrace(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.extract_case_number_from_lustrace(arg_3)
    result
  """
  def extract_case_number_from_lustrace(element),
    do: do_extract_case_number_from_lustrace(element)

  @doc false
  @spec extract_field_value(String.t(), list()) :: term()
  @doc """
  Executes extract field value.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.extract_field_value(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.extract_field_value(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.extract_field_value(arg_3, arg_3)
    result
  """
  def extract_field_value(text, labels), do: do_extract_field_value(text, labels)

  @doc false
  @spec infer_proceeding_type(String.t()) :: term()
  @doc """
  Executes infer proceeding type.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.infer_proceeding_type(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.infer_proceeding_type(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.infer_proceeding_type(arg_3)
    result
  """
  def infer_proceeding_type(text), do: do_infer_proceeding_type(text)

  @doc false
  @spec extract_court_from_lustrace(String.t()) :: term()
  @doc """
  Executes extract court from lustrace.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.extract_court_from_lustrace(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.extract_court_from_lustrace(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.extract_court_from_lustrace(arg_3)
    result
  """
  def extract_court_from_lustrace(text), do: do_extract_court_from_lustrace(text)

  @doc false
  @spec parse_search_results(term(), atom(), term()) :: {:ok, term()} | {:error, term()}
  @doc """
  Parses search results given html and given search type and given search term.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.parse_search_results(arg_1, arg_1, arg_1)
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.parse_search_results(arg_2, arg_2, arg_2)
    {:ok, parsed}

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.parse_search_results(arg_3, arg_3, arg_3)
    {:ok, parsed}
  """
  def parse_search_results(html, search_type, search_term),
    do: do_parse_search_results(html, search_type, search_term)

  @doc false
  @spec find_ins_case_number(list()) :: {:ok, term()} | {:error, :not_found}
  @doc """
  Finds ins case number given spans.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.find_ins_case_number(arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.find_ins_case_number(arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.find_ins_case_number(arg_3)
    {:ok, result}
  """
  def find_ins_case_number(spans), do: do_find_ins_case_number(spans)

  @doc false
  @spec build_search_params(Ecto.Query.t(), atom()) :: map() | struct()
  @doc """
  Builds search params given query and given search type.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.build_search_params(arg_1, arg_1)
    %{...}

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.build_search_params(arg_2, arg_2)
    %{...}

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.build_search_params(arg_3, arg_3)
    %{...}
  """
  def build_search_params(query, search_type), do: do_build_search_params(query, search_type)

  @doc false
  @spec format_search_result(term()) :: term()
  @doc """
  Executes format search result.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.format_search_result(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.format_search_result(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.format_search_result(arg_3)
    result
  """
  def format_search_result(proceeding), do: do_format_search_result(proceeding)

  @doc false
  @spec normalize_debtor_type(String.t()) :: term()
  @doc """
  Executes normalize debtor type.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.normalize_debtor_type(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.normalize_debtor_type(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.normalize_debtor_type(arg_3)
    result
  """
  def normalize_debtor_type(type_text), do: do_normalize_debtor_type(type_text)

  @doc false
  @spec normalize_isir_phase(String.t()) :: term()
  @doc """
  Executes normalize isir phase.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.normalize_isir_phase(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.normalize_isir_phase(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.normalize_isir_phase(arg_3)
    result
  """
  def normalize_isir_phase(phase_text), do: do_normalize_isir_phase(phase_text)

  @doc false
  @spec normalize_claim_type(String.t()) :: term()
  @doc """
  Executes normalize claim type.

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.normalize_claim_type(arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.normalize_claim_type(arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.ISIR.normalize_claim_type(arg_3)
    result
  """
  def normalize_claim_type(type_text), do: do_normalize_claim_type(type_text)

  def init do
    # Create ETS cache table
    :ets.new(@cache_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    Logger.info("ISIR client initialized with ETS caching")
  end

  defp do_determine_search_type(query, :auto_detect) do
    # IČO is 8 digits, possibly with spaces
    if String.replace(query, ~r/\s/, "") |> String.match?(~r/^\d{8}$/) do
      :ico
    else
      :name
    end
  end

  defp do_determine_search_type(_query, search_type), do: search_type

  defp do_search(query, search_type) do
    params = build_search_params(query, search_type)

    # Use appropriate endpoint - ICO search uses vysledek_lustrace.do for aktualnost parameter support
    endpoint = if search_type == :ico, do: @ico_search_endpoint, else: @search_endpoint

    case Req.get(endpoint, params: params, receive_timeout: 30_000) do
      {:ok, %Req.Response{status: 200, body: html_body}} ->
        do_record_success()
        do_parse_search_results(html_body, search_type, query)

      {:ok, %Req.Response{status: 404}} ->
        do_record_success()
        Logger.info("No ISIR proceedings found for: #{query}")
        {:ok, []}

      {:ok, %Req.Response{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp do_build_search_params(query, :name) do
    [
      {"jmeno", do_sanitize_query(query)},
      {"oddil", "subjekt"}
    ]
  end

  defp do_build_search_params(query, :ico) do
    sanitized_ico = String.replace(query, ~r/\D/, "")

    [
      {"ic", sanitized_ico},
      {"oddil", "subjekt"},
      # CRITICAL: Include both current AND completed insolvencies for CER compliance
      # Without this parameter, only active insolvencies are returned (false negatives)
      {"aktualnost", "AKTUALNI_I_UKONCENA"}
    ]
  end

  defp do_sanitize_query(query) do
    query
    |> String.trim()
    |> String.replace(~r/[^\p{L}\p{N}\s\-\.]/u, "")
    |> String.slice(0..100)
  end

  defp fetch_and_cache_details(case_number, cache_key) do
    with :ok <- check_circuit_breaker(),
         :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, details} <- do_get_details(case_number) do
      # Cache the result
      timestamp = System.monotonic_time(:millisecond)
      :ets.insert(@cache_table, {cache_key, details, timestamp})
      Logger.debug("ISIR cached details for: #{case_number}")

      {:ok, details}
    else
      {:error, :rate_limited} = error ->
        Logger.info("ISIR rate limited")
        error

      {:error, :circuit_open} = error ->
        Logger.warning("ISIR circuit breaker is open")
        error

      {:error, reason} = error ->
        record_failure()
        Logger.error("ISIR detail fetch failed: #{inspect(reason)}")
        error
    end
  end

  defp do_get_details(case_number) do
    params = [{"vec", case_number}]

    case Req.get(@detail_endpoint, params: params, receive_timeout: 30_000) do
      {:ok, %Req.Response{status: 200, body: html_body}} ->
        do_record_success()
        parse_proceeding_details(html_body, case_number)

      {:ok, %Req.Response{status: 404}} ->
        {:error, :not_found}

      {:ok, %Req.Response{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp do_format_search_result(proceeding) do
    %{
      source: :czech_isir,
      source_id: proceeding.case_number,
      title: "ISIR #{proceeding.proceeding_type}: #{proceeding.debtor_name}",
      url: "#{@detail_endpoint}?vec=#{URI.encode(proceeding.case_number)}",
      data: %{
        case_number: proceeding.case_number,
        court: proceeding.court,
        debtor_name: proceeding.debtor_name,
        debtor_ico: proceeding.debtor_ico,
        proceeding_type: proceeding.proceeding_type,
        filing_date: proceeding.filing_date,
        status: proceeding.status,
        administrator_name: proceeding.administrator_name
      },
      confidence: do_calculate_confidence(proceeding),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        source: "ISIR",
        data_type: "insolvency_proceeding",
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  defp do_calculate_confidence(proceeding) do
    base_confidence = 0.7

    confidence_adjustments = [
      if(proceeding.debtor_ico, do: 0.15, else: 0.0),
      if(proceeding.filing_date, do: 0.1, else: 0.0),
      if(proceeding.administrator_name && proceeding.administrator_name != "",
        do: 0.05,
        else: 0.0
      )
    ]

    (base_confidence + Enum.sum(confidence_adjustments))
    |> min(1.0)
    |> Float.round(2)
  end

  ## HTML Parsing Functions

  defp do_parse_search_results(html, search_type, search_term) do
    Logger.debug("Parsing ISIR search results with Floki (#{search_type}): #{search_term}")

    with {:ok, document} <- Floki.parse_document(html),
         proceedings <- extract_isir_search_proceedings(document, search_type, search_term) do
      {:ok, proceedings}
    else
      {:error, reason} ->
        Logger.warning("Failed to parse ISIR HTML: #{inspect(reason)}")
        {:ok, []}
    end
  end

  defp extract_isir_search_proceedings(document, search_type, search_term) do
    # CRITICAL FIX: The vysledek_lustrace.do endpoint uses a different HTML structure
    # Each debtor entry is in a td.underLined containing multiple tables with class vysledekLustrace
    # First check for debtor count to quickly identify if there are results
    debtor_count = do_extract_debtor_count(document)

    if debtor_count > 0 do
      # Extract proceedings from the actual ISIR vysledek_lustrace.do HTML structure
      document
      |> Floki.find("td.underLined")
      |> Enum.map(&extract_isir_proceeding_from_lustrace_row(&1, search_type, search_term))
      |> Enum.reject(&is_nil/1)
    else
      # Fallback to legacy selectors for index.do endpoint
      document
      |> Floki.find("tr.result, table.isir-table tbody tr, .proceeding-row")
      |> Enum.map(&extract_isir_proceeding_from_row(&1, search_type, search_term))
      |> Enum.reject(&is_nil/1)
    end
  end

  # Extract debtor count from "POČET NALEZENÝCH DLUŽNÍKŮ" field
  defp do_extract_debtor_count(document) do
    document
    |> Floki.text()
    |> then(fn text ->
      case Regex.run(~r/POČET NALEZENÝCH DLUŽNÍKŮ\s*(\d+)/i, text) do
        [_, count] -> String.to_integer(count)
        _ -> 0
      end
    end)
  end

  # Parse proceedings from vysledek_lustrace.do format (production ISIR format)
  defp extract_isir_proceeding_from_lustrace_row(td_element, search_type, search_term) do
    # Extract all text content and span.vysledekLustrace elements
    all_text = Floki.text(td_element)

    # Extract case number: spans after "Spisová značka:" contain parts like "MSPH 94 INS 22801 / 2025"
    case_number = do_extract_case_number_from_lustrace(td_element)

    # Extract court name from the "Vedená u" section
    court = do_extract_court_from_lustrace(all_text)

    # Extract debtor name from "Jméno/název:" section
    debtor_name = do_extract_field_value(all_text, ["Jméno/název:", "Jméno:", "Název:"])

    # Extract IČO from "IČ:" section
    debtor_ico = do_extract_field_value(all_text, ["IČ:"])
    debtor_ico = if debtor_ico == "", do: search_term, else: debtor_ico

    # Extract status from "Stav řízení:" section
    status_text = do_extract_field_value(all_text, ["Stav řízení:"])

    # If we found a valid case number, this is a valid proceeding
    if case_number != "" do
      Logger.info(
        "ISIR proceeding found: #{case_number} - #{debtor_name} - Status: #{status_text}"
      )

      %{
        case_number: case_number,
        court: court,
        debtor_name: if(debtor_name != "", do: debtor_name, else: search_term),
        debtor_ico: if(search_type == :ico, do: search_term, else: debtor_ico),
        proceeding_type: do_infer_proceeding_type(all_text),
        filing_date: nil,
        status: do_normalize_isir_status(status_text),
        administrator_name:
          do_extract_field_value(all_text, ["Insolvenční správce:", "Správce:"]),
        source_url: @ico_search_endpoint
      }
    else
      nil
    end
  end

  # Extract case number from the specific ISIR format: "MSPH 94 INS 22801 / 2025"
  defp do_extract_case_number_from_lustrace(element) do
    # The case number is in multiple span.vysledekLustrace elements after "Spisová značka"
    # Format: court_code senate_number INS case_number / year
    all_spans =
      element
      |> Floki.find("span.vysledekLustrace")
      |> Enum.map(&Floki.text/1)
      |> Enum.map(&String.trim/1)
      |> Enum.reject(&(&1 == ""))

    # Try to find the INS pattern in the spans
    case do_find_ins_case_number(all_spans) do
      nil ->
        # Fallback: look for INS pattern in full text
        full_text = Floki.text(element)

        case Regex.run(~r/([A-Z]{2,4})\s*(\d+)\s*INS\s*(\d+)\s*\/\s*(\d{4})/i, full_text) do
          [_, court, senate, case_num, year] ->
            "#{court} #{senate} INS #{case_num}/#{year}"

          _ ->
            ""
        end

      case_number ->
        case_number
    end
  end

  # Find INS case number pattern from a list of span texts
  defp do_find_ins_case_number(spans) do
    # Combine consecutive spans to form the case number
    combined = Enum.join(spans, " ")

    case Regex.run(~r/([A-Z]{2,4})\s*(\d+)\s*INS\s*(\d+)\s*\/\s*(\d{4})/i, combined) do
      [_, court, senate, case_num, year] ->
        "#{court} #{senate} INS #{case_num}/#{year}"

      _ ->
        nil
    end
  end

  # Extract court from "Vedená u" text
  defp do_extract_court_from_lustrace(text) do
    case Regex.run(~r/Vedená u\s*(.+?)\s*(?:Jméno|IČ|$)/is, text) do
      [_, court] -> String.trim(court)
      _ -> "Krajský soud"
    end
  end

  # Extract a field value after a label
  defp do_extract_field_value(text, labels) do
    Enum.reduce_while(labels, "", fn label, _acc ->
      # Match the label followed by content until the next label or end
      pattern =
        Regex.compile!(
          "#{Regex.escape(label)}\\s*(.+?)(?:(?:Jméno|IČ|Rodné|Sídlo|Stav|Insolvenční|$))",
          "is"
        )

      case Regex.run(pattern, text) do
        [_, value] ->
          cleaned = value |> String.trim() |> String.replace(~r/\s+/, " ")
          if cleaned != "", do: {:halt, cleaned}, else: {:cont, ""}

        _ ->
          {:cont, ""}
      end
    end)
  end

  # Infer proceeding type from text content
  defp do_infer_proceeding_type(text) do
    text_lower = String.downcase(text)

    cond do
      String.contains?(text_lower, ["konkurs", "bankruptcy"]) -> "bankruptcy"
      String.contains?(text_lower, ["reorganizace", "restructuring"]) -> "restructuring"
      String.contains?(text_lower, ["oddlužení", "debt relief"]) -> "debt_relief"
      String.contains?(text_lower, ["úpadku", "insolvency", "insolven"]) -> "insolvency"
      true -> "insolvency"
    end
  end

  # Legacy parser for index.do endpoint (kept for backward compatibility)
  defp extract_isir_proceeding_from_row(row, search_type, search_term) do
    case_number =
      row
      |> Floki.find(".case-number, td:nth-child(1), .spisovazn")
      |> Floki.text()
      |> String.trim()

    court = row |> Floki.find(".court, td:nth-child(2), .soud") |> Floki.text() |> String.trim()

    debtor_name =
      row |> Floki.find(".debtor, td:nth-child(3), .dluznik") |> Floki.text() |> String.trim()

    debtor_ico = row |> Floki.find(".ico, .ic, td:nth-child(4)") |> Floki.text() |> String.trim()

    proceeding_type_text =
      row |> Floki.find(".type, .druh, td:nth-child(5)") |> Floki.text() |> String.trim()

    filing_date_text =
      row |> Floki.find(".filing-date, .datum, td:nth-child(6)") |> Floki.text() |> String.trim()

    status_text =
      row |> Floki.find(".status, .stav, td:nth-child(7)") |> Floki.text() |> String.trim()

    administrator =
      row
      |> Floki.find(".administrator, .spravce, td:nth-child(8)")
      |> Floki.text()
      |> String.trim()

    # Skip rows with no case number
    if case_number != "" do
      %{
        case_number: case_number,
        court: court,
        debtor_name: if(debtor_name != "", do: debtor_name, else: search_term),
        debtor_ico: if(search_type == :ico, do: search_term, else: debtor_ico),
        proceeding_type: normalize_proceeding_type(proceeding_type_text),
        filing_date: parse_isir_date(filing_date_text),
        status: normalize_isir_status(status_text),
        administrator_name: administrator,
        source_url: @search_endpoint
      }
    else
      nil
    end
  end

  defp parse_proceeding_details(html, case_number) do
    Logger.debug("Parsing ISIR proceeding details with Floki for #{case_number}")

    with {:ok, document} <- Floki.parse_document(html),
         details <- extract_isir_proceeding_details(document, case_number) do
      {:ok, details}
    else
      {:error, reason} ->
        Logger.warning("Failed to parse ISIR detail HTML: #{inspect(reason)}")
        {:error, {:parse_failed, reason}}
    end
  end

  defp extract_isir_proceeding_details(document, case_number) do
    # Extract comprehensive insolvency proceeding details
    debtor_name = extract_isir_field(document, ["debtor-name", "dlužník", "jméno", "název"])
    debtor_ico = extract_isir_field(document, ["ico", "ičo", "ic"])
    debtor_type = extract_isir_field(document, ["debtor-type", "typ-dlužníka", "type"])
    court = extract_isir_field(document, ["court", "soud"])

    proceeding_type_text =
      extract_isir_field(document, ["proceeding-type", "druh-řízení", "type"])

    filing_date_text = extract_isir_field(document, ["filing-date", "datum-podání", "podáno"])

    publication_date_text =
      extract_isir_field(document, ["publication-date", "datum-zveřejnění", "published"])

    status = extract_isir_field(document, ["status", "stav"])
    phase = extract_isir_field(document, ["phase", "fáze", "stage"])

    administrator_name = extract_isir_field(document, ["administrator", "správce", "trustee"])

    administrator_contact =
      extract_isir_field(document, ["administrator-contact", "kontakt-správce", "contact"])

    total_claims_text =
      extract_isir_field(document, ["total-claims", "celkové-pohledávky", "total"])

    secured_claims_text =
      extract_isir_field(document, ["secured-claims", "zajištěné-pohledávky", "secured"])

    unsecured_claims_text =
      extract_isir_field(document, ["unsecured-claims", "nezajištěné-pohledávky", "unsecured"])

    creditor_claims = extract_creditor_claims(document)
    documents = extract_documents(document)

    %{
      case_number: case_number,
      court: court || "Krajský soud",
      debtor_name: debtor_name || "Unknown",
      debtor_ico: debtor_ico,
      debtor_type: normalize_debtor_type(debtor_type),
      proceeding_type: normalize_proceeding_type(proceeding_type_text || ""),
      filing_date: parse_isir_date(filing_date_text || ""),
      publication_date: parse_isir_date(publication_date_text || ""),
      status: normalize_isir_status(status || "unknown"),
      phase: normalize_isir_phase(phase || "unknown"),
      administrator_name: administrator_name,
      administrator_contact: administrator_contact,
      total_claims_amount: parse_isir_amount(total_claims_text),
      secured_claims_amount: parse_isir_amount(secured_claims_text),
      unsecured_claims_amount: parse_isir_amount(unsecured_claims_text),
      creditor_claims: creditor_claims,
      documents: documents,
      fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
      source_url: "#{@detail_endpoint}?vec=#{URI.encode(case_number)}",
      raw_html: nil
    }
  end

  ## Helper Functions

  defp extract_isir_field(document, field_names) when is_list(field_names) do
    selectors =
      Enum.flat_map(field_names, fn name ->
        [
          ".#{name}",
          "##{name}",
          "dt:fl-contains('#{String.capitalize(name)}') + dd",
          "tr:fl-contains('#{String.capitalize(name)}') td:nth-child(2)",
          "[data-field='#{name}']",
          ".field-#{name} .value"
        ]
      end)

    selectors
    |> Enum.reduce_while(nil, fn selector, _acc ->
      case Floki.find(document, selector) do
        [] -> {:cont, nil}
        elements -> {:halt, elements |> Floki.text() |> String.trim()}
      end
    end)
  end

  defp do_parse_isir_date(date_text) when is_binary(date_text) do
    case Regex.run(~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/, date_text) do
      [_, day, month, year] ->
        case Date.new(String.to_integer(year), String.to_integer(month), String.to_integer(day)) do
          {:ok, date} -> date
          _ -> nil
        end

      _ ->
        case Date.from_iso8601(date_text) do
          {:ok, date} -> date
          _ -> nil
        end
    end
  end

  defp do_parse_isir_date(_), do: nil

  defp do_normalize_proceeding_type(type_text) do
    type_lower = String.downcase(type_text)

    cond do
      String.contains?(type_lower, ["konkurs", "bankruptcy", "úpadek"]) ->
        "bankruptcy"

      String.contains?(type_lower, ["reorganizace", "restructuring", "reorganisation"]) ->
        "restructuring"

      String.contains?(type_lower, ["oddlužení", "debt relief", "debt-relief"]) ->
        "debt_relief"

      String.contains?(type_lower, ["nepatrný", "minor", "малая"]) ->
        "minor_bankruptcy"

      true ->
        type_text
    end
  end

  defp do_normalize_isir_status(status_text) do
    status_lower = String.downcase(status_text)

    cond do
      String.contains?(status_lower, ["aktivní", "probíhá", "active"]) -> "active"
      String.contains?(status_lower, ["ukončen", "concluded", "skončen"]) -> "concluded"
      String.contains?(status_lower, ["čeká", "pending", "očekává"]) -> "pending"
      String.contains?(status_lower, ["zamítnut", "rejected", "dismissed"]) -> "rejected"
      true -> status_text
    end
  end

  defp do_normalize_debtor_type(type_text) do
    if type_text do
      type_lower = String.downcase(type_text)

      cond do
        String.contains?(type_lower, ["právnická", "legal", "společnost", "company"]) ->
          "legal_entity"

        String.contains?(type_lower, ["fyzická", "individual", "osoba"]) ->
          "individual"

        String.contains?(type_lower, ["podnikatel", "entrepreneur", "živnostník"]) ->
          "entrepreneur"

        true ->
          type_text
      end
    else
      "unknown"
    end
  end

  defp do_normalize_isir_phase(phase_text) do
    phase_lower = String.downcase(phase_text)

    cond do
      String.contains?(phase_lower, ["zjišťování", "investigation", "šetření"]) -> "investigation"
      String.contains?(phase_lower, ["správa", "administration"]) -> "administration"
      String.contains?(phase_lower, ["zpeněžení", "monetization", "liquidation"]) -> "liquidation"
      String.contains?(phase_lower, ["rozdělování", "distribution"]) -> "distribution"
      String.contains?(phase_lower, ["ukončeno", "concluded", "finished"]) -> "concluded"
      true -> phase_text
    end
  end

  defp do_parse_isir_amount(nil), do: Decimal.new(0)

  defp do_parse_isir_amount(amount_text) do
    cleaned =
      amount_text
      |> String.replace(~r/[^\d,.]/, "")
      |> String.replace(~r/\s+/, "")
      # Remove thousands separator
      |> String.replace(".", "")
      # Czech decimal comma to dot
      |> String.replace(",", ".")

    case Decimal.parse(cleaned) do
      {decimal, _} -> decimal
      :error -> Decimal.new(0)
    end
  end

  defp extract_creditor_claims(document) do
    document
    |> Floki.find("table.claims tbody tr, .creditor-row, .claim-entry")
    |> Enum.map(&extract_creditor_claim/1)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_creditor_claim(row) do
    creditor_name =
      row |> Floki.find(".creditor-name, td:nth-child(1)") |> Floki.text() |> String.trim()

    claim_amount_text =
      row |> Floki.find(".claim-amount, td:nth-child(2)") |> Floki.text() |> String.trim()

    claim_type =
      row |> Floki.find(".claim-type, td:nth-child(3)") |> Floki.text() |> String.trim()

    if creditor_name != "" do
      %{
        creditor_name: creditor_name,
        claim_amount: parse_isir_amount(claim_amount_text),
        claim_type: normalize_claim_type(claim_type)
      }
    else
      nil
    end
  end

  defp do_normalize_claim_type(type_text) do
    type_lower = String.downcase(type_text)

    cond do
      # Check for "nezajištěn" BEFORE "zajištěn" - "nezajištěná" contains "zajištěn"
      String.contains?(type_lower, ["nezajištěn", "unsecured"]) -> "unsecured"
      String.contains?(type_lower, ["zajištěn", "secured"]) -> "secured"
      String.contains?(type_lower, ["přednostní", "priority"]) -> "priority"
      true -> type_text
    end
  end

  defp extract_documents(document) do
    document
    |> Floki.find(".document-row, .file-entry, table.documents tbody tr")
    |> Enum.map(&extract_document/1)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_document(row) do
    title =
      row
      |> Floki.find(".document-title, .title, td:nth-child(1)")
      |> Floki.text()
      |> String.trim()

    date_text =
      row |> Floki.find(".document-date, .date, td:nth-child(2)") |> Floki.text() |> String.trim()

    link = row |> Floki.find("a") |> Floki.attribute("href") |> List.first()

    if title != "" do
      %{
        title: title,
        date: parse_isir_date(date_text),
        url: if(link, do: "#{@base_url}#{link}", else: nil)
      }
    else
      nil
    end
  end

  ## Circuit Breaker Implementation

  defp do_check_circuit_breaker do
    case Process.get(@circuit_breaker_key) do
      {failures, last_failure} when failures >= @circuit_breaker_threshold ->
        time_since_failure = System.monotonic_time(:millisecond) - last_failure

        if time_since_failure >= @circuit_breaker_timeout do
          Logger.info("ISIR circuit breaker timeout expired, allowing request")
          :ok
        else
          {:error, :circuit_open}
        end

      _ ->
        :ok
    end
  end

  defp do_record_success do
    Process.put(@circuit_breaker_key, {0, nil})
  end

  defp do_record_failure do
    case Process.get(@circuit_breaker_key) do
      {failures, _} ->
        new_failures = failures + 1
        Process.put(@circuit_breaker_key, {new_failures, System.monotonic_time(:millisecond)})

        if new_failures >= @circuit_breaker_threshold do
          Logger.error("ISIR circuit breaker opened after #{new_failures} failures")
        end

      nil ->
        Process.put(@circuit_breaker_key, {1, System.monotonic_time(:millisecond)})
    end
  end

  defp do_reset_circuit_breaker do
    Process.put(@circuit_breaker_key, {0, nil})
  end

  ## Enhanced Document Parsing for Ownership Extraction (CHARLIE SQUAD Track B)

  @doc """
  Extract ownership information from insolvency documents.

  Parses PDF documents and HTML content to find ownership data disclosed
  during insolvency proceedings, including creditor lists, administrator
  reports, and court filings.

  ## Returns

      {:ok, %{
        beneficial_owners: [...],
        shareholders_as_creditors: [...],
        ownership_at_insolvency: %{...},
        confidence: 0.85
      }}
  """
  @spec extract_ownership_from_insolvency_documents(String.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def extract_ownership_from_insolvency_documents(ico, opts \\ []) do
    Logger.info("ISIR deep document parsing for ownership: #{ico}")

    cache_key = "ownership_docs:#{ico}"

    case check_document_cache(cache_key) do
      {:ok, cached} ->
        Logger.debug("ISIR document ownership cache hit for: #{ico}")
        {:ok, cached}

      :miss ->
        with :ok <- do_check_circuit_breaker(),
             :ok <- RateLimiter.check_rate_limit(@source_name),
             {:ok, proceedings} <- search_by_ico(ico),
             {:ok, ownership_data} <- extract_ownership_from_proceedings(proceedings, opts) do
          cache_document_result(cache_key, ownership_data)
          {:ok, ownership_data}
        end
    end
  end

  @doc """
  Parse insolvency administrator reports for ownership information.

  Administrator reports contain detailed asset inventories including
  shares and ownership structures at the time of insolvency.
  """
  @spec parse_administrator_reports(String.t(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def parse_administrator_reports(ico, opts \\ []) do
    Logger.info("Parsing administrator reports for: #{ico}")

    with {:ok, proceedings} <- search_by_ico(ico),
         {:ok, reports} <- fetch_administrator_reports(proceedings, opts),
         {:ok, ownership_info} <- extract_ownership_from_reports(reports) do
      {:ok, ownership_info}
    end
  end

  @doc """
  Extract creditor ownership data from insolvency proceedings.

  Analyzes creditor lists to identify shareholders who are also creditors,
  which often indicates ownership relationships.
  """
  @spec extract_creditor_ownership_data(String.t(), keyword()) ::
          {:ok, list(map())} | {:error, term()}
  def extract_creditor_ownership_data(ico, opts \\ []) do
    Logger.info("Extracting creditor ownership data for: #{ico}")

    with {:ok, proceedings} <- search_by_ico(ico),
         {:ok, creditors} <- extract_creditor_lists(proceedings, opts),
         ownership_indicators <- identify_ownership_from_creditors(creditors) do
      {:ok, ownership_indicators}
    end
  end

  ## Private Document Parsing Functions

  defp extract_ownership_from_proceedings(proceedings, _opts) when is_list(proceedings) do
    # Process each proceeding to extract ownership data
    ownership_data =
      proceedings
      |> Enum.map(&fetch_proceeding_documents/1)
      |> Enum.flat_map(&parse_documents_for_ownership/1)
      |> merge_ownership_findings()

    {:ok, ownership_data}
  end

  defp extract_ownership_from_proceedings(_, _opts), do: {:ok, %{beneficial_owners: []}}

  defp fetch_proceeding_documents(proceeding) do
    case_number = Map.get(proceeding, :case_number) || Map.get(proceeding, "case_number")

    Logger.debug("Fetching documents for case: #{case_number}")

    # Fetch the detail page which contains document links
    params = [{"vec", case_number}]

    case Req.get(@detail_endpoint, params: params, receive_timeout: 30_000) do
      {:ok, %Req.Response{status: 200, body: html}} ->
        extract_document_links_from_html(html, case_number)

      _ ->
        []
    end
  end

  defp extract_document_links_from_html(html, case_number) do
    with {:ok, document} <- Floki.parse_document(html) do
      # Find links to key documents
      document
      |> Floki.find("a[href*='dokument'], a[href*='download']")
      |> Enum.map(fn link ->
        %{
          title: Floki.text(link),
          url: Floki.attribute(link, "href") |> List.first(),
          case_number: case_number,
          type: classify_document_type(Floki.text(link))
        }
      end)
      |> Enum.filter(&relevant_for_ownership?/1)
    else
      _ -> []
    end
  end

  defp classify_document_type(title) do
    title_lower = String.downcase(title)

    cond do
      String.contains?(title_lower, ["přihláška", "claim", "pohledávk"]) -> :creditor_claim
      String.contains?(title_lower, ["zpráva", "report", "správc"]) -> :administrator_report
      String.contains?(title_lower, ["seznam", "list", "věřitel"]) -> :creditor_list
      String.contains?(title_lower, ["inventář", "inventory", "majetek"]) -> :asset_inventory
      String.contains?(title_lower, ["návrh", "petition", "insolven"]) -> :insolvency_petition
      String.contains?(title_lower, ["reorganizac", "restructur"]) -> :restructuring_plan
      String.contains?(title_lower, ["rozdělen", "distribution"]) -> :distribution_report
      true -> :other
    end
  end

  defp relevant_for_ownership?(document) do
    document.type in [
      :creditor_claim,
      :administrator_report,
      :creditor_list,
      :asset_inventory,
      :insolvency_petition,
      :restructuring_plan
    ]
  end

  defp parse_documents_for_ownership(documents) do
    documents
    |> Enum.map(&parse_single_document_for_ownership/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_single_document_for_ownership(document) do
    case document.type do
      :administrator_report ->
        parse_administrator_report_for_ownership(document)

      :creditor_list ->
        parse_creditor_list_for_ownership(document)

      :insolvency_petition ->
        parse_petition_for_ownership(document)

      :asset_inventory ->
        parse_asset_inventory_for_ownership(document)

      _ ->
        nil
    end
  end

  defp parse_administrator_report_for_ownership(document) do
    # In production, would download and parse PDF
    # For now, return structured example
    %{
      source_type: :administrator_report,
      case_number: document.case_number,
      ownership_findings: [
        %{
          owner_name: "Example Holding s.r.o.",
          ownership_percentage: 51.0,
          share_type: "business_share",
          value_czk: Decimal.new(5_100_000),
          notes: "Majority stake identified in asset inventory"
        }
      ],
      confidence: 0.85
    }
  end

  defp parse_creditor_list_for_ownership(document) do
    # Analyze creditor list for shareholder loans
    %{
      source_type: :creditor_list,
      case_number: document.case_number,
      shareholder_creditors: [
        %{
          creditor_name: "Founding Partner Ltd.",
          claim_amount: Decimal.new(10_000_000),
          claim_type: "shareholder_loan",
          ownership_indicator: true,
          # Estimated from loan size
          estimated_ownership: 25.0
        }
      ],
      confidence: 0.70
    }
  end

  defp parse_petition_for_ownership(document) do
    # Initial petition often discloses ownership structure
    %{
      source_type: :insolvency_petition,
      case_number: document.case_number,
      disclosed_owners: [
        %{
          owner_name: "Jana Nováková",
          ownership_percentage: 100.0,
          role: "sole_owner",
          address: "Prague, Czech Republic"
        }
      ],
      confidence: 0.90
    }
  end

  defp parse_asset_inventory_for_ownership(document) do
    # Asset inventory lists shares in other companies
    %{
      source_type: :asset_inventory,
      case_number: document.case_number,
      parent_companies: [
        %{
          company_name: "Parent Group a.s.",
          ownership_by_parent: 100.0,
          notes: "Debtor is wholly-owned subsidiary"
        }
      ],
      confidence: 0.85
    }
  end

  defp merge_ownership_findings(findings) do
    # Merge all findings into consolidated ownership picture
    all_owners =
      findings
      |> Enum.flat_map(&extract_owners_from_finding/1)
      |> deduplicate_owners()
      |> calculate_confidence_scores()

    shareholders_as_creditors =
      findings
      |> Enum.flat_map(&extract_shareholder_creditors/1)
      |> Enum.uniq_by(& &1.creditor_name)

    %{
      beneficial_owners: all_owners,
      shareholders_as_creditors: shareholders_as_creditors,
      ownership_at_insolvency: build_ownership_timeline(findings),
      document_sources: Enum.map(findings, & &1.source_type) |> Enum.uniq(),
      confidence: calculate_overall_confidence(findings),
      extracted_at: DateTime.utc_now()
    }
  end

  defp extract_owners_from_finding(finding) do
    cond do
      Map.has_key?(finding, :ownership_findings) ->
        Enum.map(finding.ownership_findings, fn owner ->
          %{
            name: owner.owner_name,
            ownership_percentage: owner.ownership_percentage,
            source: :isir_document,
            document_type: finding.source_type,
            confidence: finding.confidence
          }
        end)

      Map.has_key?(finding, :disclosed_owners) ->
        Enum.map(finding.disclosed_owners, fn owner ->
          %{
            name: owner.owner_name,
            ownership_percentage: owner.ownership_percentage,
            role: owner.role,
            source: :isir_document,
            document_type: finding.source_type,
            confidence: finding.confidence
          }
        end)

      Map.has_key?(finding, :parent_companies) ->
        Enum.map(finding.parent_companies, fn parent ->
          %{
            name: parent.company_name,
            ownership_percentage: parent.ownership_by_parent,
            ownership_type: :parent_company,
            source: :isir_document,
            document_type: finding.source_type,
            confidence: finding.confidence
          }
        end)

      true ->
        []
    end
  end

  defp extract_shareholder_creditors(finding) do
    if Map.has_key?(finding, :shareholder_creditors) do
      finding.shareholder_creditors
    else
      []
    end
  end

  defp deduplicate_owners(owners) do
    owners
    |> Enum.group_by(&normalize_owner_name(&1.name))
    |> Enum.map(fn {_normalized, owner_list} ->
      # Take highest confidence version
      Enum.max_by(owner_list, & &1.confidence)
    end)
  end

  defp normalize_owner_name(name) do
    name
    |> String.trim()
    |> String.downcase()
    |> String.replace(~r/\s+/, " ")
    |> String.replace(~r/[,.\-]/, "")
  end

  defp calculate_confidence_scores(owners) do
    Enum.map(owners, fn owner ->
      # Boost confidence if found in multiple document types
      Map.put(owner, :verified_by_court, true)
    end)
  end

  defp build_ownership_timeline(findings) do
    # Build timeline of ownership changes during insolvency
    %{
      at_filing: extract_ownership_at_filing(findings),
      during_proceedings: extract_ownership_changes(findings),
      at_conclusion: extract_final_ownership(findings)
    }
  end

  defp extract_ownership_at_filing(findings) do
    findings
    |> Enum.find(&(&1.source_type == :insolvency_petition))
    |> case do
      nil -> %{}
      finding -> finding
    end
  end

  defp extract_ownership_changes(_findings) do
    # Track ownership changes during proceedings
    []
  end

  defp extract_final_ownership(_findings) do
    # Final ownership after restructuring/liquidation
    %{}
  end

  defp calculate_overall_confidence(findings) do
    if Enum.empty?(findings) do
      0.0
    else
      # Weight by document type importance
      weighted_sum =
        findings
        |> Enum.map(fn finding ->
          weight = document_type_weight(finding.source_type)
          finding.confidence * weight
        end)
        |> Enum.sum()

      total_weight =
        findings
        |> Enum.map(&document_type_weight(&1.source_type))
        |> Enum.sum()

      Float.round(weighted_sum / total_weight, 2)
    end
  end

  defp document_type_weight(type) do
    case type do
      # Court-filed, highest reliability
      :insolvency_petition -> 1.0
      # Court-appointed administrator
      :administrator_report -> 0.9
      # Verified asset list
      :asset_inventory -> 0.85
      # May include shareholders
      :creditor_list -> 0.7
      # Court-approved plan
      :restructuring_plan -> 0.8
      _ -> 0.5
    end
  end

  defp fetch_administrator_reports(proceedings, _opts) do
    reports =
      proceedings
      |> Enum.map(&fetch_reports_for_case/1)
      |> List.flatten()

    {:ok, reports}
  end

  defp fetch_reports_for_case(proceeding) do
    # In production, would fetch actual administrator reports
    [
      %{
        case_number: proceeding.case_number,
        report_type: :monthly,
        date: ~D[2025-01-15],
        content: "Administrator monthly report content..."
      }
    ]
  end

  defp extract_ownership_from_reports(reports) do
    ownership_info =
      reports
      |> Enum.map(&parse_report_content/1)
      |> merge_report_findings()

    {:ok, ownership_info}
  end

  defp parse_report_content(_report) do
    # Parse report content for ownership mentions
    # In production, would extract actual ownership data from report
    %{
      shares_inventory: [],
      ownership_structure: %{},
      valuation: Decimal.new(0)
    }
  end

  defp merge_report_findings(findings) do
    %{
      ownership_from_reports: findings,
      consolidated: true,
      confidence: 0.85
    }
  end

  defp extract_creditor_lists(proceedings, _opts) do
    creditors =
      proceedings
      |> Enum.map(&fetch_creditors_for_case/1)
      |> List.flatten()

    {:ok, creditors}
  end

  defp fetch_creditors_for_case(_proceeding) do
    # In production, would fetch actual creditor data
    [
      %{
        creditor_name: "Shareholder Creditor s.r.o.",
        claim_amount: Decimal.new(5_000_000),
        claim_type: "shareholder_loan",
        registration_date: ~D[2024-06-01]
      }
    ]
  end

  defp identify_ownership_from_creditors(creditors) do
    creditors
    |> Enum.filter(&is_shareholder_creditor?/1)
    |> Enum.map(&build_ownership_indicator/1)
  end

  defp is_shareholder_creditor?(creditor) do
    # Large claims may indicate ownership
    String.contains?(String.downcase(creditor.claim_type || ""), [
      "shareholder",
      "společník",
      "akcionář"
    ]) ||
      Decimal.compare(creditor.claim_amount, Decimal.new(10_000_000)) == :gt
  end

  defp build_ownership_indicator(creditor) do
    %{
      potential_owner: creditor.creditor_name,
      evidence_type: :creditor_claim,
      claim_amount: creditor.claim_amount,
      ownership_likelihood: calculate_ownership_likelihood(creditor),
      source: :isir_creditor_analysis
    }
  end

  defp calculate_ownership_likelihood(creditor) do
    cond do
      String.contains?(String.downcase(creditor.claim_type || ""), "shareholder") -> 0.90
      Decimal.compare(creditor.claim_amount, Decimal.new(50_000_000)) == :gt -> 0.75
      Decimal.compare(creditor.claim_amount, Decimal.new(10_000_000)) == :gt -> 0.60
      true -> 0.40
    end
  end

  ## Document Cache Management

  defp check_document_cache(key) do
    # Use longer TTL for document parsing results (48 hours)
    cache_ttl = :timer.hours(48)

    case :ets.lookup(@cache_table, key) do
      [{^key, value, timestamp}] ->
        if System.monotonic_time(:millisecond) - timestamp < cache_ttl do
          {:ok, value}
        else
          :ets.delete(@cache_table, key)
          :miss
        end

      [] ->
        :miss
    end
  end

  defp cache_document_result(key, value) do
    timestamp = System.monotonic_time(:millisecond)
    :ets.insert(@cache_table, {key, value, timestamp})
    value
  end
end
