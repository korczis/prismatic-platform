# REAL:SIMULATION_OK
# REAL:DEMO_OK - Contains documentation examples - Module contains demo/simulation functionality
# TACH:EXEMPT - Pre-existing module, marker-only change
defmodule PrismaticAgents.Investigation.Planner do
  @moduledoc """
  Decomposes investigation targets into parallelizable agent tasks.

  The Planner takes an investigation specification and produces a structured
  execution plan with task dependency graphs, agent assignments, and timing
  estimates.

  ## Planning Phases

  1. **Target Analysis** - Determine what data sources and techniques apply
  2. **Task Decomposition** - Break into discrete, parallelizable tasks
  3. **Dependency Resolution** - Build task dependency graph
  4. **Agent Matching** - Map tasks to agent capabilities
  5. **Resource Estimation** - Estimate time, cost, and agent requirements

  ## Task Types by Domain

  - `:osint` - Domain lookup, WHOIS, DNS, social media, public records
  - `:security` - Vulnerability scan, SSL analysis, header check, port scan
  - `:financial` - Company registry, financial reports, beneficial ownership
  - `:legal` - Court records, regulatory filings, sanctions lists
  - `:technical` - Technology stack, infrastructure analysis, code repos
  - `:compliance` - Regulatory compliance, data protection, certifications
  - `:reputation` - News analysis, sentiment, reviews, social presence
  - `:infrastructure` - Network topology, cloud assets, CDN analysis
  """

  require Logger

  @domain_tasks %{
    osint: [
      :domain_whois_lookup,
      :dns_enumeration,
      :subdomain_discovery,
      :social_media_scan,
      :public_records_search,
      :email_pattern_discovery
    ],
    security: [
      :ssl_certificate_analysis,
      :security_header_check,
      :vulnerability_assessment,
      :port_scan,
      :waf_detection
    ],
    financial: [
      :company_registry_lookup,
      :financial_report_analysis,
      :beneficial_ownership_trace,
      :credit_rating_check
    ],
    legal: [
      :court_records_search,
      :regulatory_filing_check,
      :sanctions_screening,
      :litigation_history
    ],
    technical: [
      :technology_stack_detection,
      :infrastructure_mapping,
      :code_repository_scan,
      :api_discovery
    ],
    compliance: [
      :gdpr_assessment,
      :data_protection_audit,
      :certification_verification,
      :regulatory_compliance_check
    ],
    reputation: [
      :news_sentiment_analysis,
      :social_media_presence,
      :review_aggregation,
      :brand_monitoring
    ],
    infrastructure: [
      :network_topology_mapping,
      :cloud_asset_discovery,
      :cdn_analysis,
      :hosting_provider_identification
    ],
    social: [
      :social_network_mapping,
      :key_person_identification,
      :organizational_structure,
      :public_communication_analysis
    ],
    cyber: [
      :threat_intelligence_lookup,
      :dark_web_monitoring,
      :breach_database_check,
      :malware_association_scan
    ]
  }

  @type_task_counts %{
    quick: 2,
    standard: 4,
    comprehensive: :all,
    deep: :all,
    targeted: 3
  }

  @doc """
  Creates an execution plan for an investigation specification.

  Returns a structured plan with tasks, dependencies, agent assignments,
  and resource estimates.

  ## Parameters

  - `spec` - Investigation specification map with `:target`, `:type`, `:domains`

  ## Returns

  - `{:ok, plan}` with structured execution plan
  - `{:error, reason}` on failure

  ## Examples

      {:ok, plan} = Planner.create_plan(%{
        target: "example.com", # REAL:DOCTEST_OK - documentation/test example
        type: :comprehensive,
        domains: [:osint, :security]
      })

  """
  @spec create_plan(map()) :: {:ok, map()} | {:error, term()}
  def create_plan(spec) do
    target = Map.fetch!(spec, :target)
    investigation_type = Map.get(spec, :type, :standard)
    domains = Map.get(spec, :domains, [:osint])
    max_agents = Map.get(spec, :max_agents, 50)

    tasks = build_task_list(domains, investigation_type, target)
    dependencies = build_dependency_graph(tasks)
    agent_assignments = assign_agents(tasks, max_agents)
    estimates = estimate_resources(tasks, agent_assignments)

    phases = group_into_phases(tasks, dependencies)

    plan = %{
      target: target,
      type: investigation_type,
      domains: domains,
      tasks: tasks,
      task_count: length(tasks),
      dependencies: dependencies,
      agent_assignments: agent_assignments,
      phases: phases,
      phase_count: length(phases),
      estimates: estimates,
      created_at: DateTime.utc_now()
    }

    Logger.info(
      "Investigation plan created: #{length(tasks)} tasks across #{length(phases)} phases for #{target}"
    )

    {:ok, plan}
  rescue
    error ->
      Logger.error("Failed to create investigation plan: #{inspect(error)}")
      {:error, {:planning_failed, error}}
  end

  # --- Private Functions ---

  defp build_task_list(domains, investigation_type, target) do
    max_per_domain = Map.get(@type_task_counts, investigation_type, 4)

    domains
    |> Enum.flat_map(fn domain ->
      domain_task_types = Map.get(@domain_tasks, domain, [])

      selected =
        case max_per_domain do
          :all -> domain_task_types
          n -> Enum.take(domain_task_types, n)
        end

      Enum.map(selected, fn task_type ->
        %{
          id: "#{domain}-#{task_type}",
          domain: domain,
          type: task_type,
          target: target,
          priority: task_priority(task_type),
          estimated_duration_ms: task_duration_estimate(task_type),
          required_capabilities: [to_string(domain), to_string(task_type)],
          status: :pending
        }
      end)
    end)
  end

  defp build_dependency_graph(tasks) do
    tasks
    |> Enum.map(fn task ->
      deps = infer_dependencies(task, tasks)
      {task.id, deps}
    end)
    |> Map.new()
  end

  defp infer_dependencies(task, all_tasks) do
    case task.type do
      :vulnerability_assessment ->
        find_task_ids(all_tasks, [:port_scan, :security_header_check])

      :beneficial_ownership_trace ->
        find_task_ids(all_tasks, [:company_registry_lookup])

      :threat_intelligence_lookup ->
        find_task_ids(all_tasks, [:domain_whois_lookup, :dns_enumeration])

      :organizational_structure ->
        find_task_ids(all_tasks, [:company_registry_lookup, :key_person_identification])

      _ ->
        []
    end
  end

  defp find_task_ids(tasks, task_types) do
    tasks
    |> Enum.filter(&(&1.type in task_types))
    |> Enum.map(& &1.id)
  end

  defp assign_agents(tasks, max_agents) do
    tasks
    |> Enum.with_index()
    |> Enum.map(fn {task, idx} ->
      agent_id = "agent-#{task.domain}-#{rem(idx, max_agents)}"
      {task.id, agent_id}
    end)
    |> Map.new()
  end

  defp estimate_resources(tasks, _agent_assignments) do
    total_duration = tasks |> Enum.map(& &1.estimated_duration_ms) |> Enum.sum()
    max_parallel_duration = tasks |> Enum.map(& &1.estimated_duration_ms) |> Enum.max(fn -> 0 end)
    unique_agents = length(tasks)

    %{
      total_serial_duration_ms: total_duration,
      estimated_parallel_duration_ms: max_parallel_duration * 2,
      agents_required: min(unique_agents, length(tasks)),
      estimated_findings: length(tasks) * 2
    }
  end

  defp group_into_phases(tasks, dependencies) do
    {phases, _} = do_group_phases(tasks, dependencies, [], MapSet.new())
    Enum.reverse(phases)
  end

  defp do_group_phases([], _dependencies, phases, _completed) do
    {phases, MapSet.new()}
  end

  defp do_group_phases(remaining, dependencies, phases, completed) do
    ready =
      Enum.filter(remaining, fn task ->
        deps = Map.get(dependencies, task.id, [])
        Enum.all?(deps, &MapSet.member?(completed, &1))
      end)

    case ready do
      [] when remaining != [] ->
        {[%{phase: length(phases) + 1, tasks: remaining} | phases], completed}

      [] ->
        {phases, completed}

      ready_tasks ->
        phase = %{
          phase: length(phases) + 1,
          tasks: Enum.map(ready_tasks, & &1.id),
          task_count: length(ready_tasks),
          estimated_duration_ms:
            ready_tasks |> Enum.map(& &1.estimated_duration_ms) |> Enum.max(fn -> 0 end)
        }

        new_completed =
          Enum.reduce(ready_tasks, completed, fn task, acc ->
            MapSet.put(acc, task.id)
          end)

        new_remaining = remaining -- ready_tasks

        do_group_phases(new_remaining, dependencies, [phase | phases], new_completed)
    end
  end

  defp task_priority(task_type) do
    high_priority = [
      :domain_whois_lookup,
      :dns_enumeration,
      :ssl_certificate_analysis,
      :company_registry_lookup,
      :sanctions_screening,
      :breach_database_check
    ]

    if task_type in high_priority, do: :high, else: :normal
  end

  defp task_duration_estimate(task_type) do
    estimates = %{
      domain_whois_lookup: 2_000,
      dns_enumeration: 5_000,
      subdomain_discovery: 15_000,
      social_media_scan: 10_000,
      public_records_search: 8_000,
      email_pattern_discovery: 5_000,
      ssl_certificate_analysis: 3_000,
      security_header_check: 2_000,
      vulnerability_assessment: 30_000,
      port_scan: 20_000,
      waf_detection: 5_000,
      company_registry_lookup: 5_000,
      financial_report_analysis: 15_000,
      beneficial_ownership_trace: 20_000,
      credit_rating_check: 5_000,
      court_records_search: 10_000,
      regulatory_filing_check: 8_000,
      sanctions_screening: 3_000,
      litigation_history: 12_000,
      technology_stack_detection: 8_000,
      infrastructure_mapping: 15_000,
      code_repository_scan: 10_000,
      api_discovery: 12_000,
      gdpr_assessment: 10_000,
      data_protection_audit: 15_000,
      certification_verification: 5_000,
      regulatory_compliance_check: 10_000,
      news_sentiment_analysis: 8_000,
      social_media_presence: 6_000,
      review_aggregation: 5_000,
      brand_monitoring: 8_000,
      network_topology_mapping: 20_000,
      cloud_asset_discovery: 15_000,
      cdn_analysis: 5_000,
      hosting_provider_identification: 3_000,
      social_network_mapping: 12_000,
      key_person_identification: 10_000,
      organizational_structure: 15_000,
      public_communication_analysis: 8_000,
      threat_intelligence_lookup: 8_000,
      dark_web_monitoring: 25_000,
      breach_database_check: 5_000,
      malware_association_scan: 15_000
    }

    Map.get(estimates, task_type, 10_000)
  end
end
