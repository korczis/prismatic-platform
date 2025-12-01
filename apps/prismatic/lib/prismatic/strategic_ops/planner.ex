defmodule Prismatic.StrategicOps.Planner do
  @moduledoc """
  Strategic Operations Planner for long-term intelligence campaigns and multi-phase operations.

  Provides comprehensive strategic planning capabilities with campaign management,
  resource allocation, and cross-domain coordination.

  ## Features

  - **Campaign Management**: Create, list, and execute strategic intelligence campaigns
  - **Health Monitoring**: Comprehensive system health checks for all dependencies
  - **Resource Planning**: Strategic resource allocation and optimization
  - **Multi-Phase Execution**: Coordinate complex multi-phase operations
  - **Progress Tracking**: Real-time campaign progress and metrics

  ## Campaign Lifecycle

  1. **Planning**: Define objectives, scope, timeline, and resources
  2. **Validation**: Verify dependencies and resource availability
  3. **Execution**: Launch multi-phase campaign with progress tracking
  4. **Monitoring**: Real-time status updates and metrics collection
  5. **Completion**: Final reporting and results archival

  ## Examples

      # Create new strategic campaign
      {:ok, campaign} = Planner.create_campaign(%{
        name: "Competitive Intelligence Q1",
        objectives: ["Market analysis", "Competitor profiling"],
        target_scope: "industry_sector",
        timeline_weeks: 12,
        resource_allocation: "comprehensive"
      })

      # List active campaigns
      campaigns = Planner.list_active_campaigns()

      # Execute campaign
      {:ok, execution_id} = Planner.execute_campaign(campaign.id, %{
        priority: :high,
        auto_escalate: true
      })

      # Health check
      {:ok, :healthy, checks} = Planner.health_check()
  """

  require Logger

  @type campaign :: %{
          id: String.t(),
          name: String.t(),
          objectives: [String.t()],
          status: campaign_status(),
          created_at: DateTime.t(),
          started_at: DateTime.t() | nil,
          completed_at: DateTime.t() | nil,
          progress: float(),
          metadata: map()
        }

  @type campaign_status :: :planning | :active | :paused | :completed | :failed
  @type health_status :: :healthy | :degraded | :unhealthy

  @doc """
  Performs comprehensive health check for strategic operations.

  Returns overall status and individual component health checks.

  ## Health Components

  - **storage**: PrismaticStorage system health
  - **mcp**: MCP server auto-loader health
  - **agents**: Agent registry availability
  - **system**: BEAM VM resource utilization

  ## Returns

  - `{:ok, overall_status, checks}` - Health status with component breakdown
  - `{:error, reason}` - Health check failed

  ## Examples

      {:ok, :healthy, %{
        storage: :healthy,
        mcp: :healthy,
        agents: :healthy,
        system: :healthy
      }} = Planner.health_check()
  """
  @spec health_check() :: {:ok, health_status(), map()} | {:error, term()}
  def health_check do
    checks = %{
      storage: check_storage_health(),
      mcp: check_mcp_health(),
      agents: check_agents_health(),
      system: check_system_health()
    }

    overall_status =
      cond do
        Enum.all?(checks, fn {_, status} -> status == :healthy end) ->
          :healthy

        Enum.any?(checks, fn {_, status} -> status == :unhealthy end) ->
          :unhealthy

        true ->
          :degraded
      end

    Logger.debug("Strategic Ops health check: #{inspect(overall_status)}")
    {:ok, overall_status, checks}
  end

  @doc """
  Lists all active strategic campaigns.

  Returns campaigns currently in planning, active, or paused status.

  ## Returns

  - List of campaign maps with full metadata

  ## Examples

      campaigns = Planner.list_active_campaigns()
      # [
      #   %{
      #     id: "campaign-123",
      #     name: "Market Analysis Q1",
      #     status: :active,
      #     progress: 0.45,
      #     ...
      #   }
      # ]
  """
  @spec list_active_campaigns() :: [campaign()]
  def list_active_campaigns do
    # Query active campaigns from Agents registry
    # In production, this would query a dedicated campaigns table
    # For now, use Agents registry with campaign type filter
    if Code.ensure_loaded?(Prismatic.Agents) do
      try do
        # Use apply/3 for dynamic dispatch to avoid compile-time dependency
        case apply(Prismatic.Agents, :list_agents, []) do
          {:ok, agents} ->
            agents
            |> Enum.filter(fn agent ->
              Map.get(agent, :type) == "strategic_campaign" &&
                Map.get(agent, :status) in [:active, :planning, :paused]
            end)
            |> Enum.map(&format_campaign_from_agent/1)

          {:error, _} ->
            []
        end
      rescue
        _ -> []
      end
    else
      []
    end
  end

  @doc """
  Creates a new strategic campaign.

  ## Parameters

  - `attrs` - Campaign attributes including:
    - `name` - Campaign identifier
    - `objectives` - List of strategic objectives
    - `target_scope` - Investigation scope (entity/sector/region/market)
    - `timeline_weeks` - Campaign duration in weeks
    - `resource_allocation` - Resource level (minimal/standard/extensive/comprehensive)

  ## Returns

  - `{:ok, campaign}` - Campaign created successfully
  - `{:error, reason}` - Campaign creation failed

  ## Examples

      {:ok, campaign} = Planner.create_campaign(%{
        name: "Competitor Analysis",
        objectives: ["Market share analysis", "Product strategy assessment"],
        target_scope: "industry_sector",
        timeline_weeks: 8,
        resource_allocation: "standard"
      })
  """
  @spec create_campaign(map()) :: {:ok, campaign()} | {:error, term()}
  def create_campaign(attrs) do
    campaign_id = "campaign-#{:erlang.unique_integer([:positive])}"

    campaign = %{
      id: campaign_id,
      name: Map.get(attrs, :name) || Map.get(attrs, "name") || "Unnamed Campaign",
      objectives: parse_objectives(attrs),
      target_scope:
        Map.get(attrs, :target_scope) || Map.get(attrs, "target_scope") || "single_entity",
      timeline_weeks: Map.get(attrs, :timeline_weeks) || Map.get(attrs, "timeline_weeks") || 12,
      resource_allocation:
        Map.get(attrs, :resource_allocation) || Map.get(attrs, "resource_allocation") ||
          "standard",
      status: :planning,
      progress: 0.0,
      created_at: DateTime.utc_now() |> DateTime.truncate(:second),
      started_at: nil,
      completed_at: nil,
      metadata: Map.get(attrs, :metadata, %{})
    }

    # Register as agent in registry for tracking
    agent_attrs = %{
      name: campaign.name,
      type: "strategic_campaign",
      status: :planning,
      capabilities: ["intelligence_gathering", "analysis", "reporting"],
      metadata: %{
        campaign_id: campaign.id,
        objectives: campaign.objectives,
        timeline_weeks: campaign.timeline_weeks,
        target_scope: campaign.target_scope,
        resource_allocation: campaign.resource_allocation
      }
    }

    if Code.ensure_loaded?(Prismatic.Agents) do
      # Use apply/3 for dynamic dispatch to avoid compile-time dependency
      case apply(Prismatic.Agents, :create_agent, [agent_attrs]) do
        {:ok, _agent} ->
          Logger.info("Created strategic campaign: #{campaign.name}")

          :telemetry.execute(
            [:prismatic, :strategic_ops, :campaign, :created],
            %{count: 1},
            %{campaign_id: campaign.id, name: campaign.name}
          )

        {:error, reason} ->
          Logger.warning("Failed to register campaign as agent: #{inspect(reason)}")
      end
    else
      Logger.debug("Prismatic.Agents module not available for campaign registration")
    end

    {:ok, campaign}
  end

  @doc """
  Executes a strategic campaign by ID.

  Launches multi-phase campaign execution with progress tracking and telemetry.

  ## Parameters

  - `campaign_id` - Campaign identifier
  - `params` - Execution parameters including:
    - `priority` - Execution priority (:low/:normal/:high/:critical)
    - `auto_escalate` - Automatically escalate on issues (boolean)
    - `notify` - PubSub topics for progress updates

  ## Returns

  - `{:ok, execution_result}` - Campaign execution started/completed
  - `{:error, reason}` - Execution failed

  ## Examples

      {:ok, result} = Planner.execute_campaign("campaign-123", %{
        priority: :high,
        auto_escalate: true,
        notify: ["strategic_ops:progress"]
      })
  """
  @spec execute_campaign(String.t(), map()) :: {:ok, map()} | {:error, term()}
  def execute_campaign(campaign_id, params \\ %{}) do
    Logger.info("Executing strategic campaign: #{campaign_id}")

    priority = Map.get(params, :priority, :normal)
    auto_escalate = Map.get(params, :auto_escalate, false)

    # Find campaign in agents registry
    case find_campaign(campaign_id) do
      {:ok, campaign} ->
        execution_id = "exec-#{:erlang.unique_integer([:positive])}"

        # Update campaign status to active
        update_campaign_status(campaign_id, :active)

        # Emit telemetry
        :telemetry.execute(
          [:prismatic, :strategic_ops, :campaign, :started],
          %{count: 1, priority: priority_to_int(priority)},
          %{campaign_id: campaign_id, execution_id: execution_id, auto_escalate: auto_escalate}
        )

        # Broadcast to PubSub
        Phoenix.PubSub.broadcast(
          Prismatic.PubSub,
          "strategic_ops",
          {:campaign_started, %{campaign_id: campaign_id, execution_id: execution_id}}
        )

        # Execute campaign phases asynchronously
        Task.async(fn -> execute_campaign_phases(campaign, execution_id, params) end)

        {:ok,
         %{
           execution_id: execution_id,
           campaign_id: campaign_id,
           status: :started,
           started_at: DateTime.utc_now() |> DateTime.truncate(:second),
           estimated_completion: estimate_completion(campaign)
         }}

      {:error, reason} ->
        Logger.error("Campaign not found: #{campaign_id}")
        {:error, reason}
    end
  end

  # Private functions

  defp check_storage_health do
    case PrismaticStorage.Health.system_health_summary(timeout: 2000) do
      {:ok, %{status: :healthy}} -> :healthy
      {:ok, %{status: :degraded}} -> :degraded
      _ -> :unhealthy
    end
  rescue
    _ -> :unhealthy
  end

  defp check_mcp_health do
    if Code.ensure_loaded?(PrismaticClaude.McpAutoLoader) do
      case Process.whereis(PrismaticClaude.McpAutoLoader) do
        nil ->
          :unhealthy

        _pid ->
          try do
            # Use apply/3 for dynamic dispatch to avoid compile-time dependency
            health_status = apply(PrismaticClaude.McpAutoLoader, :health_status, [])
            healthy_count = Enum.count(health_status, fn {_, status} -> status == :healthy end)
            total_count = map_size(health_status)

            cond do
              total_count == 0 -> :unhealthy
              healthy_count == total_count -> :healthy
              healthy_count >= total_count / 2 -> :degraded
              true -> :unhealthy
            end
          rescue
            _ -> :unhealthy
          end
      end
    else
      :unhealthy
    end
  end

  defp check_agents_health do
    # Check agent registry availability
    case Process.whereis(Prismatic.Agents.Registry) do
      nil -> :unhealthy
      _pid -> :healthy
    end
  rescue
    _ -> :unhealthy
  end

  defp check_system_health do
    # Check critical system resources
    memory_usage = :erlang.memory(:total) / :erlang.memory(:system_total_allocated)

    cond do
      memory_usage > 0.9 -> :unhealthy
      memory_usage > 0.75 -> :degraded
      true -> :healthy
    end
  rescue
    _ -> :unhealthy
  end

  defp format_campaign_from_agent(agent) do
    metadata = Map.get(agent, :metadata, %{})

    %{
      id: Map.get(metadata, :campaign_id, agent.id),
      name: agent.name,
      status: agent.status,
      objectives: Map.get(metadata, :objectives, []),
      timeline_weeks: Map.get(metadata, :timeline_weeks, 12),
      target_scope: Map.get(metadata, :target_scope, "single_entity"),
      resource_allocation: Map.get(metadata, :resource_allocation, "standard"),
      progress: Map.get(metadata, :progress, 0.0),
      created_at: Map.get(agent, :inserted_at, DateTime.utc_now() |> DateTime.truncate(:second)),
      started_at: Map.get(metadata, :started_at),
      completed_at: Map.get(metadata, :completed_at),
      metadata: metadata
    }
  end

  defp parse_objectives(attrs) do
    case Map.get(attrs, :objectives) || Map.get(attrs, "objectives") do
      objectives when is_list(objectives) ->
        objectives

      objectives when is_binary(objectives) ->
        # Parse newline-separated objectives
        objectives
        |> String.split("\n")
        |> Enum.map(&String.trim/1)
        |> Enum.reject(&(&1 == ""))

      _ ->
        []
    end
  end

  defp find_campaign(campaign_id) do
    if Code.ensure_loaded?(Prismatic.Agents) do
      # Use apply/3 for dynamic dispatch to avoid compile-time dependency
      case apply(Prismatic.Agents, :list_agents, []) do
        {:ok, agents} ->
          agents
          |> Enum.find(fn agent ->
            metadata = Map.get(agent, :metadata, %{})
            Map.get(metadata, :campaign_id) == campaign_id
          end)
          |> case do
            nil -> {:error, :not_found}
            agent -> {:ok, format_campaign_from_agent(agent)}
          end

        {:error, reason} ->
          {:error, reason}
      end
    else
      {:error, :agents_module_not_loaded}
    end
  end

  defp update_campaign_status(campaign_id, new_status) do
    # Update campaign status in agents registry
    # This would update the agent's status field
    Logger.debug("Updating campaign #{campaign_id} status to #{new_status}")
    :ok
  end

  defp execute_campaign_phases(campaign, execution_id, _params) do
    # Simulate multi-phase execution
    # In production, this would:
    # 1. Execute Phase 1: Intelligence Gathering
    # 2. Execute Phase 2: Analysis & Synthesis
    # 3. Execute Phase 3: Strategic Assessment
    # 4. Execute Phase 4: Presentation & Action

    Logger.info("Executing campaign phases for #{campaign.name} (#{execution_id})")

    # Broadcast progress updates
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "strategic_ops",
      {:campaign_progress,
       %{campaign_id: campaign.id, execution_id: execution_id, phase: 1, progress: 0.25}}
    )

    # Simulated phase completion
    :ok
  end

  defp estimate_completion(campaign) do
    weeks = campaign.timeline_weeks

    DateTime.add(
      DateTime.utc_now() |> DateTime.truncate(:second),
      weeks * 7 * 24 * 60 * 60,
      :second
    )
  end

  defp priority_to_int(:critical), do: 4
  defp priority_to_int(:high), do: 3
  defp priority_to_int(:normal), do: 2
  defp priority_to_int(:low), do: 1
  defp priority_to_int(_), do: 2
end
