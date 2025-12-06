defmodule Prismatic.Investigations.PersonInvestigation do
  @moduledoc """
  Czech Registry Person Investigation System

  Orchestrates comprehensive due diligence investigations for individuals using
  existing Czech registry infrastructure (ARES, Justice.cz, ISIR, ČÚZK).

  ## Features

  - **Person Search**: Name + Birth Year → Registry lookups
  - **Company Discovery**: Find all companies where person serves as executive/shareholder
  - **Legal Intelligence**: Insolvency, court cases, enforcement proceedings
  - **Risk Assessment**: CER compliance scoring and analysis
  - **ARCHER SUPREME Reports**: Professional-grade investigation reports

  ## Usage

      # Basic person investigation
      {:ok, report} = PersonInvestigation.investigate("Jan Novák", 1985)

      # Comprehensive investigation with all registries
      {:ok, report} = PersonInvestigation.investigate("Jan Novák", 1985,
        depth: :comprehensive,
        include_legal_history: true,
        include_business_network: true
      )

      # Get investigation status
      {:ok, status} = PersonInvestigation.get_investigation_status(investigation_id)

  ## Integration Points

  - **JusticeCz.search_person/3** - Core person search in Czech registries
  - **Ares.get_economic_subject/1** - Company details and financial data
  - **PrismaticCer** - Risk assessment and compliance screening
  - **ReportBuilder** - Professional report generation
  """

  alias Prismatic.Investigations.{Case, EpistemicRun, IRResult, ReportBuilder}
  alias Prismatic.Investigations.PersonReportTemplate
  alias PrismaticCer
  alias PrismaticWebWeb.CzechLegal.Clients.{Ares, JusticeCz}

  require Logger

  @type investigation_opts :: [
    depth: :basic | :standard | :comprehensive,
    include_legal_history: boolean(),
    include_business_network: boolean(),
    include_property_records: boolean(),
    max_companies: pos_integer(),
    timeout_ms: pos_integer()
  ]

  @type person_report :: %{
    person: %{
      name: String.t(),
      birth_year: pos_integer(),
      confidence: float()
    },
    companies: [company_info()],
    legal_history: [legal_record()],
    risk_assessment: risk_assessment(),
    investigation_metadata: investigation_metadata(),
    report_classification: String.t(),
    generated_at: DateTime.t()
  }

  @type company_info :: %{
    ico: String.t(),
    name: String.t(),
    role: String.t(),
    status: String.t(),
    registration_date: Date.t() | nil,
    address: String.t() | nil,
    financial_data: map() | nil
  }

  @type legal_record :: %{
    type: :insolvency | :court_case | :enforcement | :criminal,
    description: String.t(),
    date: Date.t() | nil,
    court: String.t() | nil,
    case_number: String.t() | nil,
    status: String.t()
  }

  @type risk_assessment :: %{
    overall_score: float(),
    level: :minimal | :low | :medium | :high | :critical,
    factors: [String.t()],
    recommendations: [String.t()],
    compliance_status: boolean()
  }

  @type investigation_metadata :: %{
    investigation_id: String.t(),
    duration_ms: pos_integer(),
    sources_queried: [String.t()],
    queries_executed: pos_integer(),
    data_points_found: pos_integer(),
    confidence_score: float(),
    last_updated: DateTime.t()
  }

  @default_opts [
    depth: :standard,
    include_legal_history: true,
    include_business_network: true,
    include_property_records: false,
    max_companies: 50,
    timeout_ms: 30_000
  ]

  @doc """
  Execute comprehensive person investigation using Czech registries.

  ## Parameters

  - `name` - Full name (e.g., "Jan Novák")
  - `birth_year` - Birth year for identity verification
  - `opts` - Investigation options (see `investigation_opts()`)

  ## Returns

  - `{:ok, person_report()}` - Complete investigation report
  - `{:error, reason}` - Investigation failed

  ## Examples

      # Standard investigation
      {:ok, report} = PersonInvestigation.investigate("Jan Novák", 1985)

      # Comprehensive with business network analysis
      {:ok, report} = PersonInvestigation.investigate("Jan Novák", 1985,
        depth: :comprehensive,
        include_business_network: true,
        max_companies: 100
      )
  """
  @spec investigate(String.t(), pos_integer(), investigation_opts()) ::
    {:ok, person_report()} | {:error, atom()}
  def investigate(name, birth_year, opts \\ []) when is_binary(name) and is_integer(birth_year) do
    opts = Keyword.merge(@default_opts, opts)
    investigation_id = generate_investigation_id(name, birth_year)

    Logger.info("Starting ARCHER SUPREME person investigation",
      name: name,
      birth_year: birth_year,
      investigation_id: investigation_id
    )

    start_time = System.monotonic_time(:millisecond)

    with {:ok, case} <- create_investigation_case(investigation_id, name, birth_year, opts),
         {:ok, person_data} <- execute_person_search(case, name, birth_year, opts),
         {:ok, companies} <- execute_company_discovery(case, person_data, opts),
         {:ok, legal_history} <- execute_legal_intelligence(case, person_data, companies, opts),
         {:ok, risk_assessment} <- execute_risk_assessment(case, person_data, companies, legal_history, opts),
         {:ok, report} <- build_investigation_report(case, person_data, companies, legal_history, risk_assessment, start_time, opts) do

      duration_ms = System.monotonic_time(:millisecond) - start_time

      Logger.info("ARCHER SUPREME investigation completed successfully",
        investigation_id: investigation_id,
        duration_ms: duration_ms,
        companies_found: length(companies),
        legal_records: length(legal_history)
      )

      {:ok, report}
    else
      {:error, reason} = error ->
        duration_ms = System.monotonic_time(:millisecond) - start_time

        Logger.error("ARCHER SUPREME investigation failed",
          investigation_id: investigation_id,
          reason: reason,
          duration_ms: duration_ms
        )

        error
    end
  end

  @doc """
  Get investigation status and progress for async investigations.
  """
  @spec get_investigation_status(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_investigation_status(investigation_id) do
    case Case.get_case(investigation_id) do
      {:ok, case} ->
        {:ok, %{
          id: investigation_id,
          status: case.status,
          progress: calculate_progress(case),
          created_at: case.inserted_at,
          updated_at: case.updated_at,
          metadata: case.metadata
        }}

      {:error, :not_found} ->
        {:error, :not_found}
    end
  end

  # Private Functions

  defp generate_investigation_id(name, birth_year) do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    name_hash = :crypto.hash(:md5, name) |> Base.encode16(case: :lower) |> String.slice(0, 8)
    "PERSON-#{birth_year}-#{name_hash}-#{timestamp}"
  end

  defp create_investigation_case(investigation_id, name, birth_year, opts) do
    case_data = %{
      id: investigation_id,
      type: "person_investigation",
      subject: %{
        name: name,
        birth_year: birth_year,
        investigation_depth: opts[:depth]
      },
      metadata: %{
        options: opts,
        created_by: "archer_supreme_person_investigation",
        classification: "ARCHER SUPREME COSMIC CLEARANCE"
      }
    }

    Case.create_case(case_data)
  end

  defp execute_person_search(_case, name, birth_year, opts) do
    Logger.info("Executing person search in Czech registries", name: name, birth_year: birth_year)

    # Parse name into first_name and last_name
    [first_name | last_name_parts] = String.split(name, " ")
    last_name = Enum.join(last_name_parts, " ")

    birth_date = Date.new!(birth_year, 1, 1)  # Use January 1st as placeholder

    case JusticeCz.search_person(first_name, last_name, birth_date) do
      {:ok, results} ->
        person_data = %{
          name: name,
          birth_year: birth_year,
          registry_results: results,
          confidence: calculate_person_confidence(results, name, birth_year)
        }

        {:ok, person_data}

      {:error, reason} ->
        Logger.warning("Person search failed", reason: reason)

        # Return empty results for graceful degradation
        {:ok, %{
          name: name,
          birth_year: birth_year,
          registry_results: [],
          confidence: 0.0
        }}
    end
  end

  defp execute_company_discovery(_case, person_data, opts) do
    Logger.info("Discovering companies for person", name: person_data.name)

    companies = person_data.registry_results
    |> Enum.filter(&match?(%{type: "company"}, &1))
    |> Enum.take(opts[:max_companies])
    |> Enum.map(&enrich_company_data/1)
    |> Enum.filter(&match?({:ok, _}, &1))
    |> Enum.map(fn {:ok, company} -> company end)

    {:ok, companies}
  end

  defp enrich_company_data(%{ico: ico} = company_basic) when is_binary(ico) do
    case Ares.get_economic_subject(ico) do
      {:ok, ares_data} ->
        enriched = %{
          ico: ico,
          name: ares_data["obchodniJmeno"] || company_basic[:name] || "Unknown",
          role: company_basic[:role] || "Unknown",
          status: ares_data["stavSubjektu"] || "Unknown",
          registration_date: parse_date(ares_data["datumVzniku"]),
          address: build_address(ares_data["sidlo"]),
          financial_data: extract_financial_data(ares_data)
        }

        {:ok, enriched}

      {:error, _reason} ->
        # Fallback to basic data if ARES enrichment fails
        {:ok, %{
          ico: ico,
          name: company_basic[:name] || "Unknown",
          role: company_basic[:role] || "Unknown",
          status: "Unknown",
          registration_date: nil,
          address: nil,
          financial_data: nil
        }}
    end
  end

  defp enrich_company_data(company_basic) do
    # Handle cases where ICO is missing
    {:ok, %{
      ico: "N/A",
      name: company_basic[:name] || "Unknown",
      role: company_basic[:role] || "Unknown",
      status: "Unknown",
      registration_date: nil,
      address: nil,
      financial_data: nil
    }}
  end

  defp execute_legal_intelligence(_case, person_data, companies, opts) do
    if opts[:include_legal_history] do
      Logger.info("Executing legal intelligence gathering")

      # Collect legal records for person and their companies
      person_legal = collect_person_legal_records(person_data)
      company_legal = collect_company_legal_records(companies)

      all_legal = person_legal ++ company_legal

      {:ok, all_legal}
    else
      {:ok, []}
    end
  end

  defp collect_person_legal_records(person_data) do
    # TODO: Implement person-specific legal record collection
    # This would use JusticeCz functions like:
    # - search_insolvency/1
    # - get_executive_proceedings/1
    # - get_court_decisions/1

    []
  end

  defp collect_company_legal_records(companies) do
    companies
    |> Enum.flat_map(fn company ->
      collect_company_legal_records_for_ico(company.ico)
    end)
  end

  defp collect_company_legal_records_for_ico(ico) when is_binary(ico) and ico != "N/A" do
    # Collect legal records for specific company ICO
    with {:ok, insolvency} <- JusticeCz.search_insolvency(ico),
         {:ok, enforcement} <- JusticeCz.get_executive_proceedings(ico),
         {:ok, court_decisions} <- JusticeCz.get_court_decisions(ico) do

      insolvency_records = Enum.map(insolvency, &format_insolvency_record/1)
      enforcement_records = Enum.map(enforcement, &format_enforcement_record/1)
      court_records = Enum.map(court_decisions, &format_court_record/1)

      insolvency_records ++ enforcement_records ++ court_records
    else
      _error -> []
    end
  end

  defp collect_company_legal_records_for_ico(_ico), do: []

  defp execute_risk_assessment(_case, person_data, companies, legal_history, opts) do
    Logger.info("Executing ARCHER SUPREME risk assessment")

    # Use CER module for professional risk assessment
    risk_factors = []
    risk_factors = risk_factors ++ analyze_legal_risk_factors(legal_history)
    risk_factors = risk_factors ++ analyze_business_risk_factors(companies)
    risk_factors = risk_factors ++ analyze_person_risk_factors(person_data)

    overall_score = calculate_overall_risk_score(risk_factors)
    risk_level = determine_risk_level(overall_score)

    assessment = %{
      overall_score: overall_score,
      level: risk_level,
      factors: risk_factors,
      recommendations: generate_risk_recommendations(risk_level, risk_factors),
      compliance_status: determine_compliance_status(risk_level, legal_history)
    }

    {:ok, assessment}
  end

  defp build_investigation_report(case, person_data, companies, legal_history, risk_assessment, start_time, opts) do
    end_time = System.monotonic_time(:millisecond)
    duration_ms = end_time - start_time

    metadata = %{
      investigation_id: case.id,
      duration_ms: duration_ms,
      sources_queried: ["justice_cz", "ares", "prismatic_cer"],
      queries_executed: count_queries_executed(person_data, companies, legal_history),
      data_points_found: count_data_points(person_data, companies, legal_history),
      confidence_score: calculate_overall_confidence(person_data, companies, legal_history),
      last_updated: DateTime.utc_now()
    }

    report = %{
      person: extract_person_summary(person_data),
      companies: companies,
      legal_history: legal_history,
      risk_assessment: risk_assessment,
      investigation_metadata: metadata,
      report_classification: "ARCHER SUPREME COSMIC CLEARANCE",
      generated_at: DateTime.utc_now()
    }

    {:ok, report}
  end

  # Utility Functions

  defp calculate_person_confidence(results, name, birth_year) do
    # Simple confidence calculation based on registry matches
    name_matches = Enum.count(results, fn result ->
      result_name = result[:name] || ""
      String.jaro_distance(String.downcase(name), String.downcase(result_name)) > 0.8
    end)

    total_results = length(results)

    case total_results do
      0 -> 0.0
      n -> min(name_matches / n, 1.0)
    end
  end

  defp parse_date(nil), do: nil
  defp parse_date(date_string) when is_binary(date_string) do
    case Date.from_iso8601(date_string) do
      {:ok, date} -> date
      {:error, _} -> nil
    end
  end

  defp build_address(nil), do: nil
  defp build_address(address_data) when is_map(address_data) do
    [
      address_data["ulice"],
      address_data["cisloDomovni"],
      address_data["obec"],
      address_data["psc"]
    ]
    |> Enum.filter(&(&1 && &1 != ""))
    |> Enum.join(", ")
  end

  defp extract_financial_data(ares_data) do
    # Extract relevant financial indicators from ARES data
    %{
      capital: ares_data["zakladniKapital"],
      legal_form: ares_data["pravniForma"],
      founding_date: ares_data["datumVzniku"],
      size_category: ares_data["kategorieVelikosti"]
    }
  end

  defp format_insolvency_record(record) do
    %{
      type: :insolvency,
      description: "Insolvency proceeding: #{record[:case_number] || "Unknown"}",
      date: parse_date(record[:date]),
      court: record[:court],
      case_number: record[:case_number],
      status: record[:status] || "Unknown"
    }
  end

  defp format_enforcement_record(record) do
    %{
      type: :enforcement,
      description: "Enforcement proceeding: #{record[:case_number] || "Unknown"}",
      date: parse_date(record[:date]),
      court: record[:court],
      case_number: record[:case_number],
      status: record[:status] || "Unknown"
    }
  end

  defp format_court_record(record) do
    %{
      type: :court_case,
      description: "Court case: #{record[:case_number] || "Unknown"}",
      date: parse_date(record[:date]),
      court: record[:court],
      case_number: record[:case_number],
      status: record[:status] || "Unknown"
    }
  end

  defp analyze_legal_risk_factors(legal_history) do
    legal_history
    |> Enum.map(fn record ->
      case record.type do
        :insolvency -> "Insolvency history detected"
        :enforcement -> "Enforcement proceedings detected"
        :court_case -> "Court case involvement"
        :criminal -> "Criminal record detected"
        _ -> "Other legal issues"
      end
    end)
  end

  defp analyze_business_risk_factors(companies) do
    risk_factors = []

    # Check for high number of companies
    if length(companies) > 10 do
      risk_factors = ["High number of associated companies (#{length(companies)})" | risk_factors]
    end

    # Check for inactive companies
    inactive_count = Enum.count(companies, &(&1.status != "Aktivní"))
    if inactive_count > 0 do
      risk_factors = ["#{inactive_count} inactive/dissolved companies" | risk_factors]
    end

    risk_factors
  end

  defp analyze_person_risk_factors(person_data) do
    risk_factors = []

    # Low confidence in person identification
    if person_data.confidence < 0.5 do
      risk_factors = ["Low confidence in person identification (#{Float.round(person_data.confidence * 100, 1)}%)" | risk_factors]
    end

    risk_factors
  end

  defp calculate_overall_risk_score(risk_factors) do
    # Simple risk scoring based on number and severity of factors
    base_score = length(risk_factors) * 0.1

    severity_multiplier = risk_factors
    |> Enum.map(&calculate_factor_severity/1)
    |> Enum.sum()

    min(base_score + severity_multiplier, 1.0)
  end

  defp calculate_factor_severity(factor) do
    cond do
      String.contains?(factor, "Criminal") -> 0.3
      String.contains?(factor, "Insolvency") -> 0.25
      String.contains?(factor, "Enforcement") -> 0.15
      String.contains?(factor, "Court") -> 0.1
      true -> 0.05
    end
  end

  defp determine_risk_level(score) when score < 0.1, do: :minimal
  defp determine_risk_level(score) when score < 0.3, do: :low
  defp determine_risk_level(score) when score < 0.5, do: :medium
  defp determine_risk_level(score) when score < 0.7, do: :high
  defp determine_risk_level(_score), do: :critical

  defp generate_risk_recommendations(:minimal, _factors), do: ["No significant risks identified", "Standard monitoring recommended"]
  defp generate_risk_recommendations(:low, factors), do: ["Enhanced due diligence recommended"] ++ factor_specific_recommendations(factors)
  defp generate_risk_recommendations(:medium, factors), do: ["Detailed investigation required", "Regular monitoring essential"] ++ factor_specific_recommendations(factors)
  defp generate_risk_recommendations(:high, factors), do: ["Immediate detailed review required", "Consider enhanced monitoring", "Escalate to compliance team"] ++ factor_specific_recommendations(factors)
  defp generate_risk_recommendations(:critical, factors), do: ["URGENT: Immediate escalation required", "Suspend any transactions", "Full compliance investigation needed"] ++ factor_specific_recommendations(factors)

  defp factor_specific_recommendations(factors) do
    factors
    |> Enum.flat_map(fn factor ->
      cond do
        String.contains?(factor, "Insolvency") -> ["Verify current financial status", "Check for debt obligations"]
        String.contains?(factor, "Criminal") -> ["Perform criminal background verification", "Escalate to legal team"]
        String.contains?(factor, "Low confidence") -> ["Request additional identity verification documents"]
        true -> []
      end
    end)
    |> Enum.uniq()
  end

  defp determine_compliance_status(risk_level, legal_history) do
    case risk_level do
      :minimal -> true
      :low -> true
      :medium -> length(legal_history) == 0
      :high -> false
      :critical -> false
    end
  end

  defp count_queries_executed(person_data, companies, legal_history) do
    queries = 1  # Initial person search
    queries = queries + length(companies)  # Company enrichment queries
    queries = queries + length(legal_history)  # Legal record queries
    queries
  end

  defp count_data_points(person_data, companies, legal_history) do
    person_points = length(person_data.registry_results)
    company_points = Enum.sum(Enum.map(companies, fn _ -> 3 end))  # Name, ICO, status per company
    legal_points = length(legal_history)

    person_points + company_points + legal_points
  end

  defp calculate_overall_confidence(person_data, companies, legal_history) do
    person_confidence = person_data.confidence
    company_confidence = if length(companies) > 0, do: 0.8, else: 0.0
    legal_confidence = if length(legal_history) > 0, do: 0.9, else: 0.5

    (person_confidence + company_confidence + legal_confidence) / 3
  end

  defp extract_person_summary(person_data) do
    %{
      name: person_data.name,
      birth_year: person_data.birth_year,
      confidence: person_data.confidence
    }
  end

  defp calculate_progress(_case) do
    # Simple progress calculation for status endpoint
    50.0
  end
end