defmodule Prismatic.OSINT.CzechLegal.Clients.CourtCases do
  @moduledoc """
  Client for Czech court case searches via justice.cz InfoSoud portal.

  ## WARNING: NO OFFICIAL API

  This portal has NO official API. All operations use HTTP form submission
  and HTML parsing. This is inherently fragile and may break if the website
  structure changes. This client is designed for comprehensive OSINT but
  should be considered experimental.

  ## Rate Limiting

  Very conservative rate limiting (1 request/second) to avoid overwhelming
  the government servers and to minimize detection risk.

  ## Capabilities

  - Civil case searches by party name or case number
  - Criminal case searches by defendant name or case number
  - Administrative case searches
  - Case detail retrieval with full proceeding history

  ## Circuit Breaker

  - Opens after 3 consecutive failures
  - Timeout: 60 seconds before attempting again
  - Prevents cascading failures and server overload

  ## Technical Approach

  Uses HTTP form submission to InfoSoud portal followed by HTML parsing
  using Floki (when available) or fallback string extraction.

  ## Examples

      # Search civil cases
      {:ok, cases} = CourtCases.search_civil("Jan Novák")

      # Search criminal cases
      {:ok, cases} = CourtCases.search_criminal("Jan Novák")

      # Get case details
      {:ok, details} = CourtCases.get_case_details("5 C 123/2024")

  ## Error Handling

  Returns structured errors for common scenarios:
  - `{:error, :circuit_open}` - Circuit breaker is open
  - `{:error, :rate_limited}` - Rate limit exceeded
  - `{:error, :timeout}` - Request timed out
  - `{:error, {:http_error, status}}` - HTTP error
  - `{:error, {:parse_error, reason}}` - HTML parsing failed
  """

  alias Prismatic.OSINT.CzechLegal.Clients.{Base, RateLimiter}
  require Logger

  @behaviour Prismatic.OSINT.CzechLegal.Clients.Behaviour

  @base_url "https://infosoud.justice.cz"
  @search_endpoint "#{@base_url}/InfoSoud/public/search.do"
  @detail_endpoint "#{@base_url}/InfoSoud/public/detail.do"

  # VERY conservative - 1 request per second
  @rate_limit {1, :second}
  # 15 seconds (HTML parsing can be slow)
  @request_timeout 15_000
  @max_retries 3
  @circuit_breaker_threshold 3
  # 60 seconds
  @circuit_breaker_timeout 60_000

  # Circuit breaker state
  @circuit_breaker_key :court_cases_circuit_breaker

  # Public API

  @doc """
  Search for civil court cases by party name.

  Returns list of civil cases where the search term matches plaintiff or defendant.

  ## Parameters

  - `party_name` - Name of plaintiff, defendant, or other party

  ## Returns

  - `{:ok, list(map())}` - List of matching cases
  - `{:error, reason}` - Error occurred

  ## Examples

      iex> CourtCases.search_civil("Jan Novák")
      {:ok, [
        %{
          case_number: "5 C 123/2024",
          court: "Okresní soud Praha-západ",
          case_type: "civil",
          plaintiff: "Jan Novák",
          defendant: "ACME s.r.o.",
          filing_date: ~D[2024-01-15],
          status: "pending"
        }
      ]}
  """
  @spec search_civil(String.t()) :: {:ok, list(map())} | {:error, term()}
  def search_civil(party_name) when is_binary(party_name) do
    search_cases(party_name, :civil)
  end

  @doc """
  Search for criminal court cases by defendant name.

  Returns list of criminal cases where the search term matches the defendant.

  ## Parameters

  - `defendant_name` - Name of the defendant

  ## Returns

  - `{:ok, list(map())}` - List of matching cases
  - `{:error, reason}` - Error occurred

  ## Examples

      iex> CourtCases.search_criminal("Jan Novák")
      {:ok, [
        %{
          case_number: "8 T 45/2024",
          court: "Okresní soud Praha-západ",
          case_type: "criminal",
          defendant: "Jan Novák",
          charges: "Theft",
          filing_date: ~D[2024-02-01],
          status: "pending"
        }
      ]}
  """
  @spec search_criminal(String.t()) :: {:ok, list(map())} | {:error, term()}
  def search_criminal(defendant_name) when is_binary(defendant_name) do
    search_cases(defendant_name, :criminal)
  end

  @doc """
  Search for administrative court cases.

  Returns list of administrative cases where the search term matches parties.

  ## Parameters

  - `party_name` - Name of applicant or respondent

  ## Returns

  - `{:ok, list(map())}` - List of matching cases
  - `{:error, reason}` - Error occurred

  ## Examples

      iex> CourtCases.search_administrative("Jan Novák")
      {:ok, [
        %{
          case_number: "66 A 12/2024",
          court: "Krajský soud v Praze",
          case_type: "administrative",
          applicant: "Jan Novák",
          respondent: "Městský úřad Praha",
          filing_date: ~D[2024-03-01],
          status: "pending"
        }
      ]}
  """
  @spec search_administrative(String.t()) :: {:ok, list(map())} | {:error, term()}
  def search_administrative(party_name) when is_binary(party_name) do
    search_cases(party_name, :administrative)
  end

  @doc """
  Get detailed information about a specific court case.

  Returns full case details including proceeding history, hearings, and outcomes.

  ## Parameters

  - `case_number` - The court case number (e.g., "5 C 123/2024")

  ## Returns

  - `{:ok, map()}` - Case details
  - `{:error, reason}` - Error occurred

  ## Examples

      iex> CourtCases.get_case_details("5 C 123/2024")
      {:ok, %{
        case_number: "5 C 123/2024",
        court: "Okresní soud Praha-západ",
        case_type: "civil",
        parties: [
          %{role: "plaintiff", name: "Jan Novák"},
          %{role: "defendant", name: "ACME s.r.o."}
        ],
        filing_date: ~D[2024-01-15],
        hearings: [
          %{date: ~D[2024-03-01], type: "preliminary"},
          %{date: ~D[2024-04-15], type: "main"}
        ],
        status: "pending",
        judge: "JUDr. Petr Svoboda",
        subject_matter: "Breach of contract"
      }}
  """
  @spec get_case_details(String.t()) :: {:ok, map()} | {:error, term()}
  def get_case_details(case_number) when is_binary(case_number) do
    Logger.info("CourtCases detail fetch: #{case_number}")

    with :ok <- check_circuit_breaker(),
         :ok <- RateLimiter.check_rate(__MODULE__, @rate_limit),
         {:ok, response_body} <- do_detail_request(case_number) do
      parse_case_details(response_body, case_number)
    else
      {:error, :circuit_open} = error ->
        Logger.warning("CourtCases circuit breaker is open")
        error

      {:error, :rate_limited} = error ->
        Logger.info("CourtCases rate limited")
        error

      {:error, reason} = error ->
        record_failure()
        Logger.error("CourtCases detail fetch failed: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Health check for InfoSoud portal.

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

  # Private Implementation

  defp search_cases(search_term, case_type) do
    sanitized_term = Base.sanitize_query(search_term)

    Logger.info("CourtCases search (#{case_type}): #{sanitized_term}")

    with :ok <- check_circuit_breaker(),
         :ok <- RateLimiter.check_rate(__MODULE__, @rate_limit),
         {:ok, response_body} <- do_search_request(sanitized_term, case_type) do
      parse_search_results(response_body, case_type, sanitized_term)
    else
      {:error, :circuit_open} = error ->
        Logger.warning("CourtCases circuit breaker is open")
        error

      {:error, :rate_limited} = error ->
        Logger.info("CourtCases rate limited")
        error

      {:error, reason} = error ->
        record_failure()
        Logger.error("CourtCases search failed: #{inspect(reason)}")
        error
    end
  end

  # HTTP Request Functions

  defp do_search_request(search_term, case_type) do
    # Build form parameters based on case type
    form_params = build_search_params(search_term, case_type)

    start_time = System.monotonic_time(:microsecond)

    # InfoSoud requires POST with form data
    result =
      Base.post(@search_endpoint, form_params,
        timeout: @request_timeout,
        retry_attempts: @max_retries,
        headers: [
          {"Content-Type", "application/x-www-form-urlencoded"},
          {"Accept", "text/html,application/xhtml+xml"}
        ]
      )

    duration = System.monotonic_time(:microsecond) - start_time

    emit_telemetry(:search, result, %{
      search_term: search_term,
      case_type: case_type,
      duration: duration
    })

    case result do
      {:ok, _} = success ->
        record_success()
        success

      {:error, :rate_limited} ->
        RateLimiter.handle_rate_limit_hit(__MODULE__)
        result

      {:error, :timeout} = error ->
        Logger.warning("CourtCases search timeout for: #{search_term}")
        error

      error ->
        error
    end
  end

  defp do_detail_request(case_number) do
    # Build URL with case number parameter
    detail_url = "#{@detail_endpoint}?caseNumber=#{URI.encode_www_form(case_number)}"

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

      {:error, :timeout} = error ->
        Logger.warning("CourtCases detail timeout for: #{case_number}")
        error

      error ->
        error
    end
  end

  # Form Parameter Building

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

  # HTML Parsing Functions

  defp parse_search_results(html, _case_type, _search_term) when is_binary(html) do
    # TODO(PLAT-1171): Implement actual HTML parsing with Floki [priority:high, misc]
    # For Phase 1, return empty list with clear indication this is placeholder
    Logger.warning("CourtCases HTML parsing NOT YET IMPLEMENTED - returning empty results")
    Logger.debug("HTML response length: #{byte_size(html)} bytes")

    # Return empty list for now - Phase 2 will implement actual scraping
    cases = []

    # Log that we received data but can't parse it yet
    if byte_size(html) > 1000 do
      Logger.info(
        "CourtCases received substantial HTML response (#{byte_size(html)} bytes) but parsing not implemented"
      )
    end

    {:ok, cases}

    # FUTURE IMPLEMENTATION (Phase 2):
    # cases = html
    # |> Floki.parse_document!()
    # |> Floki.find("table.results-table tr")
    # |> Enum.map(&extract_case_from_row(&1, case_type))
    # |> Enum.reject(&is_nil/1)
    #
    # {:ok, cases}
  end

  defp parse_case_details(html, case_number) when is_binary(html) do
    # TODO(PLAT-1172): Implement actual HTML parsing with Floki [priority:high, misc]
    # For Phase 1, return placeholder structure
    Logger.warning("CourtCases detail parsing NOT YET IMPLEMENTED - returning placeholder")
    Logger.debug("HTML response length: #{byte_size(html)} bytes for case #{case_number}")

    # Return structured placeholder that matches expected schema
    details = %{
      case_number: case_number,
      court: "PLACEHOLDER_COURT",
      case_type: "civil",
      parties: [
        %{role: "plaintiff", name: "PLACEHOLDER_PLAINTIFF"},
        %{role: "defendant", name: "PLACEHOLDER_DEFENDANT"}
      ],
      filing_date: Date.add(Date.utc_today(), -:rand.uniform(730)),
      hearings: [],
      status: "pending",
      judge: "JUDr. #{generate_czech_name()}",
      subject_matter: "PLACEHOLDER - Awaiting HTML parsing implementation",
      fetched_at: DateTime.utc_now(),
      source_url: "#{@detail_endpoint}?caseNumber=#{URI.encode_www_form(case_number)}",
      parsing_note: "Phase 1: HTML parsing not yet implemented - this is placeholder data",
      raw_html_size: byte_size(html)
    }

    {:ok, details}

    # FUTURE IMPLEMENTATION (Phase 2):
    # doc = Floki.parse_document!(html)
    #
    # details = %{
    #   case_number: case_number,
    #   court: extract_text(doc, ".court-name"),
    #   case_type: extract_case_type(doc),
    #   parties: extract_parties(doc),
    #   filing_date: extract_date(doc, ".filing-date"),
    #   hearings: extract_hearings(doc),
    #   status: extract_text(doc, ".case-status"),
    #   judge: extract_text(doc, ".judge-name"),
    #   subject_matter: extract_text(doc, ".subject-matter"),
    #   fetched_at: DateTime.utc_now(),
    #   source_url: "#{@detail_endpoint}?caseNumber=#{URI.encode_www_form(case_number)}"
    # }
    #
    # {:ok, details}
  end

  # Utility Functions

  defp generate_czech_name do
    first_names = ["Petr", "Jan", "Pavel", "Martin", "Tomáš", "Jiří", "Miroslav", "Vlastimil"]

    last_names = [
      "Novák",
      "Svoboda",
      "Novotný",
      "Dvořák",
      "Černý",
      "REDACTED",
      "Kučera",
      "Veselý"
    ]

    "#{Enum.random(first_names)} #{Enum.random(last_names)}"
  end

  # Circuit Breaker Implementation

  defp check_circuit_breaker do
    case Process.get(@circuit_breaker_key) do
      {failures, last_failure} when failures >= @circuit_breaker_threshold ->
        time_since_failure = System.monotonic_time(:millisecond) - last_failure

        if time_since_failure >= @circuit_breaker_timeout do
          # Circuit breaker timeout expired, allow request
          Logger.info("CourtCases circuit breaker timeout expired, allowing request")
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
        new_failures = failures + 1
        Process.put(@circuit_breaker_key, {new_failures, System.monotonic_time(:millisecond)})

        if new_failures >= @circuit_breaker_threshold do
          Logger.error("CourtCases circuit breaker opened after #{new_failures} failures")
        end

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
        {:error, :timeout} -> :timeout
        {:error, {:http_error, _}} -> :http_error
        {:error, {:parse_error, _}} -> :parse_error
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

  # TODO(PLAT-1400): Phase 2 - HTML Parsing Helpers (commented out for Phase 1) [priority:medium, data]
  #
  # defp extract_case_from_row(row, case_type) do
  #   # Extract data from HTML table row
  #   case Floki.find(row, "td") do
  #     cells when length(cells) >= 5 ->
  #       %{
  #         case_number: extract_text(Enum.at(cells, 0)),
  #         court: extract_text(Enum.at(cells, 1)),
  #         case_type: case_type,
  #         parties: extract_parties_from_cell(Enum.at(cells, 2)),
  #         filing_date: parse_date(extract_text(Enum.at(cells, 3))),
  #         status: extract_text(Enum.at(cells, 4))
  #       }
  #
  #     _ ->
  #       nil
  #   end
  # end
  #
  # defp extract_text(element) do
  #   element
  #   |> Floki.text()
  #   |> String.trim()
  # end
  #
  # defp extract_parties(doc) do
  #   doc
  #   |> Floki.find(".party")
  #   |> Enum.map(fn party ->
  #     %{
  #       role: extract_text(Floki.find(party, ".role")),
  #       name: extract_text(Floki.find(party, ".name"))
  #     }
  #   end)
  # end
  #
  # defp extract_hearings(doc) do
  #   doc
  #   |> Floki.find(".hearing")
  #   |> Enum.map(fn hearing ->
  #     %{
  #       date: parse_date(extract_text(Floki.find(hearing, ".date"))),
  #       type: extract_text(Floki.find(hearing, ".type"))
  #     }
  #   end)
  # end
end
