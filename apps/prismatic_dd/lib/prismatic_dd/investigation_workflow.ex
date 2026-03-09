defmodule PrismaticDd.InvestigationWorkflow do
  @moduledoc """
  Automated investigation workflow for DD cases.

  Orchestrates the full investigation lifecycle:
  1. Source selection based on entity type and region
  2. Parallel execution of applicable OSINT sources
  3. Finding aggregation and deduplication
  4. Risk scoring from combined findings
  5. Report generation with structured output

  Learned from manual investigation experience (REDACTED case, 2026-03):
  - Person investigations need ARES (family/business search), Justice.cz, ISIR, RZP
  - CZ person search should also check by surname alone in target region
  - Network expansion: when a related company is found, investigate its directors
  - Source results should be persisted as structured findings, not just markdown
  """

  alias PrismaticDd.InvestigationWorkflow.FindingRecord

  require Logger

  @type workflow_opts :: [
          region: String.t(),
          country: String.t(),
          birth_year: non_neg_integer() | nil,
          expand_network: boolean(),
          parallel: boolean(),
          timeout: non_neg_integer(),
          pubsub_topic: String.t() | nil
        ]

  @type workflow_result :: %{
          case_id: String.t(),
          status: :completed | :partial | :failed,
          sources_completed: [String.t()],
          sources_failed: [String.t()],
          sources_blocked: [String.t()],
          findings: [FindingRecord.t()],
          network_entities: [map()],
          risk_assessment: map(),
          duration_ms: non_neg_integer()
        }

  @cz_person_sources [
    %{id: "ares", name: "ARES", category: "Business Registry", priority: 1},
    %{id: "justice_cz", name: "Justice.cz (VR)", category: "Commercial Register", priority: 1},
    %{id: "isir", name: "ISIR", category: "Insolvency Registry", priority: 1},
    %{id: "rzp", name: "RZP", category: "Trade License Registry", priority: 2},
    %{id: "registr_smluv", name: "Registr smluv", category: "State Contracts", priority: 2},
    %{id: "cedr", name: "CEDR", category: "Subsidies", priority: 3},
    %{id: "hlidac_statu", name: "Hlidac Statu", category: "Government Watch", priority: 2},
    %{id: "cuzk", name: "CUZK", category: "Land Registry", priority: 2, manual: true},
    %{id: "penize_cz", name: "Penize.cz", category: "Company Profiles", priority: 3},
    %{id: "kurzy_cz", name: "Kurzy.cz", category: "Company Profiles", priority: 3}
  ]

  @cz_company_sources [
    %{id: "ares", name: "ARES", category: "Business Registry", priority: 1},
    %{id: "justice_cz", name: "Justice.cz (VR)", category: "Commercial Register", priority: 1},
    %{id: "isir", name: "ISIR", category: "Insolvency Registry", priority: 1},
    %{id: "rzp", name: "RZP", category: "Trade License Registry", priority: 2},
    %{id: "registr_smluv", name: "Registr smluv", category: "State Contracts", priority: 1},
    %{id: "cedr", name: "CEDR", category: "Subsidies", priority: 2},
    %{id: "hlidac_statu", name: "Hlidac Statu", category: "Government Watch", priority: 1},
    %{id: "verejne_zakazky", name: "Verejne Zakazky", category: "Public Procurement", priority: 2},
    %{id: "dph", name: "DPH Registry", category: "Tax", priority: 2},
    %{id: "cnb", name: "CNB", category: "Financial", priority: 3}
  ]

  @sanctions_sources [
    %{id: "eu_sanctions", name: "EU Sanctions", category: "Sanctions", priority: 1},
    %{id: "ofac_sdn", name: "OFAC SDN", category: "Sanctions", priority: 1},
    %{id: "un_sanctions", name: "UN Sanctions", category: "Sanctions", priority: 1}
  ]

  @doc """
  Returns the recommended source list for a given entity type and country.
  """
  @spec recommended_sources(atom(), String.t()) :: [map()]
  def recommended_sources(:person, "CZ"), do: @cz_person_sources ++ @sanctions_sources
  def recommended_sources(:company, "CZ"), do: @cz_company_sources ++ @sanctions_sources
  def recommended_sources(:person, _country), do: @sanctions_sources
  def recommended_sources(:company, _country), do: @sanctions_sources
  def recommended_sources(_type, _country), do: @sanctions_sources

  @doc """
  Plans an investigation workflow for a case.

  Returns a structured plan with phases, estimated duration, and source ordering.
  Does not execute anything.
  """
  @spec plan(String.t(), atom(), keyword()) :: {:ok, map()} | {:error, term()}
  def plan(subject_name, entity_type, opts \\ []) do
    country = Keyword.get(opts, :country, "CZ")
    region = Keyword.get(opts, :region)
    birth_year = Keyword.get(opts, :birth_year)
    expand_network = Keyword.get(opts, :expand_network, true)

    sources = recommended_sources(entity_type, country)
    {auto_sources, manual_sources} = Enum.split_with(sources, &(!Map.get(&1, :manual, false)))

    phases = build_phases(entity_type, auto_sources, manual_sources, expand_network)

    plan = %{
      subject: subject_name,
      entity_type: entity_type,
      country: country,
      region: region,
      birth_year: birth_year,
      sources: sources,
      auto_sources: auto_sources,
      manual_sources: manual_sources,
      phases: phases,
      estimated_duration_s: estimate_duration(phases),
      expand_network: expand_network
    }

    {:ok, plan}
  end

  @doc """
  Generates a structured investigation plan as markdown.
  """
  @spec plan_to_markdown(map()) :: String.t()
  def plan_to_markdown(plan) do
    sources_table =
      plan.sources
      |> Enum.sort_by(& &1.priority)
      |> Enum.map(fn s ->
        manual = if Map.get(s, :manual, false), do: "MANUAL", else: "AUTO"
        "| #{s.id} | #{s.name} | #{s.category} | P#{s.priority} | #{manual} |"
      end)
      |> Enum.join("\n")

    phases_text =
      plan.phases
      |> Enum.with_index(1)
      |> Enum.map(fn {phase, idx} ->
        source_list = Enum.map_join(phase.sources, ", ", & &1.name)
        "| #{idx} | #{phase.name} | #{source_list} | #{phase.estimated_duration_s}s |"
      end)
      |> Enum.join("\n")

    """
    # Investigation Plan

    **Subject**: #{plan.subject}
    **Type**: #{plan.entity_type}
    **Country**: #{plan.country}
    **Region**: #{plan.region || "N/A"}
    **Birth Year**: #{plan.birth_year || "N/A"}
    **Network Expansion**: #{plan.expand_network}
    **Estimated Duration**: #{plan.estimated_duration_s}s

    ## Sources

    | ID | Name | Category | Priority | Mode |
    |----|------|----------|----------|------|
    #{sources_table}

    ## Phases

    | # | Phase | Sources | Est. Duration |
    |---|-------|---------|---------------|
    #{phases_text}

    ---

    _Generated: #{DateTime.utc_now() |> DateTime.to_iso8601()}_
    """
  end

  # Build investigation phases based on entity type and source priorities
  defp build_phases(:person, auto_sources, manual_sources, expand_network) do
    p1 = Enum.filter(auto_sources, &(&1.priority == 1))
    p2 = Enum.filter(auto_sources, &(&1.priority == 2))
    p3 = Enum.filter(auto_sources, &(&1.priority == 3))

    phases = [
      %{name: "Registry Scan (Critical)", sources: p1, estimated_duration_s: 30},
      %{name: "Extended Registry Scan", sources: p2, estimated_duration_s: 30}
    ]

    phases =
      if p3 != [] do
        phases ++ [%{name: "Supplementary Sources", sources: p3, estimated_duration_s: 20}]
      else
        phases
      end

    phases =
      if expand_network do
        phases ++ [%{name: "Network Expansion", sources: [], estimated_duration_s: 45}]
      else
        phases
      end

    phases =
      if manual_sources != [] do
        phases ++ [%{name: "Manual Verification Required", sources: manual_sources, estimated_duration_s: 0}]
      else
        phases
      end

    phases ++ [%{name: "Risk Assessment & Report", sources: [], estimated_duration_s: 15}]
  end

  defp build_phases(:company, auto_sources, manual_sources, expand_network) do
    p1 = Enum.filter(auto_sources, &(&1.priority == 1))
    p2 = Enum.filter(auto_sources, &(&1.priority == 2))
    p3 = Enum.filter(auto_sources, &(&1.priority == 3))

    phases = [
      %{name: "Core Business Registry Scan", sources: p1, estimated_duration_s: 30},
      %{name: "Financial & Regulatory Scan", sources: p2, estimated_duration_s: 30}
    ]

    phases =
      if p3 != [] do
        phases ++ [%{name: "Supplementary Sources", sources: p3, estimated_duration_s: 20}]
      else
        phases
      end

    phases =
      if expand_network do
        phases ++ [%{name: "Director/Owner Network Expansion", sources: [], estimated_duration_s: 60}]
      else
        phases
      end

    phases =
      if manual_sources != [] do
        phases ++ [%{name: "Manual Verification Required", sources: manual_sources, estimated_duration_s: 0}]
      else
        phases
      end

    phases ++ [%{name: "Risk Assessment & Report", sources: [], estimated_duration_s: 15}]
  end

  defp build_phases(_type, auto_sources, manual_sources, _expand_network) do
    [
      %{name: "Available Sources Scan", sources: auto_sources, estimated_duration_s: 30},
      %{name: "Manual Sources", sources: manual_sources, estimated_duration_s: 0},
      %{name: "Risk Assessment & Report", sources: [], estimated_duration_s: 15}
    ]
  end

  defp estimate_duration(phases) do
    Enum.sum(Enum.map(phases, & &1.estimated_duration_s))
  end
end
