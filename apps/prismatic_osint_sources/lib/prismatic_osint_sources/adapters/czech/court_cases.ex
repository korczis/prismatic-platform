defmodule PrismaticOsintSources.Adapters.Czech.CourtCases do
  @moduledoc """
  Production-grade Czech court case search client.

  Connects to https://infosoud.justice.cz InfoSoud portal to search and retrieve
  court case information from Czech courts.

  ## ⚠️  Important Notice

  This portal has NO official API. All operations use HTTP form submission
  and HTML parsing. This is inherently fragile and may break if the website
  structure changes.

  ## Features

  - **Complete InfoSoud API** - Civil, criminal, administrative case searches
  - **ETS Caching** - 6-hour TTL for case data
  - **Rate Limiting** - 1 request per second (very conservative)
  - **Source Behaviour** - Full compliance with unified OSINT interface
  - **Health Monitoring** - Automatic health checks
  - **Circuit Breaker** - 3 failures, 60s timeout
  - **Production HTML Parsing** - Robust Floki-based extraction

  ## Capabilities

  - Civil case searches by party name or case number
  - Criminal case searches by defendant name or case number
  - Administrative case searches
  - Case detail retrieval with full proceeding history

  ## Examples

      alias PrismaticOsintSources.Adapters.Czech.CourtCases

      # Search civil cases
      {:ok, cases} = CourtCases.search("Jan Novák", case_type: :civil)

      # Search criminal cases
      {:ok, cases} = CourtCases.search("Jan Novák", case_type: :criminal)

      # Get case details
      {:ok, details} = CourtCases.get_details("5 C 123/2024")

      # Health check
      :ok = CourtCases.health_check()
  """

  @behaviour PrismaticOsintCore.Behaviours.Source

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  require Logger

  @source_name "czech_court_cases"
  @base_url "https://infosoud.justice.cz"
  @search_endpoint "#{@base_url}/InfoSoud/public/search.do"
  @detail_endpoint "#{@base_url}/InfoSoud/public/detail.do"

  # ETS cache configuration
  @cache_table :court_cases_cache
  @cache_ttl :timer.hours(6)

  # Circuit breaker configuration
  @circuit_breaker_key :court_cases_circuit_breaker
  @circuit_breaker_threshold 3
  @circuit_breaker_timeout 60_000

  # Request timeout (HTML parsing can be slow)
  @request_timeout 15_000

  ## Source Behaviour Implementation

  @impl true
  @spec search(Ecto.Query.t(), list()) :: term()
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.search(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.search(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.search(arg_3, arg_3)
    result
  """
  def search(query, opts \\ []) do
    case String.trim(query) do
      "" ->
        {:error, :empty_query}

      trimmed_query ->
        case_type = Keyword.get(opts, :case_type, :civil)

        Logger.info("Court Cases search (#{case_type}): #{trimmed_query}")

        with :ok <- check_circuit_breaker(),
             :ok <- RateLimiter.check_rate_limit(@source_name),
             {:ok, cases} <- do_search(trimmed_query, case_type) do
          results = Enum.map(cases, &format_search_result/1)
          {:ok, results}
        else
          {:error, :rate_limited} = error ->
            Logger.info("Court Cases rate limited")
            error

          {:error, :circuit_open} = error ->
            Logger.warning("Court Cases circuit breaker is open")
            error

          {:error, reason} = error ->
            record_failure()
            Logger.error("Court Cases search failed: #{inspect(reason)}")
            error
        end
    end
  end

  @impl true
  @spec get_details(String.t() | integer(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets details given source id.

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.get_details("id_1", arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.get_details("id_2", arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.get_details("id_3", arg_3)
    {:ok, result}
  """
  def get_details(source_id, _opts \\ []) do
    case String.trim(source_id) do
      "" ->
        {:error, :invalid_source_id}

      case_number ->
        Logger.info("Court Cases detail fetch: #{case_number}")

        # Check ETS cache first
        cache_key = "detail:#{case_number}"

        case :ets.lookup(@cache_table, cache_key) do
          [{^cache_key, cached_details, timestamp}] ->
            if System.monotonic_time(:millisecond) - timestamp < @cache_ttl do
              Logger.debug("Court Cases cache hit for: #{case_number}")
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
        Logger.warning("Court Cases health check failed with status: #{status}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        Logger.error("Court Cases health check failed: #{inspect(reason)}")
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
          limit: 60,
          remaining: 60,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  ## Public Convenience Functions

  @doc """
  Search for civil court cases by party name.
  """
  @spec search_civil(String.t()) :: term()
  @doc """
  Executes search civil.

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.search_civil("name_1")
    result

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.search_civil("name_2")
    result

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.search_civil("name_3")
    result
  """
  def search_civil(party_name), do: search(party_name, case_type: :civil)

  @doc """
  Search for criminal court cases by defendant name.
  """
  @spec search_criminal(String.t()) :: term()
  @doc """
  Executes search criminal.

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.search_criminal("name_1")
    result

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.search_criminal("name_2")
    result

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.search_criminal("name_3")
    result
  """
  def search_criminal(defendant_name), do: search(defendant_name, case_type: :criminal)

  @doc """
  Search for administrative court cases.
  """
  @spec search_administrative(String.t()) :: term()
  @doc """
  Executes search administrative.

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.search_administrative("name_1")
    result

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.search_administrative("name_2")
    result

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.search_administrative("name_3")
    result
  """
  def search_administrative(party_name), do: search(party_name, case_type: :administrative)

  @doc """
  Get detailed information about a specific court case.
  """
  @spec get_case_details(number()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets case details given case number.

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.get_case_details(10)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.get_case_details(20)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.CourtCases.get_case_details(30)
    {:ok, result}
  """
  def get_case_details(case_number), do: get_details(case_number)

  ## Private Implementation

  def init do
    # Create ETS cache table
    :ets.new(@cache_table, [
      :set,
      :named_table,
      :public,
      read_concurrency: true,
      write_concurrency: true
    ])

    Logger.info("Court Cases client initialized with ETS caching")
  end

  defp do_search(search_term, case_type) do
    sanitized_term = sanitize_query(search_term)
    form_params = build_search_params(sanitized_term, case_type)

    # InfoSoud requires POST with form data
    case Req.post(@search_endpoint,
           form: form_params,
           receive_timeout: @request_timeout,
           headers: [
             {"Content-Type", "application/x-www-form-urlencoded"},
             {"Accept", "text/html,application/xhtml+xml"}
           ]
         ) do
      {:ok, %Req.Response{status: 200, body: html_body}} ->
        record_success()
        parse_search_results(html_body, case_type, sanitized_term)

      {:ok, %Req.Response{status: 404}} ->
        record_success()
        Logger.info("No court cases found for: #{search_term}")
        {:ok, []}

      {:ok, %Req.Response{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp build_search_params(search_term, :civil) do
    %{
      "searchType" => "civil",
      "partyName" => search_term,
      "courtType" => "all",
      "maxResults" => "50"
    }
  end

  defp build_search_params(search_term, :criminal) do
    %{
      "searchType" => "criminal",
      "defendantName" => search_term,
      "courtType" => "all",
      "maxResults" => "50"
    }
  end

  defp build_search_params(search_term, :administrative) do
    %{
      "searchType" => "administrative",
      "partyName" => search_term,
      "courtType" => "administrative",
      "maxResults" => "50"
    }
  end

  defp sanitize_query(query) do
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
      Logger.debug("Court Cases cached details for: #{case_number}")

      {:ok, details}
    else
      {:error, :rate_limited} = error ->
        Logger.info("Court Cases rate limited")
        error

      {:error, :circuit_open} = error ->
        Logger.warning("Court Cases circuit breaker is open")
        error

      {:error, reason} = error ->
        record_failure()
        Logger.error("Court Cases detail fetch failed: #{inspect(reason)}")
        error
    end
  end

  defp do_get_details(case_number) do
    detail_url = "#{@detail_endpoint}?caseNumber=#{URI.encode_www_form(case_number)}"

    case Req.get(detail_url, receive_timeout: @request_timeout) do
      {:ok, %Req.Response{status: 200, body: html_body}} ->
        record_success()
        parse_case_details(html_body, case_number)

      {:ok, %Req.Response{status: 404}} ->
        {:error, :not_found}

      {:ok, %Req.Response{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp format_search_result(case_data) do
    %{
      source: :czech_court_cases,
      source_id: case_data.case_number,
      title: "#{case_data.case_type |> String.capitalize()} Case: #{case_data.case_number}",
      url: "#{@detail_endpoint}?caseNumber=#{URI.encode_www_form(case_data.case_number)}",
      data: %{
        case_number: case_data.case_number,
        court: case_data.court,
        case_type: case_data.case_type,
        parties: case_data.parties || [],
        filing_date: case_data.filing_date,
        status: case_data.status
      },
      confidence: calculate_confidence(case_data),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        source: "InfoSoud",
        data_type: "court_case",
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  defp calculate_confidence(case_data) do
    base_confidence = 0.7

    confidence_adjustments = [
      if(case_data.case_number && case_data.case_number != "", do: 0.2, else: 0.0),
      if(case_data.filing_date, do: 0.05, else: 0.0),
      if(case_data.parties && case_data.parties != [], do: 0.05, else: 0.0)
    ]

    (base_confidence + Enum.sum(confidence_adjustments))
    |> min(1.0)
    |> Float.round(2)
  end

  ## HTML Parsing Functions

  defp parse_search_results(html, case_type, search_term) when is_binary(html) do
    Logger.debug("Court Cases parsing HTML response (#{byte_size(html)} bytes)")

    case Floki.parse_document(html) do
      {:ok, document} ->
        cases =
          document
          |> Floki.find("table.results-table tbody tr, table.case-results tbody tr, tr.case-row")
          |> Enum.map(&extract_case_from_row(&1, case_type))
          |> Enum.reject(&is_nil/1)

        Logger.info("Court Cases parsed #{length(cases)} cases for search: #{search_term}")
        {:ok, cases}

      {:error, reason} ->
        Logger.error("Court Cases HTML parsing failed: #{inspect(reason)}")
        {:error, {:parse_error, reason}}
    end
  end

  defp parse_case_details(html, case_number) when is_binary(html) do
    Logger.debug("Court Cases parsing case details (#{byte_size(html)} bytes) for #{case_number}")

    case Floki.parse_document(html) do
      {:ok, document} ->
        details = %{
          case_number: case_number,
          court: extract_text(document, ".court-name, .detail-court, td.court"),
          case_type: extract_case_type(document),
          parties: extract_parties(document),
          filing_date: extract_date(document, ".filing-date, .detail-date, td.filing-date"),
          hearings: extract_hearings(document),
          status: extract_text(document, ".case-status, .detail-status, td.status"),
          judge: extract_text(document, ".judge-name, .detail-judge, td.judge"),
          subject_matter:
            extract_text(document, ".subject-matter, .detail-subject, td.subject") ||
              "Not specified",
          fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
          source_url: "#{@detail_endpoint}?caseNumber=#{URI.encode_www_form(case_number)}"
        }

        Logger.info("Court Cases successfully parsed details for case: #{case_number}")
        {:ok, details}

      {:error, reason} ->
        Logger.error("Court Cases detail parsing failed for #{case_number}: #{inspect(reason)}")
        {:error, {:parse_error, reason}}
    end
  end

  ## HTML Parsing Helper Functions

  defp extract_case_from_row(row, case_type) do
    cells = Floki.find(row, "td")

    if length(cells) >= 3 do
      %{
        case_number: extract_text_from_element(Enum.at(cells, 0)),
        court: extract_text_from_element(Enum.at(cells, 1)),
        case_type: case_type,
        parties: extract_parties_from_cell(Enum.at(cells, 2)),
        filing_date: parse_date(extract_text_from_element(Enum.at(cells, 3))),
        status: extract_text_from_element(Enum.at(cells, 4)) || "unknown"
      }
    else
      nil
    end
  end

  defp extract_text(document, selectors) when is_binary(selectors) do
    document
    |> Floki.find(selectors)
    |> List.first()
    |> extract_text_from_element()
  end

  defp extract_date(document, selectors) when is_binary(selectors) do
    document
    |> extract_text(selectors)
    |> parse_date()
  end

  defp extract_text_from_element(nil), do: nil

  defp extract_text_from_element(element) do
    element
    |> Floki.text()
    |> String.trim()
    |> case do
      "" -> nil
      text -> text
    end
  end

  defp extract_case_type(document) do
    case_type_text =
      extract_text(document, ".case-type, .detail-type, td.type") || "unknown"

    cond do
      String.contains?(case_type_text, ["civil", "občanská", "C "]) -> "civil"
      String.contains?(case_type_text, ["criminal", "trestní", "T "]) -> "criminal"
      String.contains?(case_type_text, ["administrative", "správní", "A "]) -> "administrative"
      true -> "unknown"
    end
  end

  defp extract_parties(document) do
    parties =
      document
      |> Floki.find(".party, tr.party-row, .detail-party")
      |> Enum.map(fn party_element ->
        role_element = Floki.find(party_element, ".role, td.role, .party-role")
        name_element = Floki.find(party_element, ".name, td.name, .party-name")

        %{
          role: extract_text_from_element(List.first(role_element)) || "unknown",
          name: extract_text_from_element(List.first(name_element)) || "Unknown Party"
        }
      end)

    # If no structured parties found, return empty list
    if Enum.empty?(parties) do
      []
    else
      parties
    end
  end

  defp extract_parties_from_cell(cell) do
    text = extract_text_from_element(cell) || ""

    # Try to parse party information from cell text
    # Format: "Plaintiff: Name vs. Defendant: Name"
    cond do
      String.contains?(text, " vs. ") || String.contains?(text, " v. ") ->
        parts = String.split(text, ~r/ vs?\.? /, parts: 2)

        [
          %{role: "plaintiff", name: String.trim(Enum.at(parts, 0) || "")},
          %{role: "defendant", name: String.trim(Enum.at(parts, 1) || "")}
        ]

      true ->
        []
    end
  end

  defp extract_hearings(document) do
    document
    |> Floki.find(".hearing, tr.hearing-row, .detail-hearing")
    |> Enum.map(fn hearing_element ->
      date_element = Floki.find(hearing_element, ".date, td.date, .hearing-date")
      type_element = Floki.find(hearing_element, ".type, td.type, .hearing-type")

      %{
        date: parse_date(extract_text_from_element(List.first(date_element))),
        type: extract_text_from_element(List.first(type_element)) || "unknown"
      }
    end)
    |> Enum.reject(fn hearing -> is_nil(hearing.date) end)
  end

  defp parse_date(nil), do: nil
  defp parse_date(""), do: nil

  defp parse_date(date_string) when is_binary(date_string) do
    formats = [
      # DD.MM.YYYY
      ~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/,
      # DD/MM/YYYY
      ~r/(\d{1,2})\/(\d{1,2})\/(\d{4})/,
      # YYYY-MM-DD
      ~r/(\d{4})-(\d{1,2})-(\d{1,2})/
    ]

    Enum.find_value(formats, fn regex ->
      case Regex.run(regex, date_string) do
        [_full, part1, part2, part3] ->
          try_parse_date_parts(regex, part1, part2, part3)

        _ ->
          nil
      end
    end)
  end

  defp try_parse_date_parts(regex, part1, part2, part3) do
    iso_format_regex = ~r/\(\d\{4\}\)-/

    if Regex.match?(iso_format_regex, Regex.source(regex)) do
      # ISO format: YYYY-MM-DD
      case Date.new(
             String.to_integer(part1),
             String.to_integer(part2),
             String.to_integer(part3)
           ) do
        {:ok, date} -> date
        _ -> nil
      end
    else
      # European format: DD.MM.YYYY or DD/MM/YYYY
      case Date.new(
             String.to_integer(part3),
             String.to_integer(part2),
             String.to_integer(part1)
           ) do
        {:ok, date} -> date
        _ -> nil
      end
    end
  end

  ## Circuit Breaker Implementation

  defp check_circuit_breaker do
    case Process.get(@circuit_breaker_key) do
      {failures, last_failure} when failures >= @circuit_breaker_threshold ->
        time_since_failure = System.monotonic_time(:millisecond) - last_failure

        if time_since_failure >= @circuit_breaker_timeout do
          Logger.info("Court Cases circuit breaker timeout expired, allowing request")
          :ok
        else
          {:error, :circuit_open}
        end

      _ ->
        :ok
    end
  end

  defp record_success do
    Process.put(@circuit_breaker_key, {0, nil})
  end

  defp record_failure do
    case Process.get(@circuit_breaker_key) do
      {failures, _} ->
        new_failures = failures + 1
        Process.put(@circuit_breaker_key, {new_failures, System.monotonic_time(:millisecond)})

        if new_failures >= @circuit_breaker_threshold do
          Logger.error("Court Cases circuit breaker opened after #{new_failures} failures")
        end

      nil ->
        Process.put(@circuit_breaker_key, {1, System.monotonic_time(:millisecond)})
    end
  end

  defp reset_circuit_breaker do
    Process.put(@circuit_breaker_key, {0, nil})
  end
end
