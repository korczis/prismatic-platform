defmodule Prismatic.OSINT.CzechLegal.Clients.Executors do
  @moduledoc """
  Client for enforcement proceeding searches (exekuce.cz).

  Connects to the Czech enforcement proceedings database to search for debtors,
  enforcement proceedings, and executor office information.

  ## Capabilities

  - Debtor searches in enforcement proceedings
  - Executor office identification
  - Proceeding status tracking
  - Amount owed aggregation

  ## API Endpoints

  - Search: https://www.exekuce.cz/vyhledavani-search
  - Detail: https://www.exekuce.cz/detail/{case_number}

  ## Rate Limiting

  - Rate limit: 2 requests/second (conservative for production use)
  - Circuit breaker: Opens after 5 consecutive failures for 60 seconds
  - Exponential backoff: 100ms, 200ms, 400ms, 800ms

  ## Data Retrieved

  - Debtor identification (name, birth number, IČO)
  - Enforcement case numbers
  - Executor office and contact information
  - Amount owed and proceeding status
  - Proceeding start and end dates

  ## Performance

  - Timeout: 10 seconds per request
  - Max retries: 3 with exponential backoff
  - Connection pooling: Enabled via Req
  - Telemetry: Full instrumentation

  ## Examples

      # Search for debtor by name
      {:ok, proceedings} = Executors.search_debtor("Jan Novák")

      # Get proceeding details
      {:ok, details} = Executors.get_proceeding_details("EX12345/2024")

      # List all executor offices
      {:ok, offices} = Executors.list_executor_offices()
  """

  alias Prismatic.OSINT.CzechLegal.Clients.{Base, RateLimiter}
  require Logger

  @behaviour Prismatic.OSINT.CzechLegal.Clients.Behaviour

  @base_url "https://www.exekuce.cz"
  @search_endpoint "#{@base_url}/vyhledavani-search"
  @detail_endpoint "#{@base_url}/detail"
  @offices_endpoint "#{@base_url}/exekutorske-urady"

  # 2 requests per second
  @rate_limit {2, :second}
  # 10 seconds
  @request_timeout 10_000
  @max_retries 3
  @circuit_breaker_threshold 5
  # 60 seconds
  @circuit_breaker_timeout 60_000

  # Circuit breaker state
  @circuit_breaker_key :executors_circuit_breaker

  # Public API

  @doc """
  Search for enforcement proceedings by debtor name.

  Returns list of matching enforcement proceedings with basic information.

  ## Parameters

  - `debtor_name` - Full or partial name of the debtor

  ## Returns

  - `{:ok, list(map())}` - List of proceedings
  - `{:error, reason}` - Error occurred

  ## Examples

      iex> Executors.search_debtor("Jan Novák")
      {:ok, [
        %{
          case_number: "EX12345/2024",
          debtor_name: "Jan Novák",
          executor_office: "Praha 1",
          amount_owed: #Decimal<1500000>,
          status: "active"
        }
      ]}
  """
  @spec search_debtor(String.t()) :: {:ok, list(map())} | {:error, term()}
  def search_debtor(debtor_name) when is_binary(debtor_name) do
    sanitized_name = Base.sanitize_query(debtor_name)

    Logger.info("Executors search by name: #{sanitized_name}")

    with :ok <- check_circuit_breaker(),
         :ok <- RateLimiter.check_rate(__MODULE__, @rate_limit),
         {:ok, response_body} <- do_search_request(sanitized_name) do
      parse_search_results(response_body, sanitized_name)
    else
      {:error, :circuit_open} = error ->
        Logger.warning("Executors circuit breaker is open")
        error

      {:error, :rate_limited} = error ->
        Logger.info("Executors rate limited")
        error

      {:error, reason} = error ->
        record_failure()
        Logger.error("Executors search failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Get detailed information about a specific enforcement proceeding.

  ## Parameters

  - `case_number` - The enforcement case number (e.g., "EX12345/2024")

  ## Returns

  - `{:ok, map()}` - Proceeding details
  - `{:error, reason}` - Error occurred

  ## Examples

      iex> Executors.get_proceeding_details("EX12345/2024")
      {:ok, %{
        case_number: "EX12345/2024",
        debtor_name: "Jan Novák",
        debtor_birth_number: "850101/1234",
        executor_office: "Praha 1",
        executor_name: "JUDr. Petr Svoboda",
        amount_owed: #Decimal<1500000>,
        start_date: ~D[2024-01-15],
        status: "active",
        reason: "Unpaid debt"
      }}
  """
  @spec get_proceeding_details(String.t()) :: {:ok, map()} | {:error, term()}
  def get_proceeding_details(case_number) when is_binary(case_number) do
    Logger.info("Executors detail fetch: #{case_number}")

    with :ok <- check_circuit_breaker(),
         :ok <- RateLimiter.check_rate(__MODULE__, @rate_limit),
         {:ok, response_body} <- do_detail_request(case_number) do
      parse_proceeding_details(response_body, case_number)
    else
      {:error, :circuit_open} = error ->
        Logger.warning("Executors circuit breaker is open")
        error

      {:error, :rate_limited} = error ->
        Logger.info("Executors rate limited")
        error

      {:error, reason} = error ->
        record_failure()
        Logger.error("Executors detail fetch failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  List all executor offices in the Czech Republic.

  Returns list of executor offices with contact information.

  ## Returns

  - `{:ok, list(map())}` - List of executor offices
  - `{:error, reason}` - Error occurred

  ## Examples

      iex> Executors.list_executor_offices()
      {:ok, [
        %{
          name: "Exekutorský úřad Praha 1",
          executor_name: "JUDr. Petr Svoboda",
          address: "Václavské náměstí 1, Praha 1",
          phone: "+420 123 456 789",
          email: "urad@exekutor-praha1.cz"
        }
      ]}
  """
  @spec list_executor_offices() :: {:ok, list(map())} | {:error, term()}
  def list_executor_offices do
    Logger.info("Fetching list of executor offices")

    with :ok <- check_circuit_breaker(),
         :ok <- RateLimiter.check_rate(__MODULE__, @rate_limit),
         {:ok, response_body} <- do_offices_request() do
      parse_offices_list(response_body)
    else
      {:error, :circuit_open} = error ->
        Logger.warning("Executors circuit breaker is open")
        error

      {:error, :rate_limited} = error ->
        Logger.info("Executors rate limited")
        error

      {:error, reason} = error ->
        record_failure()
        Logger.error("Executors offices fetch failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Health check for Executors API.

  Returns `:healthy` if the service is responding, error otherwise.
  """
  @spec health_check() :: {:ok, :healthy} | {:error, term()}
  def health_check do
    case Base.get(@base_url, timeout: 5_000) do
      {:ok, _} ->
        reset_circuit_breaker()
        {:ok, :healthy}

      {:error, reason} ->
        {:error, reason}
    end
  end

  # Private HTTP Request Functions

  defp do_search_request(debtor_name) do
    params = [
      {"jmeno", debtor_name},
      {"typ", "debtor"}
    ]

    start_time = System.monotonic_time(:microsecond)

    result =
      Base.get(@search_endpoint,
        params: params,
        timeout: @request_timeout,
        retry_attempts: @max_retries
      )

    duration = System.monotonic_time(:microsecond) - start_time

    emit_telemetry(:search, result, %{
      debtor_name: debtor_name,
      duration: duration
    })

    case result do
      {:ok, _} = success ->
        record_success()
        success

      {:error, :rate_limited} ->
        RateLimiter.handle_rate_limit_hit(__MODULE__)
        result

      error ->
        error
    end
  end

  defp do_detail_request(case_number) do
    detail_url = "#{@detail_endpoint}/#{URI.encode(case_number)}"

    start_time = System.monotonic_time(:microsecond)

    result =
      Base.get(detail_url,
        timeout: @request_timeout,
        retry_attempts: @max_retries
      )

    duration = System.monotonic_time(:microsecond) - start_time

    emit_telemetry(:detail, result, %{
      case_number: case_number,
      duration: duration
    })

    case result do
      {:ok, _} = success ->
        record_success()
        success

      {:error, :rate_limited} ->
        RateLimiter.handle_rate_limit_hit(__MODULE__)
        result

      error ->
        error
    end
  end

  defp do_offices_request do
    start_time = System.monotonic_time(:microsecond)

    result =
      Base.get(@offices_endpoint,
        timeout: @request_timeout,
        retry_attempts: @max_retries
      )

    duration = System.monotonic_time(:microsecond) - start_time

    emit_telemetry(:offices, result, %{duration: duration})

    case result do
      {:ok, _} = success ->
        record_success()
        success

      {:error, :rate_limited} ->
        RateLimiter.handle_rate_limit_hit(__MODULE__)
        result

      error ->
        error
    end
  end

  # Private Parsing Functions

  # Move these after all parse_proceeding_details clauses for grouping

  defp extract_search_proceedings(document) do
    # Extract proceeding rows from search results table
    # Typical structure: <tr class="result-row"> with cells containing case data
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

  defp extract_ico_from_text(text) do
    # Extract IČO from text like "Company Name (IČO: 12345678)"
    case Regex.run(~r/IČO:?\s*(\d{8})/, text) do
      [_, ico] -> ico
      _ -> nil
    end
  end

  defp parse_czech_amount(text) do
    # Parse Czech currency format: "1 500 000 Kč" or "1,500,000.00"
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
    # Parse Czech date format: "DD.MM.YYYY" or "YYYY-MM-DD"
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
    # Normalize Czech status terms to English
    status_lower = String.downcase(status_text)

    cond do
      String.contains?(status_lower, ["aktivní", "probíhá", "active"]) -> "active"
      String.contains?(status_lower, ["ukončen", "concluded", "finished"]) -> "concluded"
      String.contains?(status_lower, ["pozastaven", "suspended"]) -> "suspended"
      true -> status_text
    end
  end

  # Move these after all parse_offices_list clauses for grouping

  defp extract_proceeding_details(document, case_number) do
    # Extract details from structured detail page
    # Common patterns: definition lists <dl>, labeled divs, detail tables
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
      fetched_at: DateTime.utc_now(),
      source_url: "#{@detail_endpoint}/#{case_number}",
      raw_data: nil
    }
  end

  defp extract_detail_field(document, field_names) when is_list(field_names) do
    # Try multiple field name variations (Czech + English, different CSS patterns)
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
    # Normalize Czech phase terms to English
    phase_lower = String.downcase(phase_text)

    cond do
      String.contains?(phase_lower, ["šetření", "investigation"]) -> "investigation"
      String.contains?(phase_lower, ["výkon", "execution"]) -> "execution"
      String.contains?(phase_lower, ["rozdělování", "distribution"]) -> "distribution"
      String.contains?(phase_lower, ["ukončeno", "concluded"]) -> "concluded"
      true -> phase_text
    end
  end

  # Grouped parse_search_results clauses
  defp parse_search_results(body, _search_term) when is_binary(body) do
    # Production HTML parsing with Floki for executors search results
    Logger.debug("Parsing Executors search results with Floki")

    with {:ok, document} <- Floki.parse_document(body),
         proceedings <- extract_search_proceedings(document) do
      {:ok, proceedings}
    else
      {:error, reason} ->
        Logger.warning("Failed to parse Executors HTML: #{inspect(reason)}, returning empty")
        {:ok, []}
    end
  end

  defp parse_search_results(json, _search_term) when is_map(json) do
    # Handle JSON response
    Logger.debug("Parsing Executors JSON search results")

    proceedings =
      json
      |> Map.get("results", [])
      |> Enum.map(&map_json_to_proceeding/1)

    {:ok, proceedings}
  end

  # Grouped parse_proceeding_details clauses
  defp parse_proceeding_details(body, case_number) when is_binary(body) do
    # Production HTML parsing with Floki for executor proceeding details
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

  defp parse_proceeding_details(json, case_number) when is_map(json) do
    # Handle JSON response
    Logger.debug("Parsing Executors JSON proceeding details")

    details =
      json
      |> Map.put("case_number", case_number)
      |> map_json_to_details()

    {:ok, details}
  end

  # Grouped parse_offices_list clauses
  defp parse_offices_list(body) when is_binary(body) do
    # Production HTML parsing with Floki for executor offices directory
    Logger.debug("Parsing Executors offices list with Floki")

    with {:ok, document} <- Floki.parse_document(body),
         offices <- extract_executor_offices(document) do
      {:ok, offices}
    else
      {:error, reason} ->
        Logger.warning(
          "Failed to parse Executors offices HTML: #{inspect(reason)}, returning empty"
        )

        {:ok, []}
    end
  end

  defp parse_offices_list(json) when is_map(json) do
    # Handle JSON response
    offices =
      json
      |> Map.get("offices", [])
      |> Enum.map(&map_json_to_office/1)

    {:ok, offices}
  end

  defp extract_executor_offices(document) do
    # Extract office entries from directory listing
    # Common patterns: <div class="office">, <tr class="office-row">, <article class="executor">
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

  defp extract_email(nil), do: nil
  defp extract_email("mailto:" <> email), do: email
  defp extract_email(email), do: email

  defp extract_email_from_text(text) do
    # Extract email from free-form text using regex
    case Regex.run(~r/([a-zA-Z0-9._%+-]+@[a-zA-Z0-9.-]+\.[a-zA-Z]{2,})/, text) do
      [_, email] -> email
      _ -> nil
    end
  end

  defp extract_executor_from_name(office_name) do
    # Extract executor name from office name like "Exekutorský úřad Praha 1 - JUDr. Jan Novák"
    case Regex.run(~r/[-–—]\s*(JUDr\.\s+.+)$/, office_name) do
      [_, executor] -> executor
      _ -> nil
    end
  end

  defp extract_district_from_address(address) do
    # Extract district from address like "Václavské náměstí 1, 110 00 Praha 1"
    case Regex.run(~r/,?\s*\d{3}\s?\d{2}\s+([^,]+)/, address) do
      [_, district] -> district |> String.trim()
      _ -> nil
    end
  end

  defp normalize_phone(phone_text) do
    # Normalize Czech phone format to international format
    cleaned =
      phone_text
      |> String.replace(~r/\s+/, " ")
      |> String.trim()

    # Already in international format
    if String.starts_with?(cleaned, "+420") do
      cleaned
      # Add +420 prefix if missing
    else
      case Regex.run(~r/^(\d{3})\s*(\d{3})\s*(\d{3})$/, cleaned) do
        [_, p1, p2, p3] -> "+420 #{p1} #{p2} #{p3}"
        _ -> cleaned
      end
    end
  end

  # JSON Mapping Functions (for when API returns JSON)

  defp map_json_to_proceeding(json) do
    %{
      case_number: Map.get(json, "caseNumber"),
      debtor_name: Map.get(json, "debtorName"),
      debtor_ico: Map.get(json, "debtorIco"),
      executor_office: Map.get(json, "executorOffice"),
      executor_name: Map.get(json, "executorName"),
      amount_owed: parse_decimal(Map.get(json, "amountOwed")),
      start_date: parse_date(Map.get(json, "startDate")),
      status: Map.get(json, "status"),
      source_url: @search_endpoint
    }
  end

  defp map_json_to_details(json) do
    %{
      case_number: Map.get(json, "case_number"),
      debtor_name: Map.get(json, "debtorName"),
      debtor_birth_number: Map.get(json, "debtorBirthNumber"),
      debtor_address: Map.get(json, "debtorAddress"),
      executor_office: Map.get(json, "executorOffice"),
      executor_name: Map.get(json, "executorName"),
      executor_contact: Map.get(json, "executorContact"),
      amount_owed: parse_decimal(Map.get(json, "amountOwed")),
      creditor_name: Map.get(json, "creditorName"),
      reason: Map.get(json, "reason"),
      start_date: parse_date(Map.get(json, "startDate")),
      end_date: parse_date(Map.get(json, "endDate")),
      status: Map.get(json, "status"),
      phase: Map.get(json, "phase"),
      fetched_at: DateTime.utc_now(),
      source_url: "#{@detail_endpoint}/#{Map.get(json, "case_number")}"
    }
  end

  defp map_json_to_office(json) do
    %{
      name: Map.get(json, "name"),
      executor_name: Map.get(json, "executorName"),
      address: Map.get(json, "address"),
      phone: Map.get(json, "phone"),
      email: Map.get(json, "email"),
      website: Map.get(json, "website"),
      district: Map.get(json, "district")
    }
  end

  # Utility Functions

  defp parse_decimal(nil), do: nil

  defp parse_decimal(value) when is_binary(value) do
    Decimal.new(value)
  end

  defp parse_decimal(value) when is_number(value) do
    Decimal.new(value)
  end

  defp parse_date(nil), do: nil

  defp parse_date(value) when is_binary(value) do
    case Date.from_iso8601(value) do
      {:ok, date} -> date
      {:error, _} -> nil
    end
  end

  # Circuit Breaker Implementation

  defp check_circuit_breaker do
    case Process.get(@circuit_breaker_key) do
      {failures, last_failure} when failures >= @circuit_breaker_threshold ->
        time_since_failure = System.monotonic_time(:millisecond) - last_failure

        if time_since_failure >= @circuit_breaker_timeout do
          # Circuit breaker timeout expired, allow request
          Logger.info("Executors circuit breaker timeout expired, allowing request")
          :ok
        else
          # Circuit breaker still open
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
        Process.put(@circuit_breaker_key, {failures + 1, System.monotonic_time(:millisecond)})

      nil ->
        Process.put(@circuit_breaker_key, {1, System.monotonic_time(:millisecond)})
    end
  end

  defp reset_circuit_breaker do
    Process.put(@circuit_breaker_key, {0, nil})
  end

  # Telemetry

  defp emit_telemetry(operation, result, metadata) do
    status =
      case result do
        {:ok, _} -> :success
        {:error, :rate_limited} -> :rate_limited
        {:error, :circuit_open} -> :circuit_open
        {:error, _} -> :error
      end

    :telemetry.execute(
      [:prismatic_osint, :api, :request],
      %{},
      Map.merge(metadata, %{
        client: __MODULE__,
        operation: operation,
        status: status
      })
    )
  end
end
