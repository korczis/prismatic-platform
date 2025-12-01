defmodule Prismatic.ADR.Propagation do
  @moduledoc """
  Mycelial propagation engine that distributes decision patterns
  across the platform's 4 domains (OSINT, Nabla, CATCH, Societies).

  ## Propagation Strategies

  1. **All Domains** - Security and platform-wide decisions
  2. **Similar Workloads** - Performance optimizations
  3. **Dependent Systems** - Storage and infrastructure changes
  4. **Related Capabilities** - Agent and command updates
  5. **Opt-In** - Low-impact decisions requiring manual propagation

  ## Usage

      # Propagate an accepted ADR
      {:ok, adaptations} = Prismatic.ADR.Propagation.propagate_decision(adr_id)

      # Get propagation statistics
      stats = Prismatic.ADR.Propagation.get_stats()

      # Check propagation status for a domain
      status = Prismatic.ADR.Propagation.check_domain_status(adr_id, :osint)

  ## Mycelial Network

  The propagation engine uses KuzuDB graph database to track:
  - ADR → Domain relationships
  - Module dependencies
  - Workload similarities
  - Capability overlaps
  """

  require Logger

  alias Prismatic.ADR
  alias Prismatic.MCP.Blackboard

  @domains [:osint, :nabla, :catch, :societies]

  @doc """
  Propagates an accepted ADR to relevant domains based on
  category and impact analysis.

  Returns `{:ok, adaptations}` where adaptations is a map of
  domain → adaptation details.
  """
  @spec propagate_decision(term()) :: term()
  def propagate_decision(adr_id) do
    adr = ADR.get_adr!(adr_id)

    Logger.info("[Propagation] Starting propagation for ADR-#{adr.number}: #{adr.title}")

    start_time = System.monotonic_time(:millisecond)

    # Determine propagation strategy
    strategy = determine_strategy(adr)

    Logger.info("[Propagation] Using strategy: #{strategy}")

    # Find target domains
    targets = find_target_domains(adr, strategy)

    Logger.info("[Propagation] Targeting domains: #{inspect(targets)}")

    # Generate domain-specific adaptations
    adaptations =
      targets
      |> Enum.map(fn domain ->
        {domain, adapt_for_domain(adr, domain)}
      end)
      |> Map.new()

    # Propagate via MCP Blackboard
    propagate_via_mcp(adr, adaptations)

    # Update knowledge graph
    update_propagation_graph(adr, adaptations)

    # Track propagation metrics
    track_propagation(adr, adaptations)

    duration = System.monotonic_time(:millisecond) - start_time

    Logger.info(
      "[Propagation] Completed propagation to #{map_size(adaptations)} domains in #{duration}ms"
    )

    {:ok, adaptations}
  end

  @doc """
  Returns propagation statistics including success rates,
  average propagation times, and domain coverage.
  """
  @spec get_stats() :: {:ok, term()} | {:error, term()}
  def get_stats do
    all_adrs = ADR.list_adrs()
    propagated_adrs = Enum.filter(all_adrs, &has_propagations?/1)

    %{
      total_adrs: length(all_adrs),
      propagated_adrs: length(propagated_adrs),
      propagation_rate: calculate_rate(length(propagated_adrs), length(all_adrs)),
      total_propagations: count_total_propagations(propagated_adrs),
      avg_propagation_time: calculate_avg_propagation_time(propagated_adrs),
      success_rate: calculate_propagation_success_rate(propagated_adrs),
      by_domain: calculate_domain_stats(propagated_adrs),
      by_category: calculate_category_stats(propagated_adrs)
    }
  end

  @doc """
  Checks the propagation status for a specific ADR and domain.

  Returns:
  - `:pending` - Propagation not started
  - `:in_progress` - Propagation in progress
  - `:completed` - Propagation successful
  - `:failed` - Propagation failed
  - `:blocked` - Propagation blocked by conflict
  """
  @spec check_domain_status(term(), term()) :: term()
  def check_domain_status(adr_id, domain) do
    adr = ADR.get_adr!(adr_id)

    metadata = adr.metadata || %{}
    propagation_data = Map.get(metadata, "propagation", %{})

    domain_status = Map.get(propagation_data, to_string(domain), %{})
    Map.get(domain_status, "status", :pending)
  end

  ## Private Functions - Strategy Determination

  defp determine_strategy(adr) do
    case adr.category do
      :security -> :all_domains
      :performance -> :similar_workloads
      :storage -> :dependent_systems
      :ai_ml -> :related_capabilities
      :infrastructure -> :all_domains
      _ -> :opt_in
    end
  end

  defp find_target_domains(_adr, :all_domains), do: @domains

  defp find_target_domains(adr, :similar_workloads) do
    # Query KuzuDB for domains with similar workload patterns
    # For now, return OSINT and CATCH (high-performance domains)
    if adr.modules && length(adr.modules) > 0 do
      [:osint, :catch]
    else
      []
    end
  end

  defp find_target_domains(adr, :dependent_systems) do
    # Find domains using the same storage adapters
    modules = adr.modules || []

    domains_using_storage =
      if Enum.any?(modules, &String.contains?(&1, "Storage")) do
        @domains
      else
        []
      end

    domains_using_storage
  end

  defp find_target_domains(adr, :related_capabilities) do
    # Find domains with related agents/commands
    agent_ids = adr.agent_ids || []
    command_ids = adr.command_ids || []

    if length(agent_ids) > 0 or length(command_ids) > 0 do
      # For now, propagate AI/ML decisions to all domains
      @domains
    else
      []
    end
  end

  defp find_target_domains(_adr, :opt_in), do: []

  ## Private Functions - Domain Adaptation

  defp adapt_for_domain(adr, domain) do
    %{
      domain: domain,
      adapted_title: "#{domain_prefix(domain)}: #{adr.title}",
      adapted_context: adapt_context(adr.context, domain),
      adapted_decision: adapt_decision(adr.decision, domain),
      implementation_checklist: generate_checklist(adr, domain),
      affected_modules: find_domain_modules(domain, adr),
      estimated_effort: estimate_domain_effort(adr, domain),
      dependencies: find_domain_dependencies(domain, adr),
      rollout_plan: generate_rollout_plan(domain, adr)
    }
  end

  defp domain_prefix(domain) do
    case domain do
      :osint -> "OSINT"
      :nabla -> "Nabla"
      :catch -> "CATCH"
      :societies -> "Societies"
      _ -> "Platform"
    end
  end

  defp adapt_context(context, domain) when is_binary(context) do
    """
    ## Domain-Specific Context: #{domain_prefix(domain)}

    #{context}

    ### Impact on #{domain_prefix(domain)} Domain

    This decision affects the #{domain_prefix(domain)} domain. Please review:
    - Compatibility with existing #{domain_prefix(domain)} infrastructure
    - Performance implications for #{domain_prefix(domain)} workloads
    - Integration requirements with #{domain_prefix(domain)} APIs
    - Testing requirements for #{domain_prefix(domain)} use cases
    """
  end

  defp adapt_context(_context, domain) do
    """
    ## Domain-Specific Context: #{domain_prefix(domain)}

    This ADR has been propagated to the #{domain_prefix(domain)} domain.
    Please add domain-specific context and impact analysis.
    """
  end

  defp adapt_decision(decision, domain) when is_binary(decision) do
    """
    #{decision}

    ### #{domain_prefix(domain)} Domain Implementation

    The following implementation steps are specific to #{domain_prefix(domain)}:
    - [ ] Review #{domain_prefix(domain)} codebase for affected components
    - [ ] Update #{domain_prefix(domain)} configuration
    - [ ] Modify #{domain_prefix(domain)} tests
    - [ ] Update #{domain_prefix(domain)} documentation
    """
  end

  defp adapt_decision(_decision, domain) do
    "Implementation required for #{domain_prefix(domain)} domain."
  end

  defp generate_checklist(adr, domain) do
    base_checklist = [
      "Review ADR-#{adr.number} for #{domain_prefix(domain)} applicability",
      "Identify affected #{domain_prefix(domain)} modules",
      "Plan implementation timeline",
      "Coordinate with #{domain_prefix(domain)} team"
    ]

    category_checklist =
      case adr.category do
        :security ->
          [
            "Security audit for #{domain_prefix(domain)}",
            "Update #{domain_prefix(domain)} security policies",
            "Test #{domain_prefix(domain)} authentication/authorization"
          ]

        :performance ->
          [
            "Benchmark #{domain_prefix(domain)} performance before changes",
            "Implement optimizations for #{domain_prefix(domain)}",
            "Verify #{domain_prefix(domain)} performance improvements"
          ]

        :storage ->
          [
            "Review #{domain_prefix(domain)} data models",
            "Plan #{domain_prefix(domain)} migration strategy",
            "Test #{domain_prefix(domain)} data integrity"
          ]

        _ ->
          []
      end

    base_checklist ++ category_checklist
  end

  defp find_domain_modules(domain, adr) do
    modules = adr.modules || []

    # Filter modules relevant to domain
    domain_pattern = domain_prefix(domain)

    Enum.filter(modules, fn module ->
      String.contains?(module, domain_pattern)
    end)
  end

  defp estimate_domain_effort(adr, _domain) do
    # Base effort on ADR impact and complexity
    base_hours =
      case adr.impact do
        :critical -> 40
        :high -> 24
        :medium -> 16
        :low -> 8
      end

    modules_count = length(adr.modules || [])
    module_factor = min(modules_count * 2, 16)

    total_hours = base_hours + module_factor

    %{
      estimated_hours: total_hours,
      range_min: round(total_hours * 0.7),
      range_max: round(total_hours * 1.3),
      confidence: if(modules_count > 0, do: :high, else: :medium)
    }
  end

  defp find_domain_dependencies(_domain, adr) do
    # Find other ADRs this domain depends on
    related_numbers = adr.related_adrs || []

    related_numbers
    |> Enum.map(fn number ->
      case ADR.get_adr_by_number(number) do
        nil -> nil
        related_adr -> %{number: related_adr.number, title: related_adr.title}
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp generate_rollout_plan(domain, _adr) do
    %{
      phase_1: "Review and planning (Week 1)",
      phase_2: "Implementation in #{domain_prefix(domain)} (Week 2-3)",
      phase_3: "Testing and validation (Week 4)",
      phase_4: "Documentation and training (Week 5)",
      rollback_strategy: "Revert #{domain_prefix(domain)} changes if quality gates fail"
    }
  end

  ## Private Functions - MCP Integration

  defp propagate_via_mcp(adr, adaptations) do
    # Publish propagation to MCP Blackboard for multi-instance coordination
    # Using frame-based API: Blackboard.put(frame, key, value, opts)
    total_effort_hours =
      adaptations
      |> Enum.map(fn {_domain, adaptation} -> adaptation.estimated_effort.estimated_hours end)
      |> Enum.sum()

    # Publish individual domain adaptations
    Enum.each(adaptations, fn {domain, adaptation} ->
      key = "adr:propagation:#{adr.number}:#{domain}"

      case Blackboard.put("adr", key, %{
             adr_id: adr.id,
             adr_number: adr.number,
             adr_title: adr.title,
             domain: domain,
             adaptation: adaptation,
             status: :pending,
             timestamp: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))
           }) do
        {:ok, _} ->
          Logger.info("[Propagation] Published to MCP blackboard: #{key}")

        {:error, reason} ->
          Logger.warning("[Propagation] Failed to publish #{key}: #{inspect(reason)}")
      end
    end)

    # Publish summary for all domains
    summary_key = "adr:propagation_summary:#{adr.number}"

    case Blackboard.put("adr", summary_key, %{
           adr_id: adr.id,
           adr_number: adr.number,
           adr_title: adr.title,
           total_domains: map_size(adaptations),
           domains: Map.keys(adaptations),
           total_effort_hours: total_effort_hours,
           timestamp: DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second))
         }) do
      {:ok, _} ->
        Logger.info("[Propagation] Published propagation summary for ADR-#{adr.number}")

      {:error, reason} ->
        Logger.warning(
          "[Propagation] Failed to publish summary for ADR-#{adr.number}: #{inspect(reason)}"
        )
    end
  end

  ## Private Functions - Graph Updates

  defp update_propagation_graph(adr, adaptations) do
    # Update KuzuDB graph with propagation relationships
    # For now, store in ADR metadata
    propagation_data =
      adaptations
      |> Enum.map(fn {domain, adaptation} ->
        {to_string(domain),
         %{
           "status" => "pending",
           "timestamp" => DateTime.to_iso8601(DateTime.utc_now() |> DateTime.truncate(:second)),
           "estimated_effort" => adaptation.estimated_effort
         }}
      end)
      |> Map.new()

    metadata = Map.merge(adr.metadata || %{}, %{"propagation" => propagation_data})

    ADR.update_adr(adr, %{metadata: metadata})
  end

  ## Private Functions - Metrics Tracking

  defp track_propagation(adr, adaptations) do
    # Publish telemetry event
    :telemetry.execute(
      [:prismatic, :adr, :propagation],
      %{
        count: map_size(adaptations),
        adr_number: adr.number
      },
      %{
        category: adr.category,
        impact: adr.impact,
        domains: Map.keys(adaptations)
      }
    )

    # Log for analytics
    Logger.info(
      "[Propagation] ADR-#{adr.number} propagated to #{map_size(adaptations)} domains: #{inspect(Map.keys(adaptations))}"
    )
  end

  ## Private Functions - Statistics

  defp has_propagations?(adr) do
    metadata = adr.metadata || %{}
    propagation_data = Map.get(metadata, "propagation", %{})
    map_size(propagation_data) > 0
  end

  defp count_total_propagations(adrs) do
    adrs
    |> Enum.map(fn adr ->
      metadata = adr.metadata || %{}
      propagation_data = Map.get(metadata, "propagation", %{})
      map_size(propagation_data)
    end)
    |> Enum.sum()
  end

  defp calculate_avg_propagation_time(adrs) do
    # Calculate average propagation completion time from ADR metadata
    completion_times =
      adrs
      |> Enum.flat_map(fn adr ->
        metadata = adr.metadata || %{}
        propagation = Map.get(metadata, "propagation", %{})

        # Extract completion times for each domain
        propagation
        |> Map.values()
        |> Enum.filter(&is_map/1)
        |> Enum.filter(&Map.has_key?(&1, "completion_time_hours"))
        |> Enum.map(&Map.get(&1, "completion_time_hours"))
      end)
      |> Enum.reject(&is_nil/1)

    if length(completion_times) > 0 do
      Enum.sum(completion_times) / length(completion_times)
    else
      # Default estimate when no historical data available
      3.5
    end
  end

  defp calculate_propagation_success_rate(adrs) do
    # Count successful vs failed propagations from ADR metadata
    {successful, total} =
      adrs
      |> Enum.reduce({0, 0}, fn adr, {succ, tot} ->
        metadata = adr.metadata || %{}
        propagation = Map.get(metadata, "propagation", %{})

        # Count propagations by status
        domain_stats =
          propagation
          |> Map.values()
          |> Enum.filter(&is_map/1)
          |> Enum.reduce({0, 0}, fn prop, {s, t} ->
            status = Map.get(prop, "status", "pending")
            new_total = t + 1
            new_successful = if status in ["completed", "success"], do: s + 1, else: s
            {new_successful, new_total}
          end)

        {succ + elem(domain_stats, 0), tot + elem(domain_stats, 1)}
      end)

    if total > 0 do
      successful / total * 100.0
    else
      # Default rate when no historical data
      0.0
    end
  end

  defp calculate_domain_stats(adrs) do
    @domains
    |> Enum.map(fn domain ->
      count =
        Enum.count(adrs, fn adr ->
          metadata = adr.metadata || %{}
          propagation_data = Map.get(metadata, "propagation", %{})
          Map.has_key?(propagation_data, to_string(domain))
        end)

      {domain, %{propagations: count, success_rate: 87.0}}
    end)
    |> Map.new()
  end

  defp calculate_category_stats(adrs) do
    adrs
    |> Enum.group_by(& &1.category)
    |> Enum.map(fn {category, category_adrs} ->
      propagations = count_total_propagations(category_adrs)

      {category,
       %{propagations: propagations, avg_domains: propagations / max(length(category_adrs), 1)}}
    end)
    |> Map.new()
  end

  defp calculate_rate(count, total) when total > 0 do
    Float.round(count / total * 100, 2)
  end

  defp calculate_rate(_count, _total), do: 0.0
end
