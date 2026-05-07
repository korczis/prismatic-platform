defmodule Prismatic.MA.DataCollector do
  @moduledoc """
  Collects data from Czech OSINT sources for M&A due diligence.

  Uses existing infrastructure:
  - CommercialRegister (OR - Obchodní rejstřík)
  - ISIR (Insolvence)
  - CourtCases (Justice.cz)
  - Executors (Exekuce)

  Returns canonical data model defined in Prismatic.MA.Types.
  """

  alias Prismatic.MA.Types
  alias Prismatic.OSINT.CzechLegal.Clients.{CommercialRegister, CourtCases, Executors, ISIR}

  require Logger

  @type collection_result :: {:ok, Types.report()} | {:error, term()}

  @doc """
  Collect all available data for a company by IČO.

  ## Example

      iex> DataCollector.collect(%{ico: "12345678", name: "ORLEN Česká republika a.s."})
      {:ok, %{
        subject: %{...},
        legal: %{...},
        risk: %{...},
        sources: %{
          commercial_register: {:ok, data},
          isir: {:ok, []},
          court_cases: {:ok, [...]}
        }
      }}
  """
  @spec collect(Types.subject_ref()) :: collection_result()
  def collect(%{ico: ico, name: name} = subject_ref) do
    Logger.info("Collecting data for: #{name} (#{ico})")

    # Collect from all sources in parallel (non-blocking)
    tasks = [
      Task.async(fn -> {:commercial_register, fetch_commercial_register(ico)} end),
      Task.async(fn -> {:isir, fetch_insolvencies(ico, name)} end),
      Task.async(fn -> {:court_cases, fetch_court_cases(name)} end),
      Task.async(fn -> {:executors, fetch_enforcement(name)} end)
    ]

    # Wait for all tasks with timeout
    results =
      tasks
      |> Task.await_many(60_000)
      |> Map.new()

    # Normalize to canonical model
    normalize_results(subject_ref, results)
  end

  # Fetch from Commercial Register (OR)
  defp fetch_commercial_register(ico) do
    Logger.info("Fetching Commercial Register data for IČO: #{ico}")

    case CommercialRegister.search_by_ico(ico) do
      {:ok, [company | _]} ->
        {:ok, company}

      {:ok, []} ->
        Logger.warning("No Commercial Register data found for #{ico}")
        {:ok, nil}

      {:error, reason} = error ->
        Logger.error("Commercial Register fetch failed: #{inspect(reason)}")
        error
    end
  end

  # Fetch from ISIR (Insolvence)
  defp fetch_insolvencies(ico, name) do
    Logger.info("Fetching insolvency data for: #{name} (#{ico})")

    # Try by IČO first, fallback to name
    result =
      case ISIR.search_by_ico(ico) do
        {:ok, data} when data != [] -> {:ok, data}
        _ -> ISIR.search_by_name(name)
      end

    case result do
      {:ok, insolvencies} ->
        Logger.info("Found #{length(insolvencies)} insolvency records")
        {:ok, insolvencies}

      {:error, reason} = error ->
        Logger.error("ISIR fetch failed: #{inspect(reason)}")
        error
    end
  end

  # Fetch court cases
  defp fetch_court_cases(name) do
    Logger.info("Fetching court cases for: #{name}")

    # Search civil cases (most relevant for companies)
    case CourtCases.search_civil(name) do
      {:ok, cases} ->
        Logger.info("Found #{length(cases)} court cases")
        {:ok, cases}

      {:error, reason} = error ->
        Logger.error("Court cases fetch failed: #{inspect(reason)}")
        error
    end
  end

  # Fetch enforcement proceedings
  defp fetch_enforcement(name) do
    Logger.info("Fetching enforcement proceedings for: #{name}")

    case Executors.search_debtor(name) do
      {:ok, proceedings} ->
        Logger.info("Found #{length(proceedings)} enforcement proceedings")
        {:ok, proceedings}

      {:error, reason} = error ->
        Logger.error("Enforcement fetch failed: #{inspect(reason)}")
        error
    end
  end

  # Normalize collected data to canonical model
  defp normalize_results(subject_ref, sources) do
    # Extract company data from OR
    company_data =
      case sources.commercial_register do
        {:ok, company} when company != nil -> company
        _ -> %{}
      end

    # Extract legal data
    legal_data = %{
      insolvencies: extract_ok(sources.isir, []),
      cases: extract_ok(sources.court_cases, []),
      enforcement: extract_ok(sources.executors, [])
    }

    # Build canonical company record
    company = %{
      name: subject_ref.name,
      ico: subject_ref.ico,
      legal_form: Map.get(company_data, :legal_form),
      address: Map.get(company_data, :address),
      nace: Map.get(company_data, :nace) || [],
      registration: %{
        registry: "OR",
        court: Map.get(company_data, :court),
        file_number: Map.get(company_data, :file_number),
        since: Map.get(company_data, :registration_date)
      },
      officers: Map.get(company_data, :officers) || [],
      owners: Map.get(company_data, :owners) || [],
      history: Map.get(company_data, :history) || []
    }

    # Calculate basic risk score
    risk = calculate_risk(company, legal_data)

    # Identify red flags
    red_flags = identify_red_flags(legal_data)

    {:ok,
     %{
       subject: company,
       legal: legal_data,
       risk: risk,
       red_flags: red_flags,
       generated_at: DateTime.utc_now() |> DateTime.truncate(:second),
       sources: sources
     }}
  end

  defp extract_ok({:ok, data}, _default), do: data
  defp extract_ok({:error, _}, default), do: default
  defp extract_ok(nil, default), do: default

  # Simple risk calculation (will be refined in risk_calculator.ex)
  defp calculate_risk(_company, legal) do
    insolvency_count = length(legal.insolvencies)
    case_count = length(legal.cases)
    enforcement_count = length(legal.enforcement)

    legal_score =
      min(
        100,
        insolvency_count * 30 +
          case_count * 5 +
          enforcement_count * 10
      )

    composite_score = legal_score

    %{
      corporate: 0,
      legal: legal_score,
      composite: composite_score,
      risk_level: risk_level(composite_score)
    }
  end

  defp risk_level(score) when score < 20, do: :low
  defp risk_level(score) when score < 50, do: :medium
  defp risk_level(_score), do: :high

  defp identify_red_flags(legal) do
    flags = []

    flags =
      if legal.insolvencies != [] do
        ["Active or past insolvency proceedings (#{length(legal.insolvencies)})" | flags]
      else
        flags
      end

    case_count = Enum.count(legal.cases)

    flags =
      if case_count > 5 do
        ["Significant litigation history (#{case_count} cases)" | flags]
      else
        flags
      end

    flags =
      if legal.enforcement != [] do
        ["Enforcement proceedings found (#{length(legal.enforcement)})" | flags]
      else
        flags
      end

    flags
  end
end
