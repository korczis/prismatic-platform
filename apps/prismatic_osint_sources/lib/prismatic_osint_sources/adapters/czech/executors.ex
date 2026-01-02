defmodule PrismaticOsintSources.Adapters.Czech.Executors do
  @moduledoc """
  Production-grade Czech enforcement proceedings client.

  Connects to https://www.exekuce.cz to search for debtors,
  enforcement proceedings, and executor office information.

  ## Features

  - **Complete Executors API** - Debtor search, proceeding details, executor offices
  - **ETS Caching** - 6-hour TTL for proceeding data
  - **Rate Limiting** - 2 requests per second (conservative)
  - **Source Behaviour** - Full compliance with unified OSINT interface
  - **Health Monitoring** - Automatic health checks
  - **Production HTML Parsing** - Robust Floki-based extraction
  - **Circuit Breaker** - 5 failures, 60s timeout

  ## Capabilities

  - Debtor searches in enforcement proceedings
  - Executor office identification
  - Proceeding status tracking
  - Amount owed aggregation

  ## API Endpoints

  - Search: https://www.exekuce.cz/vyhledavani-search
  - Detail: https://www.exekuce.cz/detail/{case_number}
  - Offices: https://www.exekuce.cz/exekutorske-urady

  ## Examples

      alias PrismaticOsintSources.Adapters.Czech.Executors

      # Search for debtor
      {:ok, proceedings} = Executors.search("Jan Novák")

      # Get proceeding details
      {:ok, details} = Executors.get_details("EX12345/2024")

      # List executor offices
      {:ok, offices} = Executors.list_executor_offices()

      # Health check
      :ok = Executors.health_check()
  """

  @behaviour PrismaticOsintCore.Behaviours.Source

  alias PrismaticOsintCore.Infrastructure.RateLimiter
  require Logger

  @source_name "czech_executors"
  @base_url "https://www.exekuce.cz"
  @search_endpoint "#{@base_url}/vyhledavani-search"
  @detail_endpoint "#{@base_url}/detail"
  @offices_endpoint "#{@base_url}/exekutorske-urady"

  # ETS cache configuration
  @cache_table :executors_cache
  @cache_ttl :timer.hours(6)

  # Circuit breaker configuration
  @circuit_breaker_key :executors_circuit_breaker
  @circuit_breaker_threshold 5
  @circuit_breaker_timeout 60_000

  # Request configuration
  @request_timeout 10_000

  ## Source Behaviour Implementation

  @impl true
  @spec search(Ecto.Query.t(), list()) :: term()
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Czech.Executors.search(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Czech.Executors.search(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Czech.Executors.search(arg_3, arg_3)
    result
  """
  def search(query, _opts \\ []) do
    case String.trim(query) do
      "" ->
        {:error, :empty_query}

      debtor_name ->
        Logger.info("Executors search by name: #{debtor_name}")

        with :ok <- check_circuit_breaker(),
             :ok <- RateLimiter.check_rate_limit(@source_name),
             {:ok, proceedings} <- do_search_debtor(debtor_name) do
          results = Enum.map(proceedings, &format_search_result/1)
          {:ok, results}
        else
          {:error, :rate_limited} = error ->
            Logger.info("Executors rate limited")
            error

          {:error, :circuit_open} = error ->
            Logger.warning("Executors circuit breaker is open")
            error

          {:error, reason} = error ->
            record_failure()
            Logger.error("Executors search failed: #{inspect(reason)}")
            error
        end
    end
  end

  @impl true
  @spec get_details(String.t() | integer(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets details given source id.

    iex> PrismaticOsintSources.Adapters.Czech.Executors.get_details("id_1", arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.Executors.get_details("id_2", arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.Executors.get_details("id_3", arg_3)
    {:ok, result}
  """
  def get_details(source_id, _opts \\ []) do
    case String.trim(source_id) do
      "" ->
        {:error, :invalid_source_id}

      case_number ->
        Logger.info("Executors detail fetch: #{case_number}")

        # Check ETS cache first
        cache_key = "detail:#{case_number}"

        case :ets.lookup(@cache_table, cache_key) do
          [{^cache_key, cached_details, timestamp}] ->
            if System.monotonic_time(:millisecond) - timestamp < @cache_ttl do
              Logger.debug("Executors cache hit for: #{case_number}")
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
        Logger.warning("Executors health check failed with status: #{status}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        Logger.error("Executors health check failed: #{inspect(reason)}")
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
          limit: 120,
          remaining: 120,
          reset_at: DateTime.utc_now() |> DateTime.truncate(:second),
          current_usage: 0.0
        }
    end
  end

  ## Public Convenience Functions

  @doc """
  Search for enforcement proceedings by debtor name.
  """
  @spec search_debtor(String.t()) :: term()
  @doc """
  Executes search debtor.

    iex> PrismaticOsintSources.Adapters.Czech.Executors.search_debtor("name_1")
    result

    iex> PrismaticOsintSources.Adapters.Czech.Executors.search_debtor("name_2")
    result

    iex> PrismaticOsintSources.Adapters.Czech.Executors.search_debtor("name_3")
    result
  """
  def search_debtor(debtor_name), do: search(debtor_name)

  @doc """
  Get detailed information about a specific enforcement proceeding.
  """
  @spec get_proceeding_details(number()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets proceeding details given case number.

    iex> PrismaticOsintSources.Adapters.Czech.Executors.get_proceeding_details(10)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.Executors.get_proceeding_details(20)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Czech.Executors.get_proceeding_details(30)
    {:ok, result}
  """
  def get_proceeding_details(case_number), do: get_details(case_number)

  @doc """
  List all executor offices in the Czech Republic.
  """
  def list_executor_offices do
    Logger.info("Fetching list of executor offices")

    cache_key = "offices:all"

    case :ets.lookup(@cache_table, cache_key) do
      [{^cache_key, cached_offices, timestamp}] ->
        if System.monotonic_time(:millisecond) - timestamp < @cache_ttl do
          Logger.debug("Executors offices cache hit")
          {:ok, cached_offices}
        else
          :ets.delete(@cache_table, cache_key)
          fetch_and_cache_offices(cache_key)
        end

      [] ->
        fetch_and_cache_offices(cache_key)
    end
  end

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

    Logger.info("Executors client initialized with ETS caching")
  end

  defp do_search_debtor(debtor_name) do
    sanitized_name = sanitize_query(debtor_name)

    params = [
      {"jmeno", sanitized_name},
      {"typ", "debtor"}
    ]

    case Req.get(@search_endpoint,
           params: params,
           receive_timeout: @request_timeout
         ) do
      {:ok, %Req.Response{status: 200, body: html_body}} ->
        record_success()
        parse_search_results(html_body, sanitized_name)

      {:ok, %Req.Response{status: 404}} ->
        record_success()
        Logger.info("No executor proceedings found for: #{debtor_name}")
        {:ok, []}

      {:ok, %Req.Response{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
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
      Logger.debug("Executors cached details for: #{case_number}")

      {:ok, details}
    else
      {:error, :rate_limited} = error ->
        Logger.info("Executors rate limited")
        error

      {:error, :circuit_open} = error ->
        Logger.warning("Executors circuit breaker is open")
        error

      {:error, reason} = error ->
        record_failure()
        Logger.error("Executors detail fetch failed: #{inspect(reason)}")
        error
    end
  end

  defp do_get_details(case_number) do
    detail_url = "#{@detail_endpoint}/#{URI.encode(case_number)}"

    case Req.get(detail_url, receive_timeout: @request_timeout) do
      {:ok, %Req.Response{status: 200, body: html_body}} ->
        record_success()
        parse_proceeding_details(html_body, case_number)

      {:ok, %Req.Response{status: 404}} ->
        {:error, :not_found}

      {:ok, %Req.Response{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp fetch_and_cache_offices(cache_key) do
    with :ok <- check_circuit_breaker(),
         :ok <- RateLimiter.check_rate_limit(@source_name),
         {:ok, offices} <- do_get_offices() do
      # Cache the result
      timestamp = System.monotonic_time(:millisecond)
      :ets.insert(@cache_table, {cache_key, offices, timestamp})
      Logger.debug("Executors cached offices list")

      {:ok, offices}
    else
      {:error, :rate_limited} = error ->
        Logger.info("Executors rate limited")
        error

      {:error, :circuit_open} = error ->
        Logger.warning("Executors circuit breaker is open")
        error

      {:error, reason} = error ->
        record_failure()
        Logger.error("Executors offices fetch failed: #{inspect(reason)}")
        error
    end
  end

  defp do_get_offices do
    case Req.get(@offices_endpoint, receive_timeout: @request_timeout) do
      {:ok, %Req.Response{status: 200, body: html_body}} ->
        record_success()
        parse_offices_list(html_body)

      {:ok, %Req.Response{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  end

  defp format_search_result(proceeding) do
    %{
      source: :czech_executors,
      source_id: proceeding.case_number,
      title: "Execution #{proceeding.case_number}: #{proceeding.debtor_name}",
      url: "#{@detail_endpoint}/#{proceeding.case_number}",
      data: %{
        case_number: proceeding.case_number,
        debtor_name: proceeding.debtor_name,
        debtor_ico: proceeding.debtor_ico,
        executor_office: proceeding.executor_office,
        executor_name: proceeding.executor_name,
        amount_owed: proceeding.amount_owed,
        start_date: proceeding.start_date,
        status: proceeding.status
      },
      confidence: calculate_confidence(proceeding),
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: %{
        source: "Czech Executors",
        data_type: "enforcement_proceeding",
        last_updated: DateTime.utc_now() |> DateTime.truncate(:second)
      }
    }
  end

  defp calculate_confidence(proceeding) do
    base_confidence = 0.8

    confidence_adjustments = [
      if(proceeding.case_number && proceeding.case_number != "", do: 0.1, else: 0.0),
      if(proceeding.debtor_ico, do: 0.05, else: 0.0),
      if(proceeding.amount_owed && Decimal.gt?(proceeding.amount_owed, Decimal.new(0)),
        do: 0.05,
        else: 0.0
      )
    ]

    (base_confidence + Enum.sum(confidence_adjustments))
    |> min(1.0)
    |> Float.round(2)
  end

  ## HTML Parsing Functions

  defp parse_search_results(body, _search_term) when is_binary(body) do
    Logger.debug("Parsing Executors search results with Floki")

    with {:ok, document} <- Floki.parse_document(body),
         proceedings <- extract_search_proceedings(document) do
      {:ok, proceedings}
    else
      {:error, reason} ->
        Logger.warning("Failed to parse Executors HTML: #{inspect(reason)}")
        {:ok, []}
    end
  end

  defp extract_search_proceedings(document) do
    document
    |> Floki.find(".result-row, tr.proceeding, tbody tr")
    |> Enum.map(&extract_proceeding_from_row/1)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_proceeding_from_row(row) do
    case_number =
      row |> Floki.find(".case-number, td:nth-child(1)") |> Floki.text() |> String.trim()

    debtor_name =
      row |> Floki.find(".debtor-name, td:nth-child(2)") |> Floki.text() |> String.trim()

    executor_office =
      row |> Floki.find(".executor-office, td:nth-child(3)") |> Floki.text() |> String.trim()

    executor_name =
      row |> Floki.find(".executor-name, td:nth-child(4)") |> Floki.text() |> String.trim()

    amount_text = row |> Floki.find(".amount, td:nth-child(5)") |> Floki.text() |> String.trim()
    status = row |> Floki.find(".status, td:nth-child(6)") |> Floki.text() |> String.trim()

    # Skip rows with no case number (headers, empty rows)
    if case_number != "" do
      %{
        case_number: case_number,
        debtor_name: if(debtor_name != "", do: debtor_name, else: "Unknown"),
        debtor_ico: extract_ico_from_text(debtor_name),
        executor_office: executor_office,
        executor_name: executor_name,
        amount_owed: parse_czech_amount(amount_text),
        start_date: extract_date_from_row(row),
        status: normalize_status(status),
        source_url: @search_endpoint
      }
    else
      nil
    end
  end

  defp parse_proceeding_details(body, case_number) when is_binary(body) do
    Logger.debug("Parsing Executors proceeding details with Floki for #{case_number}")

    with {:ok, document} <- Floki.parse_document(body),
         details <- extract_proceeding_details(document, case_number) do
      {:ok, details}
    else
      {:error, reason} ->
        Logger.warning("Failed to parse Executors detail HTML: #{inspect(reason)}")
        {:error, {:parse_failed, reason}}
    end
  end

  defp extract_proceeding_details(document, case_number) do
    debtor_name = extract_detail_field(document, ["debtor-name", "dlužník", "debtor"])
    debtor_birth_number = extract_detail_field(document, ["birth-number", "rodné-číslo", "rc"])

    debtor_address =
      extract_detail_field(document, ["debtor-address", "adresa-dlužníka", "address"])

    debtor_ico = extract_detail_field(document, ["ico", "ičo"])

    executor_office =
      extract_detail_field(document, ["executor-office", "exekutorský-úřad", "office"])

    executor_name = extract_detail_field(document, ["executor-name", "exekutor", "executor"])
    executor_contact = extract_detail_field(document, ["executor-contact", "kontakt", "contact"])

    amount_text = extract_detail_field(document, ["amount", "částka", "amount-owed", "dluh"])
    creditor_name = extract_detail_field(document, ["creditor", "věřitel", "creditor-name"])
    reason = extract_detail_field(document, ["reason", "důvod", "subject", "předmět"])

    start_date_text =
      extract_detail_field(document, ["start-date", "datum-zahájení", "filing-date"])

    end_date_text =
      extract_detail_field(document, ["end-date", "datum-ukončení", "conclusion-date"])

    status = extract_detail_field(document, ["status", "stav"])
    phase = extract_detail_field(document, ["phase", "fáze", "stage"])

    %{
      case_number: case_number,
      debtor_name: debtor_name || "Unknown",
      debtor_birth_number: debtor_birth_number,
      debtor_address: debtor_address,
      debtor_ico: debtor_ico,
      executor_office: executor_office,
      executor_name: executor_name,
      executor_contact: executor_contact,
      amount_owed: parse_czech_amount(amount_text || "0"),
      creditor_name: creditor_name,
      reason: reason,
      start_date: parse_czech_date(start_date_text || ""),
      end_date: parse_czech_date(end_date_text || ""),
      status: normalize_status(status || "unknown"),
      phase: normalize_phase(phase || "unknown"),
      fetched_at: DateTime.utc_now() |> DateTime.truncate(:second),
      source_url: "#{@detail_endpoint}/#{case_number}",
      raw_data: nil
    }
  end

  defp parse_offices_list(body) when is_binary(body) do
    Logger.debug("Parsing Executors offices list with Floki")

    with {:ok, document} <- Floki.parse_document(body),
         offices <- extract_executor_offices(document) do
      {:ok, offices}
    else
      {:error, reason} ->
        Logger.warning("Failed to parse Executors offices HTML: #{inspect(reason)}")
        {:ok, []}
    end
  end

  defp extract_executor_offices(document) do
    document
    |> Floki.find(".office, .executor, .office-entry, tr.executor-row, article.office")
    |> Enum.map(&extract_office_from_element/1)
    |> Enum.reject(&is_nil/1)
  end

  defp extract_office_from_element(element) do
    name =
      element
      |> Floki.find(".office-name, .name, h2, h3, td:nth-child(1)")
      |> Floki.text()
      |> String.trim()

    executor_name =
      element
      |> Floki.find(".executor-name, .executor, .lead-executor")
      |> Floki.text()
      |> String.trim()

    address =
      element
      |> Floki.find(".address, .location, .office-address")
      |> Floki.text()
      |> String.trim()

    phone = element |> Floki.find(".phone, .tel, .telephone") |> Floki.text() |> String.trim()

    email =
      element
      |> Floki.find(".email, a[href^='mailto:']")
      |> Floki.attribute("href")
      |> List.first()
      |> extract_email()

    website =
      element
      |> Floki.find(".website, a.website, a[href^='http']")
      |> Floki.attribute("href")
      |> List.first()

    district =
      element |> Floki.find(".district, .region, .location") |> Floki.text() |> String.trim()

    # Skip elements with no office name
    if name != "" do
      %{
        name: name,
        executor_name:
          if(executor_name != "", do: executor_name, else: extract_executor_from_name(name)),
        address: address,
        phone: normalize_phone(phone),
        email: email || extract_email_from_text(element |> Floki.text()),
        website: website,
        district: district || extract_district_from_address(address)
      }
    else
      nil
    end
  end

  ## Helper Functions

  defp extract_ico_from_text(text) do
    case Regex.run(~r/IČO:?\s*(\d{8})/, text) do
      [_, ico] -> ico
      _ -> nil
    end
  end

  defp parse_czech_amount(text) do
    cleaned =
      text
      |> String.replace(~r/[^\d,.]/, "")
      |> String.replace(~r/\s+/, "")
      |> String.replace(",", "")

    case Decimal.parse(cleaned) do
      {decimal, _} -> decimal
      :error -> Decimal.new(0)
    end
  end

  defp extract_date_from_row(row) do
    date_text = row |> Floki.find(".date, td.start-date") |> Floki.text() |> String.trim()
    parse_czech_date(date_text)
  end

  defp parse_czech_date(text) do
    case Regex.run(~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/, text) do
      [_, day, month, year] ->
        case Date.new(String.to_integer(year), String.to_integer(month), String.to_integer(day)) do
          {:ok, date} -> date
          _ -> nil
        end

      _ ->
        case Date.from_iso8601(text) do
          {:ok, date} -> date
          _ -> nil
        end
    end
  end

  defp normalize_status(status_text) do
    status_lower = String.downcase(status_text)

    cond do
      String.contains?(status_lower, ["aktivní", "probíhá", "active"]) -> "active"
      String.contains?(status_lower, ["ukončen", "concluded", "finished"]) -> "concluded"
      String.contains?(status_lower, ["pozastaven", "suspended"]) -> "suspended"
      true -> status_text
    end
  end

  defp extract_detail_field(document, field_names) when is_list(field_names) do
    selectors =
      Enum.flat_map(field_names, fn name ->
        [
          ".#{name}",
          "##{name}",
          "dt:fl-contains('#{String.capitalize(name)}') + dd",
          "[data-field='#{name}']",
          ".field-#{name} .value",
          "label:fl-contains('#{String.capitalize(name)}') + span"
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

  defp normalize_phase(phase_text) do
    phase_lower = String.downcase(phase_text)

    cond do
      String.contains?(phase_lower, ["šetření", "investigation"]) -> "investigation"
      String.contains?(phase_lower, ["výkon", "execution"]) -> "execution"
      String.contains?(phase_lower, ["rozdělování", "distribution"]) -> "distribution"
      String.contains?(phase_lower, ["ukončeno", "concluded"]) -> "concluded"
      true -> phase_text
    end
  end

  defp extract_email(nil), do: nil
  defp extract_email("mailto:" <> email), do: email
  defp extract_email(email), do: email

  defp extract_email_from_text(text) do
    case Regex.run(~r/([a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,})/, text) do
      [_, email] -> email
      _ -> nil
    end
  end

  defp extract_executor_from_name(office_name) do
    case Regex.run(~r/[-–—]\s*(JUDr\.\s+.+)$/, office_name) do
      [_, executor] -> executor
      _ -> nil
    end
  end

  defp extract_district_from_address(address) do
    case Regex.run(~r/,?\s*\d{3}\s?\d{2}\s+([^,]+)/, address) do
      [_, district] -> district |> String.trim()
      _ -> nil
    end
  end

  defp normalize_phone(phone_text) do
    cleaned =
      phone_text
      |> String.replace(~r/\s+/, " ")
      |> String.trim()

    # Already in international format
    if String.starts_with?(cleaned, "+420") do
      cleaned
    else
      case Regex.run(~r/^(\d{3})\s*(\d{3})\s*(\d{3})$/, cleaned) do
        [_, p1, p2, p3] -> "+420 #{p1} #{p2} #{p3}"
        _ -> cleaned
      end
    end
  end

  ## Circuit Breaker Implementation

  defp check_circuit_breaker do
    case Process.get(@circuit_breaker_key) do
      {failures, last_failure} when failures >= @circuit_breaker_threshold ->
        time_since_failure = System.monotonic_time(:millisecond) - last_failure

        if time_since_failure >= @circuit_breaker_timeout do
          Logger.info("Executors circuit breaker timeout expired, allowing request")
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
          Logger.error("Executors circuit breaker opened after #{new_failures} failures")
        end

      nil ->
        Process.put(@circuit_breaker_key, {1, System.monotonic_time(:millisecond)})
    end
  end

  defp reset_circuit_breaker do
    Process.put(@circuit_breaker_key, {0, nil})
  end
end
