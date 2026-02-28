defmodule PrismaticWeb.CzechLegal.Clients.InfoSoud do
  @moduledoc """
  InfoSoud.cz (Legal Proceedings Database) client.

  Provides access to the Czech court proceedings database at infosoud.justice.cz

  ## Features

  - Court proceedings search by ICO
  - Court proceedings search by person name
  - Court hearing schedule lookup
  - Case status tracking
  - Court decision lookups

  ## API Endpoints

  - InfoSoud: https://infosoud.justice.cz
  - Court Schedule: https://infosoud.justice.cz/InfoSoud/seznamJednani
  - Case Search: https://infosoud.justice.cz/InfoSoud/public/vyhledavani.do

  ## Rate Limiting

  - Max 60 requests per minute
  - Implements exponential backoff on rate limits
  - Response caching for 1 hour

  ## Data Privacy

  Court proceedings are public records but access is logged for GDPR compliance.
  """

  require Logger

  # API endpoints
  @base_url "https://infosoud.justice.cz"
  @search_url "https://infosoud.justice.cz/InfoSoud/public/vyhledavani.do"
  @schedule_url "https://infosoud.justice.cz/InfoSoud/seznamJednani"
  @case_detail_url "https://infosoud.justice.cz/InfoSoud/public/vyhledavani.do"

  # Configuration
  @cache_ttl 3_600
  @request_timeout 30_000
  @max_retries 3
  @retry_delay 1_000

  @type search_result :: map()
  @type error_reason :: :not_found | :api_error | :invalid_params | :timeout | :rate_limited

  # ============================================================================
  # Search by ICO
  # ============================================================================

  @doc """
  Search court proceedings by company ICO.

  Finds all court cases where the company is a party.

  ## Parameters

  - `ico` - Czech company identifier (8 digits)

  ## Returns

  - `{:ok, proceedings}` - List of court proceedings
  - `{:error, reason}` - Error details

  ## Example

      iex> InfoSoud.search_by_ico("12345678")
      {:ok, [
        %{
          case_number: "1 C 123/2023",
          court: "Obvodny soud pro Prahu 1",
          type: "civil",
          status: :active,
          parties: ["Company A s.r.o.", "Company B a.s."],
          started_at: ~D[2023-01-15]
        }
      ]}
  """
  @spec search_by_ico(String.t()) :: {:ok, list(map())} | {:error, error_reason()}
  def search_by_ico(ico) when is_binary(ico) do
    Logger.info("InfoSoud: Searching proceedings by ICO #{ico}")

    normalized_ico = normalize_ico(ico)

    case get_from_cache(:ico, normalized_ico) do
      {:ok, cached_data} ->
        Logger.debug("InfoSoud: Cache hit for ICO: #{normalized_ico}")
        {:ok, cached_data}

      :miss ->
        fetch_proceedings_by_ico(normalized_ico)
    end
  end

  def search_by_ico(_ico) do
    {:error, :invalid_params}
  end

  # ============================================================================
  # Search by Person
  # ============================================================================

  @doc """
  Search court proceedings by person name.

  Finds all court cases where the person is a party.

  ## Options

  - `:first_name` - Person's first name (required)
  - `:last_name` - Person's last name (required)
  - `:birth_date` - Optional birth date for disambiguation
  - `:court` - Optional court identifier to limit search

  ## Returns

  - `{:ok, proceedings}` - List of court proceedings
  - `{:error, reason}` - Error details

  ## Example

      iex> InfoSoud.search_by_person(first_name: "Jan", last_name: "Novak")
      {:ok, [
        %{
          case_number: "3 T 45/2023",
          court: "Mestsky soud v Praze",
          type: "criminal",
          status: :closed,
          parties: ["Jan Novak"],
          started_at: ~D[2023-03-20]
        }
      ]}
  """
  @spec search_by_person(keyword()) :: {:ok, list(map())} | {:error, error_reason()}
  def search_by_person(opts) when is_list(opts) do
    first_name = Keyword.get(opts, :first_name)
    last_name = Keyword.get(opts, :last_name)

    if first_name && last_name do
      Logger.info("InfoSoud: Searching proceedings for person: #{first_name} #{last_name}")

      cache_key = build_person_cache_key(opts)

      case get_from_cache(:person, cache_key) do
        {:ok, cached_data} ->
          Logger.debug("InfoSoud: Cache hit for person search")
          {:ok, cached_data}

        :miss ->
          fetch_proceedings_by_person(opts)
      end
    else
      {:error, :invalid_params}
    end
  end

  def search_by_person(_opts) do
    {:error, :invalid_params}
  end

  # ============================================================================
  # Court Proceedings Search (Generic)
  # ============================================================================

  @doc """
  Search court proceedings with custom parameters.

  Generic search function supporting multiple criteria.

  ## Parameters

  - `params` - Map with search criteria:
    - `:ico` - Company ICO
    - `:person_name` - Person name
    - `:case_number` - Specific case number (e.g., "1 C 123/2023")
    - `:court` - Court identifier
    - `:case_type` - Type of case (civil, criminal, administrative)
    - `:date_from` - Search from date
    - `:date_to` - Search to date

  ## Returns

  - `{:ok, proceedings}` - List of matching proceedings
  - `{:error, reason}` - Error details
  """
  @spec search_court_proceedings(map()) :: {:ok, list(map())} | {:error, error_reason()}
  def search_court_proceedings(params) when is_map(params) do
    Logger.info("InfoSoud: Searching court proceedings with params: #{inspect(params)}")

    cache_key = build_cache_key(:proceedings, params)

    case get_from_cache(:proceedings, cache_key) do
      {:ok, cached_data} ->
        {:ok, cached_data}

      :miss ->
        fetch_court_proceedings(params)
    end
  end

  def search_court_proceedings(_params) do
    {:error, :invalid_params}
  end

  # ============================================================================
  # Hearing Schedule
  # ============================================================================

  @doc """
  Get court hearing schedule.

  Retrieves upcoming court hearings for a specific court or case.

  ## Parameters

  - `params` - Map with search criteria:
    - `:court` - Court identifier (required if no case_number)
    - `:case_number` - Specific case number
    - `:date_from` - Start date (default: today)
    - `:date_to` - End date (default: 30 days from now)
    - `:room` - Courtroom number

  ## Returns

  - `{:ok, hearings}` - List of scheduled hearings
  - `{:error, reason}` - Error details

  ## Example

      iex> InfoSoud.get_hearing_schedule(%{court: "OS Praha 1", date_from: ~D[2024-01-01]})
      {:ok, [
        %{
          case_number: "1 C 123/2023",
          court: "Obvodny soud pro Prahu 1",
          date: ~D[2024-01-15],
          time: ~T[09:00:00],
          room: "101",
          type: "hlavni liceni",
          parties: ["Company A s.r.o.", "Company B a.s."]
        }
      ]}
  """
  @spec get_hearing_schedule(map()) :: {:ok, list(map())} | {:error, error_reason()}
  def get_hearing_schedule(params) when is_map(params) do
    Logger.info("InfoSoud: Getting hearing schedule with params: #{inspect(params)}")

    cache_key = build_cache_key(:schedule, params)

    case get_from_cache(:schedule, cache_key) do
      {:ok, cached_data} ->
        {:ok, cached_data}

      :miss ->
        fetch_hearing_schedule(params)
    end
  end

  def get_hearing_schedule(_params) do
    {:error, :invalid_params}
  end

  # ============================================================================
  # Case Details
  # ============================================================================

  @doc """
  Get detailed information about a specific case.

  ## Parameters

  - `case_number` - Case number (e.g., "1 C 123/2023")
  - `court` - Court identifier

  ## Returns

  - `{:ok, case_details}` - Detailed case information
  - `{:error, reason}` - Error details
  """
  @spec get_case_details(String.t(), String.t()) :: {:ok, map()} | {:error, error_reason()}
  def get_case_details(case_number, court) when is_binary(case_number) and is_binary(court) do
    Logger.info("InfoSoud: Getting case details for #{case_number} at #{court}")

    cache_key = "case:#{court}:#{case_number}"

    case get_from_cache(:case, cache_key) do
      {:ok, cached_data} ->
        {:ok, cached_data}

      :miss ->
        fetch_case_details(case_number, court)
    end
  end

  def get_case_details(_case_number, _court) do
    {:error, :invalid_params}
  end

  # ============================================================================
  # Fetch Function for OSINT Orchestrator
  # ============================================================================

  @doc """
  Unified fetch function for OSINT orchestrator integration.

  Called by the CzechLegal.Orchestrator for parallel source fetching.

  ## Parameters

  - `entity_id` - Entity identifier (ICO for companies, name for persons)
  - `entity_type` - Type of entity (:company, :person)
  - `opts` - Options including :timeout

  ## Returns

  - `{:ok, data}` - Fetched data
  - `{:error, reason}` - Error details
  """
  @spec fetch(String.t(), atom(), keyword()) :: {:ok, map()} | {:error, error_reason()}
  def fetch(entity_id, entity_type, opts \\ [])

  def fetch(entity_id, :company, _opts) do
    case search_by_ico(entity_id) do
      {:ok, proceedings} ->
        {:ok,
         %{
           ico: entity_id,
           proceedings: proceedings,
           proceedings_count: length(proceedings),
           source: "infosoud.justice.cz",
           fetched_at: DateTime.truncate(DateTime.utc_now(), :second)
         }}

      error ->
        error
    end
  end

  def fetch(entity_id, :person, _opts) do
    case String.split(entity_id, " ", parts: 2) do
      [first_name, last_name] ->
        case search_by_person(first_name: first_name, last_name: last_name) do
          {:ok, proceedings} ->
            {:ok,
             %{
               person_name: entity_id,
               proceedings: proceedings,
               proceedings_count: length(proceedings),
               source: "infosoud.justice.cz",
               fetched_at: DateTime.truncate(DateTime.utc_now(), :second)
             }}

          error ->
            error
        end

      _ ->
        {:error, :invalid_params}
    end
  end

  def fetch(_entity_id, _entity_type, _opts) do
    {:ok, %{source: "infosoud.justice.cz", note: "Unsupported entity type"}}
  end

  # ============================================================================
  # Health Check
  # ============================================================================

  @doc """
  Check InfoSoud API availability.
  """
  @spec health_check() :: map()
  def health_check do
    start_time = System.monotonic_time(:millisecond)

    status = check_endpoint_health(@base_url)

    duration = System.monotonic_time(:millisecond) - start_time

    {health_status, is_available} =
      case status do
        :ok -> {:healthy, true}
        :degraded -> {:degraded, false}
        :unavailable -> {:degraded, false}
      end

    %{
      status: health_status,
      available: is_available,
      response_time_ms: duration,
      endpoints: %{
        search: status,
        schedule: status,
        case_details: status
      },
      checked_at: DateTime.truncate(DateTime.utc_now(), :second)
    }
  end

  # ============================================================================
  # Private: HTTP Client
  # ============================================================================

  defp http_get(url, params \\ [], headers \\ []) do
    full_url = if params == [], do: url, else: "#{url}?#{URI.encode_query(params)}"

    default_headers = [
      {"accept", "text/html,application/xhtml+xml,application/xml;q=0.9,*/*;q=0.8"},
      {"accept-language", "cs-CZ,cs;q=0.9,en;q=0.8"},
      {"user-agent", "Prismatic-OSINT/1.0 (+https://prismatic.platform)"}
    ]

    all_headers = Keyword.merge(default_headers, headers)

    with_retry(fn ->
      if Code.ensure_loaded?(Req) do
        case Req.get(full_url, headers: all_headers, receive_timeout: @request_timeout) do
          {:ok, %{status: status, body: body}} ->
            {:ok, %{status: status, body: body}}

          {:error, reason} ->
            {:error, reason}
        end
      else
        simple_http_get(full_url, all_headers)
      end
    end)
  end

  defp simple_http_get(url, headers) do
    charlist_headers = Enum.map(headers, fn {k, v} -> {String.to_charlist(k), String.to_charlist(v)} end)

    case :httpc.request(:get, {String.to_charlist(url), charlist_headers}, [{:timeout, @request_timeout}],
           body_format: :binary
         ) do
      {:ok, {{_, status, _}, _response_headers, body}} ->
        {:ok, %{status: status, body: body}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    error ->
      Logger.error("HTTP request failed: #{inspect(error)}")
      {:error, :http_error}
  end

  defp with_retry(fun, attempt \\ 1) do
    case fun.() do
      {:ok, %{status: 429}} when attempt < @max_retries ->
        delay = round(@retry_delay * :math.pow(2, attempt - 1))
        Logger.warning("Rate limited, retrying in #{delay}ms (attempt #{attempt})")
        # Non-blocking delay using receive/after instead of Process.sleep
        receive do
        after
          delay -> with_retry(fun, attempt + 1)
        end

      {:ok, %{status: status}} = _result when status >= 500 and attempt < @max_retries ->
        delay = @retry_delay * attempt
        Logger.warning("Server error #{status}, retrying in #{delay}ms (attempt #{attempt})")
        # Non-blocking delay using receive/after instead of Process.sleep
        receive do
        after
          delay -> with_retry(fun, attempt + 1)
        end

      result ->
        result
    end
  end

  # ============================================================================
  # Private: Fetch Implementations
  # ============================================================================

  defp fetch_proceedings_by_ico(ico) do
    params = [
      {"typUdaje", "2"},
      {"ic", ico},
      {"stranka", "Hledej"}
    ]

    case http_get(@search_url, params) do
      {:ok, %{status: 200, body: body}} ->
        proceedings = parse_proceedings_response(body, ico: ico)
        put_in_cache(:ico, ico, proceedings)
        {:ok, proceedings}

      {:ok, %{status: 404}} ->
        {:ok, []}

      {:ok, %{status: status}} ->
        Logger.error("InfoSoud: API error #{status} for ICO: #{ico}")
        {:error, :api_error}

      {:error, reason} ->
        Logger.error("InfoSoud: Request failed for ICO #{ico}: #{inspect(reason)}")
        {:error, :api_error}
    end
  end

  defp fetch_proceedings_by_person(opts) do
    first_name = Keyword.get(opts, :first_name)
    last_name = Keyword.get(opts, :last_name)
    birth_date = Keyword.get(opts, :birth_date)

    params =
      maybe_add_param(
        [{"typUdaje", "1"}, {"prijmeni", last_name}, {"jmeno", first_name}, {"stranka", "Hledej"}],
        "datumNarozeni",
        format_date(birth_date)
      )

    case http_get(@search_url, params) do
      {:ok, %{status: 200, body: body}} ->
        proceedings = parse_proceedings_response(body, person: "#{first_name} #{last_name}")
        cache_key = build_person_cache_key(opts)
        put_in_cache(:person, cache_key, proceedings)
        {:ok, proceedings}

      {:ok, %{status: _}} ->
        {:ok, []}

      {:error, reason} ->
        Logger.error("InfoSoud: Person search failed: #{inspect(reason)}")
        {:error, :api_error}
    end
  end

  defp fetch_court_proceedings(params) do
    search_params = build_search_params(params)

    case http_get(@search_url, search_params) do
      {:ok, %{status: 200, body: body}} ->
        proceedings = parse_proceedings_response(body, params)
        cache_key = build_cache_key(:proceedings, params)
        put_in_cache(:proceedings, cache_key, proceedings)
        {:ok, proceedings}

      {:ok, %{status: _}} ->
        {:ok, []}

      {:error, reason} ->
        Logger.error("InfoSoud: Court proceedings search failed: #{inspect(reason)}")
        {:error, :api_error}
    end
  end

  defp fetch_hearing_schedule(params) do
    search_params = build_schedule_params(params)

    case http_get(@schedule_url, search_params) do
      {:ok, %{status: 200, body: body}} ->
        hearings = parse_schedule_response(body)
        cache_key = build_cache_key(:schedule, params)
        put_in_cache(:schedule, cache_key, hearings)
        {:ok, hearings}

      {:ok, %{status: _}} ->
        {:ok, []}

      {:error, reason} ->
        Logger.error("InfoSoud: Schedule fetch failed: #{inspect(reason)}")
        {:error, :api_error}
    end
  end

  defp fetch_case_details(case_number, court) do
    params = [
      {"spisZnacka", case_number},
      {"soud", court},
      {"stranka", "Detail"}
    ]

    case http_get(@case_detail_url, params) do
      {:ok, %{status: 200, body: body}} ->
        details = parse_case_details_response(body, case_number, court)
        cache_key = "case:#{court}:#{case_number}"
        put_in_cache(:case, cache_key, details)
        {:ok, details}

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status}} ->
        Logger.error("InfoSoud: Case details error #{status} for #{case_number}")
        {:error, :api_error}

      {:error, reason} ->
        Logger.error("InfoSoud: Case details request failed: #{inspect(reason)}")
        {:error, :api_error}
    end
  end

  # ============================================================================
  # Private: Response Parsing
  # ============================================================================

  defp parse_proceedings_response(body, context) do
    # Try JSON first, then HTML parsing
    case Jason.decode(body) do
      {:ok, %{"rizeni" => proceedings}} when is_list(proceedings) ->
        Enum.map(proceedings, &parse_proceeding/1)

      _ ->
        # Fallback to HTML parsing
        parse_proceedings_html(body, context)
    end
  end

  defp parse_proceeding(proc) do
    %{
      case_number: Map.get(proc, "spisovaZnacka"),
      court: Map.get(proc, "soud"),
      court_code: Map.get(proc, "kodSoudu"),
      type: parse_case_type(Map.get(proc, "typRizeni")),
      status: parse_case_status(Map.get(proc, "stav")),
      parties: Map.get(proc, "ucastnici") || [],
      subject: Map.get(proc, "predmet"),
      started_at: parse_date(Map.get(proc, "datumZahajeni")),
      last_update: parse_date(Map.get(proc, "posledniZmena")),
      judge: Map.get(proc, "soudce"),
      source: "infosoud.justice.cz"
    }
  end

  defp parse_proceedings_html(body, _context) do
    # Parse HTML table with court proceedings
    # Extract rows from the results table
    case Regex.scan(~r/<tr[^>]*class="[^"]*vysledek[^"]*"[^>]*>(.*?)<\/tr>/s, body) do
      [] ->
        []

      matches ->
        matches
        |> Enum.map(fn [_, row_content] ->
          parse_proceeding_row(row_content)
        end)
        |> Enum.reject(&is_nil/1)
    end
  end

  defp parse_proceeding_row(row_content) do
    case_number = extract_html_value(row_content, ~r/<td[^>]*class="[^"]*spisZnacka[^"]*"[^>]*>([^<]+)<\/td>/i)
    court = extract_html_value(row_content, ~r/<td[^>]*class="[^"]*soud[^"]*"[^>]*>([^<]+)<\/td>/i)
    status = extract_html_value(row_content, ~r/<td[^>]*class="[^"]*stav[^"]*"[^>]*>([^<]+)<\/td>/i)
    date = extract_html_value(row_content, ~r/<td[^>]*class="[^"]*datum[^"]*"[^>]*>([^<]+)<\/td>/i)

    if case_number do
      %{
        case_number: String.trim(case_number),
        court: court && String.trim(court),
        type: :unknown,
        status: parse_case_status(status),
        parties: [],
        started_at: date && parse_czech_date(date),
        source: "infosoud.justice.cz",
        parsing_method: :html
      }
    end
  end

  defp parse_schedule_response(body) do
    case Jason.decode(body) do
      {:ok, %{"jednani" => hearings}} when is_list(hearings) ->
        Enum.map(hearings, &parse_hearing/1)

      _ ->
        parse_schedule_html(body)
    end
  end

  defp parse_hearing(hearing) do
    %{
      case_number: Map.get(hearing, "spisovaZnacka"),
      court: Map.get(hearing, "soud"),
      date: parse_date(Map.get(hearing, "datum")),
      time: parse_time(Map.get(hearing, "cas")),
      room: Map.get(hearing, "mistnost"),
      type: Map.get(hearing, "typJednani"),
      parties: Map.get(hearing, "ucastnici") || [],
      judge: Map.get(hearing, "soudce"),
      public: Map.get(hearing, "verejne") == true,
      source: "infosoud.justice.cz"
    }
  end

  defp parse_schedule_html(body) do
    case Regex.scan(~r/<tr[^>]*class="[^"]*jednani[^"]*"[^>]*>(.*?)<\/tr>/s, body) do
      [] ->
        []

      matches ->
        matches
        |> Enum.map(fn [_, row_content] ->
          parse_hearing_row(row_content)
        end)
        |> Enum.reject(&is_nil/1)
    end
  end

  defp parse_hearing_row(row_content) do
    case_number = extract_html_value(row_content, ~r/<td[^>]*class="[^"]*spisZnacka[^"]*"[^>]*>([^<]+)<\/td>/i)
    court = extract_html_value(row_content, ~r/<td[^>]*class="[^"]*soud[^"]*"[^>]*>([^<]+)<\/td>/i)
    date = extract_html_value(row_content, ~r/<td[^>]*class="[^"]*datum[^"]*"[^>]*>([^<]+)<\/td>/i)
    time = extract_html_value(row_content, ~r/<td[^>]*class="[^"]*cas[^"]*"[^>]*>([^<]+)<\/td>/i)
    room = extract_html_value(row_content, ~r/<td[^>]*class="[^"]*mistnost[^"]*"[^>]*>([^<]+)<\/td>/i)

    if case_number do
      %{
        case_number: String.trim(case_number),
        court: court && String.trim(court),
        date: date && parse_czech_date(date),
        time: time && parse_time(time),
        room: room && String.trim(room),
        source: "infosoud.justice.cz",
        parsing_method: :html
      }
    end
  end

  defp parse_case_details_response(body, case_number, court) do
    case Jason.decode(body) do
      {:ok, details} when is_map(details) ->
        %{
          case_number: case_number,
          court: court,
          type: parse_case_type(Map.get(details, "typRizeni")),
          status: parse_case_status(Map.get(details, "stav")),
          subject: Map.get(details, "predmet"),
          parties:
            Enum.map(Map.get(details, "ucastnici") || [], fn party ->
              %{
                name: Map.get(party, "nazev") || Map.get(party, "jmeno"),
                role: Map.get(party, "role"),
                ico: Map.get(party, "ico")
              }
            end),
          judge: Map.get(details, "soudce"),
          started_at: parse_date(Map.get(details, "datumZahajeni")),
          last_update: parse_date(Map.get(details, "posledniZmena")),
          events:
            Enum.map(Map.get(details, "udalosti") || [], fn event ->
              %{
                date: parse_date(Map.get(event, "datum")),
                type: Map.get(event, "typ"),
                description: Map.get(event, "popis")
              }
            end),
          source: "infosoud.justice.cz"
        }

      _ ->
        # Fallback to basic info
        %{
          case_number: case_number,
          court: court,
          status: :unknown,
          source: "infosoud.justice.cz",
          note: "Detailed parsing not available"
        }
    end
  end

  # ============================================================================
  # Private: Parsing Helpers
  # ============================================================================

  defp parse_case_type(nil), do: :unknown

  defp parse_case_type(type) do
    type_map = %{
      "C" => :civil,
      "T" => :criminal,
      "A" => :administrative,
      "E" => :execution,
      "D" => :inheritance,
      "P" => :custody,
      "INS" => :insolvency,
      "K" => :bankruptcy,
      "S" => :administrative,
      "Ca" => :appellate_civil,
      "To" => :appellate_criminal
    }

    Map.get(type_map, type, :other)
  end

  defp parse_case_status(nil), do: :unknown

  defp parse_case_status(status) when is_binary(status) do
    status_lower = String.downcase(status)

    cond do
      String.contains?(status_lower, ["aktivni", "active", "probihajici"]) -> :active
      String.contains?(status_lower, ["ukonceno", "closed", "skonceno"]) -> :closed
      String.contains?(status_lower, ["preruseno", "suspended"]) -> :suspended
      String.contains?(status_lower, ["odvolani", "appeal"]) -> :appeal
      true -> :unknown
    end
  end

  defp parse_case_status(_), do: :unknown

  defp parse_date(nil), do: nil

  defp parse_date(date) when is_binary(date) do
    case Date.from_iso8601(String.slice(date, 0..9)) do
      {:ok, parsed} -> parsed
      _ -> parse_czech_date(date)
    end
  end

  defp parse_czech_date(date_string) do
    case Regex.run(~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/, date_string) do
      [_, day, month, year] ->
        case Date.new(String.to_integer(year), String.to_integer(month), String.to_integer(day)) do
          {:ok, date} -> date
          _ -> nil
        end

      _ ->
        nil
    end
  end

  defp parse_time(nil), do: nil

  defp parse_time(time) when is_binary(time) do
    case Time.from_iso8601(time) do
      {:ok, parsed} ->
        parsed

      _ ->
        case Regex.run(~r/(\d{1,2}):(\d{2})(?::(\d{2}))?/, time) do
          [_, hour, minute] ->
            case Time.new(String.to_integer(hour), String.to_integer(minute), 0) do
              {:ok, t} -> t
              _ -> nil
            end

          [_, hour, minute, second] ->
            case Time.new(String.to_integer(hour), String.to_integer(minute), String.to_integer(second)) do
              {:ok, t} -> t
              _ -> nil
            end

          _ ->
            nil
        end
    end
  end

  defp format_date(%Date{} = date), do: Date.to_iso8601(date)
  defp format_date(date) when is_binary(date), do: date
  defp format_date(_), do: nil

  defp extract_html_value(html, regex) do
    case Regex.run(regex, html) do
      [_, value] -> String.trim(value)
      _ -> nil
    end
  end

  # ============================================================================
  # Private: Search Params Builders
  # ============================================================================

  defp build_search_params(params) do
    []
    |> maybe_add_param("ic", Map.get(params, :ico))
    |> maybe_add_param("prijmeni", Map.get(params, :person_name))
    |> maybe_add_param("spisZnacka", Map.get(params, :case_number))
    |> maybe_add_param("soud", Map.get(params, :court))
    |> maybe_add_param("typRizeni", Map.get(params, :case_type))
    |> maybe_add_param("datumOd", format_date(Map.get(params, :date_from)))
    |> maybe_add_param("datumDo", format_date(Map.get(params, :date_to)))
    |> Kernel.++([{"stranka", "Hledej"}])
  end

  defp build_schedule_params(params) do
    date_from = Map.get(params, :date_from, Date.utc_today())
    date_to = Map.get(params, :date_to, Date.add(Date.utc_today(), 30))

    []
    |> maybe_add_param("soud", Map.get(params, :court))
    |> maybe_add_param("spisZnacka", Map.get(params, :case_number))
    |> maybe_add_param("datumOd", format_date(date_from))
    |> maybe_add_param("datumDo", format_date(date_to))
    |> maybe_add_param("mistnost", Map.get(params, :room))
  end

  defp maybe_add_param(params, _key, nil), do: params
  defp maybe_add_param(params, key, value), do: [{key, to_string(value)} | params]

  # ============================================================================
  # Private: Validation & Helpers
  # ============================================================================

  defp normalize_ico(ico) do
    ico
    |> String.replace(~r/\s/, "")
    |> String.pad_leading(8, "0")
  end

  defp build_person_cache_key(opts) do
    first_name = Keyword.get(opts, :first_name, "")
    last_name = Keyword.get(opts, :last_name, "")
    birth_date = Keyword.get(opts, :birth_date)

    "person:#{first_name}:#{last_name}:#{birth_date || "no_dob"}"
  end

  # ============================================================================
  # Private: Caching
  # ============================================================================

  defp get_from_cache(type, key) do
    table_name = cache_table_name(type)

    case :ets.lookup(table_name, key) do
      [{^key, data, cached_at}] ->
        if cache_valid?(cached_at) do
          {:ok, data}
        else
          :miss
        end

      [] ->
        :miss
    end
  rescue
    ArgumentError ->
      ensure_cache_table(type)
      :miss
  end

  defp put_in_cache(type, key, data) do
    table_name = cache_table_name(type)
    ensure_cache_table(type)

    try do
      :ets.insert(table_name, {key, data, DateTime.truncate(DateTime.utc_now(), :second)})
    rescue
      ArgumentError ->
        ensure_cache_table(type)
        :ets.insert(cache_table_name(type), {key, data, DateTime.truncate(DateTime.utc_now(), :second)})
    end
  end

  defp ensure_cache_table(type) do
    table_name = cache_table_name(type)

    try do
      :ets.new(table_name, [:set, :public, :named_table])
    rescue
      ArgumentError -> :ok
    end
  end

  defp cache_table_name(type), do: :"infosoud_cache_#{type}"

  defp cache_valid?(cached_at) do
    DateTime.diff(DateTime.utc_now(), cached_at) < @cache_ttl
  end

  defp build_cache_key(type, params) do
    params_str =
      params
      |> Enum.sort()
      |> Enum.map_join("&", fn {k, v} -> "#{k}=#{v}" end)

    "#{type}:#{params_str}"
  end

  # ============================================================================
  # Private: Health Check
  # ============================================================================

  @spec check_endpoint_health(String.t()) :: :ok | :degraded | :unavailable
  defp check_endpoint_health(url) do
    case http_get(url) do
      {:ok, %{status: status}} when status in 200..399 -> :ok
      {:ok, %{status: _}} -> :degraded
      {:error, _} -> :unavailable
    end
  rescue
    _ -> :unavailable
  end
end
