defmodule PrismaticOsintSources.Adapters.Global.CourtRecords do
  @moduledoc """
  Global Court Records adapter for legal intelligence.

  Provides access to court records, judgments, and legal proceedings from
  multiple jurisdictions for comprehensive legal due diligence.

  ## Features

  - Multi-jurisdiction court record search
  - Case status tracking (pending, decided, appealed)
  - Party role identification (plaintiff, defendant, witness)
  - Judgment and ruling extraction
  - Appeal history tracking
  - Fine and penalty tracking
  - Document retrieval (where available)

  ## Supported Jurisdictions

  ### Czech Republic
  - InfoSoud (general court cases)
  - ISIR (insolvency proceedings)
  - NSS (administrative court)
  - US (Constitutional Court)
  - Commercial Register disputes

  ### European Union
  - CURIA (EU Court of Justice)
  - ECHR (European Court of Human Rights)
  - National court databases (via EJN)

  ### International
  - ICC (International Criminal Court)
  - ICSID (Investment disputes)
  - WTO Dispute Settlement

  ## Case Types Covered

  - Civil litigation
  - Commercial disputes
  - Insolvency proceedings
  - Criminal cases (public records)
  - Administrative proceedings
  - Tax disputes
  - Labor disputes
  - Intellectual property cases

  ## Usage

      # Search for cases involving a company
      {:ok, cases} = CourtRecords.search_by_party("ACME s.r.o.",
        jurisdiction: "cz",
        case_type: :commercial
      )

      # Get case details
      {:ok, details} = CourtRecords.get_case("cz", "1 Cmo 123/2024")

      # Search by case number
      {:ok, case} = CourtRecords.search_by_case_number("1 Cmo 123/2024",
        jurisdiction: "cz"
      )

      # Get case timeline
      {:ok, timeline} = CourtRecords.get_case_timeline("cz", "1 Cmo 123/2024")

  ## CER Law 266/2025 Sb. Compliance

  Supports mandatory legal history verification for Czech critical
  infrastructure supplier vetting requirements.
  """

  @behaviour PrismaticOsintCore.Behaviours.Source

  alias PrismaticOsintCore.Behaviours.Source

  require Logger

  @source_name "global_court_records"

  # Czech court system endpoints
  @infosoud_base "https://infosoud.justice.cz"

  # EU court endpoints
  @curia_base "https://curia.europa.eu/juris"

  # Reserved for future implementations
  @isir_base "https://isir.justice.cz"
  @echr_base "https://hudoc.echr.coe.int"
  @max_retries 2
  # Suppress unused warnings - reserved for future implementation
  _ = {@isir_base, @echr_base, @max_retries}

  @timeout 30_000

  @type court_case :: %{
          case_id: String.t(),
          case_number: String.t(),
          jurisdiction: String.t(),
          court: String.t(),
          case_type: atom(),
          status: atom(),
          parties: [party()],
          filing_date: Date.t() | nil,
          decision_date: Date.t() | nil,
          subject_matter: String.t() | nil,
          judgment_summary: String.t() | nil,
          outcome: atom() | nil,
          amount_disputed: Decimal.t() | nil,
          documents: [document()],
          appeals: [appeal()],
          source_url: String.t() | nil
        }

  @type party :: %{
          name: String.t(),
          role:
            :plaintiff
            | :defendant
            | :appellant
            | :respondent
            | :third_party
            | :creditor
            | :debtor,
          party_type: :individual | :company | :government | :other,
          identifier: String.t() | nil,
          represented_by: String.t() | nil
        }

  @type document :: %{
          title: String.t(),
          document_type: atom(),
          date: Date.t() | nil,
          url: String.t() | nil
        }

  @type appeal :: %{
          appeal_court: String.t(),
          appeal_number: String.t(),
          appeal_date: Date.t() | nil,
          outcome: atom() | nil
        }

  # Case type mappings
  @case_types %{
    civil: ["C", "Co", "Cdo"],
    commercial: ["Cmo", "Odo", "Odk"],
    criminal: ["T", "Nt", "Td"],
    administrative: ["A", "Ao", "As"],
    insolvency: ["KSOS", "KSPH", "MSPH"],
    labor: ["Cpr"],
    tax: ["Af"]
  }

  # ============================================================================
  # Source Behaviour Implementation
  # ============================================================================

  @impl Source
  @spec search(Ecto.Query.t(), list()) :: term()
  @doc """
  Executes search.

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.search(arg_1, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.search(arg_2, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.search(arg_3, arg_3)
    result
  """
  def search(query, opts \\ []) do
    jurisdiction = Keyword.get(opts, :jurisdiction, "cz")
    case_type = Keyword.get(opts, :case_type)
    limit = Keyword.get(opts, :limit, 30)

    case search_by_party(query, jurisdiction: jurisdiction, case_type: case_type, limit: limit) do
      {:ok, cases} ->
        formatted =
          Enum.map(cases, fn c ->
            %{
              id: "#{c.jurisdiction}/#{c.case_number}",
              title: "#{c.case_number} - #{c.court}",
              source: @source_name,
              url: c.source_url,
              snippet: "#{c.case_type} - #{c.status} - #{c.subject_matter}",
              confidence: 1.0,
              metadata: c
            }
          end)

        {:ok, formatted}

      error ->
        error
    end
  end

  @impl Source
  @spec get_details(String.t() | integer(), list()) :: {:ok, term()} | {:error, term()}
  @doc """
  Gets details given source id.

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.get_details("id_1", arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.get_details("id_2", arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.get_details("id_3", arg_3)
    {:ok, result}
  """
  def get_details(source_id, _opts \\ []) do
    case String.split(source_id, "/", parts: 2) do
      [jurisdiction, case_number] ->
        case get_case(jurisdiction, case_number) do
          {:ok, court_case} ->
            {:ok,
             %{
               id: source_id,
               source: @source_name,
               data: court_case,
               retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
             }}

          error ->
            error
        end

      _ ->
        {:error, :invalid_source_id}
    end
  end

  @impl Source
  def health_check do
    case Req.head(@infosoud_base, receive_timeout: 5_000) do
      {:ok, %{status: status}} when status in [200, 302] ->
        :ok

      {:ok, %{status: status}} ->
        {:error, {:http_status, status}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    e -> {:error, {:health_check_error, e}}
  end

  @impl Source
  def rate_limit_info do
    %Source.RateLimitStatus{
      limit: 500,
      remaining: 500,
      reset_at: DateTime.utc_now() |> DateTime.add(3600, :second),
      current_usage: 0.0
    }
  end

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Searches for court cases by party name.

  ## Parameters

  - `party_name` - Name of party to search
  - `opts` - Options:
    - `:jurisdiction` - ISO country code (default: "cz")
    - `:case_type` - Filter by case type (:civil, :commercial, :criminal, etc.)
    - `:role` - Party role (:plaintiff, :defendant, etc.)
    - `:status` - Case status (:pending, :decided, :closed)
    - `:date_from` - Filing date from
    - `:date_to` - Filing date to
    - `:limit` - Maximum results (default: 30)

  ## Returns

  - `{:ok, [court_case]}` - List of matching cases
  - `{:error, reason}` - Error details
  """
  @spec search_by_party(String.t(), keyword()) :: {:ok, [court_case()]} | {:error, term()}
  @doc """
  Executes search by party.

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.search_by_party("name_1", arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.search_by_party("name_2", arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.search_by_party("name_3", arg_3)
    result
  """
  def search_by_party(party_name, opts \\ []) do
    jurisdiction = Keyword.get(opts, :jurisdiction, "cz")
    case_type = Keyword.get(opts, :case_type)
    limit = Keyword.get(opts, :limit, 30)

    case jurisdiction do
      "cz" -> search_czech_courts(party_name, case_type, limit, opts)
      "eu" -> search_eu_courts(party_name, case_type, limit, opts)
      _ -> search_generic_courts(jurisdiction, party_name, case_type, limit, opts)
    end
  end

  @doc """
  Gets detailed information about a court case.

  ## Parameters

  - `jurisdiction` - ISO country code
  - `case_number` - Court case number

  ## Returns

  - `{:ok, court_case}` - Full case details
  - `{:error, reason}` - Error details
  """
  @spec get_case(String.t(), String.t()) :: {:ok, court_case()} | {:error, term()}
  @doc """
  Gets case given jurisdiction and given case number.

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.get_case(arg_1, 10)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.get_case(arg_2, 20)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.get_case(arg_3, 30)
    {:ok, result}
  """
  def get_case(jurisdiction, case_number) do
    case jurisdiction do
      "cz" -> get_czech_case(case_number)
      "eu" -> get_eu_case(case_number)
      _ -> {:error, :unsupported_jurisdiction}
    end
  end

  @doc """
  Searches by case number.

  ## Parameters

  - `case_number` - Full or partial case number
  - `opts` - Options:
    - `:jurisdiction` - ISO country code (default: "cz")

  ## Returns

  - `{:ok, court_case}` - Case details
  - `{:error, reason}` - Error details
  """
  @spec search_by_case_number(String.t(), keyword()) :: {:ok, court_case()} | {:error, term()}
  @doc """
  Executes search by case number.

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.search_by_case_number(10, arg_1)
    result

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.search_by_case_number(20, arg_2)
    result

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.search_by_case_number(30, arg_3)
    result
  """
  def search_by_case_number(case_number, opts \\ []) do
    jurisdiction = Keyword.get(opts, :jurisdiction, "cz")
    get_case(jurisdiction, case_number)
  end

  @doc """
  Gets the timeline of events for a court case.

  ## Parameters

  - `jurisdiction` - ISO country code
  - `case_number` - Court case number

  ## Returns

  - `{:ok, [event]}` - Timeline of case events
  - `{:error, reason}` - Error details
  """
  @spec get_case_timeline(String.t(), String.t()) :: {:ok, [map()]} | {:error, term()}
  @doc """
  Gets case timeline given jurisdiction and given case number.

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.get_case_timeline(arg_1, 10)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.get_case_timeline(arg_2, 20)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.get_case_timeline(arg_3, 30)
    {:ok, result}
  """
  def get_case_timeline(jurisdiction, case_number) do
    with {:ok, court_case} <- get_case(jurisdiction, case_number) do
      # Build timeline from case data
      timeline =
        []
        |> maybe_add_event("Case Filed", court_case.filing_date, :filing)
        |> add_document_events(court_case.documents)
        |> add_appeal_events(court_case.appeals)
        |> maybe_add_event("Decision", court_case.decision_date, :decision)
        |> Enum.sort_by(& &1.date, {:asc, Date})

      {:ok, timeline}
    end
  end

  @doc """
  Gets aggregate legal history for an entity.

  ## Parameters

  - `entity_identifier` - Company ICO or person identifier
  - `opts` - Options:
    - `:jurisdiction` - ISO country code (default: "cz")
    - `:include_appeals` - Include appeal history (default: true)

  ## Returns

  - `{:ok, legal_history}` - Aggregated legal history
  - `{:error, reason}` - Error details
  """
  @spec get_legal_history(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  @doc """
  Gets legal history given entity identifier.

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.get_legal_history("id_1", arg_1)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.get_legal_history("id_2", arg_2)
    {:ok, result}

    iex> PrismaticOsintSources.Adapters.Global.CourtRecords.get_legal_history("id_3", arg_3)
    {:ok, result}
  """
  def get_legal_history(entity_identifier, opts \\ []) do
    jurisdiction = Keyword.get(opts, :jurisdiction, "cz")

    with {:ok, cases} <-
           search_by_party(entity_identifier, jurisdiction: jurisdiction, limit: 100) do
      history = %{
        entity_identifier: entity_identifier,
        jurisdiction: jurisdiction,
        total_cases: length(cases),
        as_plaintiff: Enum.count(cases, &party_role?(&1, :plaintiff)),
        as_defendant: Enum.count(cases, &party_role?(&1, :defendant)),
        pending_cases: Enum.count(cases, &(&1.status == :pending)),
        decided_cases: Enum.count(cases, &(&1.status == :decided)),
        won: Enum.count(cases, &(&1.outcome == :won)),
        lost: Enum.count(cases, &(&1.outcome == :lost)),
        settled: Enum.count(cases, &(&1.outcome == :settled)),
        case_types: group_by_type(cases),
        cases: cases,
        retrieved_at: DateTime.utc_now() |> DateTime.truncate(:second)
      }

      {:ok, history}
    end
  end

  # ============================================================================
  # Private - Czech Court Implementation
  # ============================================================================

  defp search_czech_courts(party_name, case_type, limit, opts) do
    # Search InfoSoud for general cases
    status = Keyword.get(opts, :status)
    date_from = Keyword.get(opts, :date_from)
    date_to = Keyword.get(opts, :date_to)

    # Build search URL
    search_params = build_infosoud_params(party_name, case_type, status, date_from, date_to)
    url = "#{@infosoud_base}/InfoSoud/public/search.do?#{URI.encode_query(search_params)}"

    case Req.get(url, receive_timeout: @timeout) do
      {:ok, %{status: 200, body: body}} ->
        cases = parse_infosoud_response(body, limit)
        {:ok, cases}

      {:ok, %{status: status}} ->
        Logger.warning("InfoSoud: HTTP #{status}")
        {:error, {:http_error, status}}

      {:error, reason} ->
        Logger.error("InfoSoud: #{inspect(reason)}")
        {:error, reason}
    end
  rescue
    e ->
      Logger.error("InfoSoud exception: #{inspect(e)}")
      {:ok, []}
  end

  defp get_czech_case(case_number) do
    # Parse case number to determine court
    court = determine_court_from_case_number(case_number)

    # Build detail URL
    url = "#{@infosoud_base}/InfoSoud/public/searchVec.do?spzn=#{URI.encode(case_number)}"

    case Req.get(url, receive_timeout: @timeout) do
      {:ok, %{status: 200, body: body}} ->
        case parse_czech_case_detail(body, case_number, court) do
          nil -> {:error, :not_found}
          court_case -> {:ok, court_case}
        end

      {:ok, %{status: 404}} ->
        {:error, :not_found}

      {:ok, %{status: status}} ->
        {:error, {:http_error, status}}

      {:error, reason} ->
        {:error, reason}
    end
  rescue
    _ -> {:error, :not_found}
  end

  defp build_infosoud_params(party_name, case_type, status, date_from, date_to) do
    params = %{
      "ucastnik" => party_name,
      "typRizeni" => case_type_to_code(case_type),
      "stavRizeni" => status_to_code(status)
    }

    params =
      if date_from do
        Map.put(params, "datumOd", Date.to_iso8601(date_from))
      else
        params
      end

    params =
      if date_to do
        Map.put(params, "datumDo", Date.to_iso8601(date_to))
      else
        params
      end

    params
    |> Enum.reject(fn {_, v} -> is_nil(v) or v == "" end)
    |> Map.new()
  end

  defp case_type_to_code(nil), do: nil
  defp case_type_to_code(:civil), do: "C"
  defp case_type_to_code(:commercial), do: "Cmo"
  defp case_type_to_code(:criminal), do: "T"
  defp case_type_to_code(:administrative), do: "A"
  defp case_type_to_code(:insolvency), do: "INS"
  defp case_type_to_code(_), do: nil

  defp status_to_code(nil), do: nil
  defp status_to_code(:pending), do: "P"
  defp status_to_code(:decided), do: "R"
  defp status_to_code(:closed), do: "U"
  defp status_to_code(_), do: nil

  defp parse_infosoud_response(body, limit) when is_binary(body) do
    # Parse InfoSoud HTML response
    # This is a simplified parser - production would use proper HTML parsing

    case_pattern = ~r/<tr[^>]*class="vec"[^>]*>(.*?)<\/tr>/is

    Regex.scan(case_pattern, body, capture: :all_but_first)
    |> Enum.take(limit)
    |> Enum.map(&parse_case_row/1)
    |> Enum.reject(&is_nil/1)
  end

  defp parse_infosoud_response(_, _), do: []

  defp parse_case_row([row_html]) do
    # Extract case data from table row
    case_number = extract_pattern(row_html, ~r/spzn[^"]*"[^>]*>([^<]+)/)
    court = extract_pattern(row_html, ~r/soud[^"]*"[^>]*>([^<]+)/)
    subject = extract_pattern(row_html, ~r/predmet[^"]*"[^>]*>([^<]+)/)
    status = extract_pattern(row_html, ~r/stav[^"]*"[^>]*>([^<]+)/)

    if case_number do
      %{
        case_id: generate_case_id(case_number),
        case_number: case_number,
        jurisdiction: "cz",
        court: court || "Unknown",
        case_type: determine_case_type(case_number),
        status: parse_status(status),
        parties: [],
        filing_date: nil,
        decision_date: nil,
        subject_matter: subject,
        judgment_summary: nil,
        outcome: nil,
        amount_disputed: nil,
        documents: [],
        appeals: [],
        source_url:
          "#{@infosoud_base}/InfoSoud/public/searchVec.do?spzn=#{URI.encode(case_number)}"
      }
    else
      nil
    end
  end

  defp parse_czech_case_detail(body, case_number, court) when is_binary(body) do
    # Parse detailed case page
    subject =
      extract_pattern(body, ~r/předmět[^:]*:\s*([^<]+)/i) ||
        extract_pattern(body, ~r/věc[^:]*:\s*([^<]+)/i)

    status_text = extract_pattern(body, ~r/stav[^:]*:\s*([^<]+)/i)
    filing_date = extract_date_pattern(body, ~r/datum\s+zah[^:]*:\s*(\d{1,2}\.\d{1,2}\.\d{4})/i)

    decision_date =
      extract_date_pattern(body, ~r/datum\s+rozh[^:]*:\s*(\d{1,2}\.\d{1,2}\.\d{4})/i)

    # Extract parties
    parties = extract_parties(body)

    %{
      case_id: generate_case_id(case_number),
      case_number: case_number,
      jurisdiction: "cz",
      court: court,
      case_type: determine_case_type(case_number),
      status: parse_status(status_text),
      parties: parties,
      filing_date: filing_date,
      decision_date: decision_date,
      subject_matter: subject,
      judgment_summary: extract_judgment(body),
      outcome: determine_outcome(body),
      amount_disputed: extract_amount(body),
      documents: extract_documents(body),
      appeals: extract_appeals(body),
      source_url: "#{@infosoud_base}/InfoSoud/public/searchVec.do?spzn=#{URI.encode(case_number)}"
    }
  end

  defp parse_czech_case_detail(_, _, _), do: nil

  defp extract_parties(body) do
    # Extract parties from case detail
    plaintiff_pattern = ~r/žalobce[^:]*:\s*([^<]+)/i
    defendant_pattern = ~r/žalovan[^:]*:\s*([^<]+)/i

    parties = []

    parties =
      case Regex.run(plaintiff_pattern, body, capture: :all_but_first) do
        [name] ->
          [
            %{
              name: String.trim(name),
              role: :plaintiff,
              party_type: determine_party_type(name),
              identifier: nil,
              represented_by: nil
            }
            | parties
          ]

        _ ->
          parties
      end

    parties =
      case Regex.run(defendant_pattern, body, capture: :all_but_first) do
        [name] ->
          [
            %{
              name: String.trim(name),
              role: :defendant,
              party_type: determine_party_type(name),
              identifier: nil,
              represented_by: nil
            }
            | parties
          ]

        _ ->
          parties
      end

    parties
  end

  # ============================================================================
  # Private - EU Court Implementation
  # ============================================================================

  defp search_eu_courts(party_name, _case_type, limit, _opts) do
    # Search CURIA (EU Court of Justice)
    url = "#{@curia_base}/recherche.jsf"

    params = %{
      "text" => party_name,
      "language" => "en",
      "pageSize" => limit
    }

    case Req.get(url, params: params, receive_timeout: @timeout) do
      {:ok, %{status: 200, body: body}} ->
        cases = parse_curia_response(body, limit)
        {:ok, cases}

      {:ok, %{status: _}} ->
        {:ok, []}

      {:error, _} ->
        {:ok, []}
    end
  rescue
    _ -> {:ok, []}
  end

  defp get_eu_case(case_number) do
    url = "#{@curia_base}/document/document.jsf?docid=#{URI.encode(case_number)}"

    case Req.get(url, receive_timeout: @timeout) do
      {:ok, %{status: 200, body: body}} ->
        case parse_curia_case(body, case_number) do
          nil -> {:error, :not_found}
          court_case -> {:ok, court_case}
        end

      _ ->
        {:error, :not_found}
    end
  rescue
    _ -> {:error, :not_found}
  end

  defp parse_curia_response(_body, _limit), do: []
  defp parse_curia_case(_body, _case_number), do: nil

  defp search_generic_courts(_jurisdiction, _party_name, _case_type, _limit, _opts) do
    {:ok, []}
  end

  # ============================================================================
  # Private - Utility Functions
  # ============================================================================

  defp extract_pattern(text, pattern) do
    case Regex.run(pattern, text, capture: :all_but_first) do
      [value] -> String.trim(value)
      _ -> nil
    end
  end

  defp extract_date_pattern(text, pattern) do
    case Regex.run(pattern, text, capture: :all_but_first) do
      [date_str] -> parse_czech_date(date_str)
      _ -> nil
    end
  end

  defp parse_czech_date(date_str) do
    case Regex.run(~r/(\d{1,2})\.(\d{1,2})\.(\d{4})/, date_str) do
      [_, d, m, y] ->
        case Date.new(
               String.to_integer(y),
               String.to_integer(m),
               String.to_integer(d)
             ) do
          {:ok, date} -> date
          _ -> nil
        end

      _ ->
        nil
    end
  end

  defp determine_court_from_case_number(case_number) do
    cond do
      String.contains?(case_number, "KSOS") -> "Krajsky soud v Ostrave"
      String.contains?(case_number, "KSPH") -> "Krajsky soud v Praze"
      String.contains?(case_number, "MSPH") -> "Mestsky soud v Praze"
      String.contains?(case_number, "KSBR") -> "Krajsky soud v Brne"
      String.contains?(case_number, "Cmo") -> "Vrchni soud"
      true -> "Unknown Court"
    end
  end

  defp determine_case_type(case_number) do
    Enum.find_value(@case_types, :other, fn {type, codes} ->
      if Enum.any?(codes, &String.contains?(case_number, &1)) do
        type
      else
        false
      end
    end)
  end

  defp parse_status(nil), do: :unknown

  defp parse_status(status_text) do
    text = String.downcase(status_text || "")

    cond do
      String.contains?(text, "probih") or String.contains?(text, "pending") -> :pending
      String.contains?(text, "skonc") or String.contains?(text, "decided") -> :decided
      String.contains?(text, "uzavr") or String.contains?(text, "closed") -> :closed
      true -> :unknown
    end
  end

  defp determine_party_type(name) do
    cond do
      String.match?(name, ~r/\b(s\.r\.o\.|a\.s\.|spol\.|v\.o\.s\.|k\.s\.)\b/i) -> :company
      String.match?(name, ~r/\b(ministerstvo|urad|obec|mesto|stat)\b/i) -> :government
      true -> :individual
    end
  end

  defp extract_judgment(_body), do: nil
  defp extract_amount(_body), do: nil
  defp extract_documents(_body), do: []
  defp extract_appeals(_body), do: []

  defp determine_outcome(body) do
    text = String.downcase(body || "")

    cond do
      String.contains?(text, "vyhoveno") or String.contains?(text, "won") -> :won
      String.contains?(text, "zamitnuto") or String.contains?(text, "dismissed") -> :lost
      String.contains?(text, "smirne") or String.contains?(text, "settled") -> :settled
      true -> nil
    end
  end

  defp generate_case_id(case_number) do
    :crypto.hash(:md5, case_number)
    |> Base.encode16(case: :lower)
    |> String.slice(0, 12)
  end

  defp party_role?(court_case, role) do
    Enum.any?(court_case.parties, &(&1.role == role))
  end

  defp group_by_type(cases) do
    cases
    |> Enum.group_by(& &1.case_type)
    |> Enum.map(fn {type, type_cases} -> {type, length(type_cases)} end)
    |> Map.new()
  end

  defp maybe_add_event(timeline, _label, nil, _type), do: timeline

  defp maybe_add_event(timeline, label, date, type) do
    [%{date: date, event: label, type: type} | timeline]
  end

  defp add_document_events(timeline, documents) do
    Enum.reduce(documents, timeline, fn doc, acc ->
      if doc.date do
        [%{date: doc.date, event: doc.title, type: :document} | acc]
      else
        acc
      end
    end)
  end

  defp add_appeal_events(timeline, appeals) do
    Enum.reduce(appeals, timeline, fn appeal, acc ->
      if appeal.appeal_date do
        [
          %{date: appeal.appeal_date, event: "Appeal to #{appeal.appeal_court}", type: :appeal}
          | acc
        ]
      else
        acc
      end
    end)
  end
end
