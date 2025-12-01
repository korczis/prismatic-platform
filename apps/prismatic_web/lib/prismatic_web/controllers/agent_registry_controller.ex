defmodule PrismaticWeb.AgentRegistryController do
  @moduledoc """
  Controller for agent registry API endpoints.

  Provides REST API access to the Prismatic Platform agent registry,
  allowing discovery and metadata access for all registered agents.
  """

  use PrismaticWeb, :controller

  alias PrismaticWeb.Contexts.AgentRegistry

  @doc """
  Lists all registered agents.

  GET /agents

  Query parameters:
  - classification: Filter by agent classification
  - tier: Filter by tier (for Czech intelligence agents)
  - status: Filter by status
  - search: Search by name, specialization, or capabilities
  """
  @spec index(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def index(conn, params) do
    agents =
      case params do
        %{"classification" => classification} ->
          AgentRegistry.get_agents_by_classification(classification)

        %{"tier" => tier_str} when is_binary(tier_str) ->
          case Integer.parse(tier_str) do
            {tier, ""} -> AgentRegistry.get_agents_by_tier(tier)
            _ -> AgentRegistry.list_agents()
          end

        %{"search" => query} ->
          AgentRegistry.search_agents(query)

        _ ->
          AgentRegistry.list_agents()
      end

    # Apply additional filters
    agents =
      agents
      |> filter_by_status(params["status"])
      |> format_agents_for_api()

    json(conn, %{
      status: "success",
      data: %{
        agents: agents,
        total: length(agents),
        filters_applied: get_applied_filters(params)
      },
      meta: %{
        endpoint: "/agents",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
        version: "1.0"
      }
    })
  end

  @doc """
  Gets a specific agent by ID.

  GET /agents/:id
  """
  @spec show(Plug.Conn.t(), map()) :: Plug.Conn.t()
  def show(conn, %{"id" => id}) do
    case AgentRegistry.get_agent(id) do
      nil ->
        conn
        |> put_status(:not_found)
        |> json(%{
          status: "error",
          error: %{
            code: "AGENT_NOT_FOUND",
            message: "Agent with ID '#{id}' not found",
            details: %{
              available_agents: AgentRegistry.list_agents() |> Enum.map(& &1.id) |> Enum.take(10)
            }
          }
        })

      agent ->
        json(conn, %{
          status: "success",
          data: %{
            agent: format_agent_for_api(agent)
          },
          meta: %{
            endpoint: "/agents/#{id}",
            timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
          }
        })
    end
  end

  @doc """
  Gets agent registry statistics.

  GET /agents/stats
  """
  @spec stats(term(), term()) :: term()
  def stats(conn, _params) do
    stats = AgentRegistry.get_agent_stats()

    json(conn, %{
      status: "success",
      data: %{
        statistics: stats,
        breakdown: %{
          classifications: format_classification_breakdown(stats.by_classification),
          tiers: format_tier_breakdown(stats.by_tier),
          status_distribution: stats.by_status
        }
      },
      meta: %{
        endpoint: "/agents/stats",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
        total_agents: stats.total
      }
    })
  end

  @doc """
  Lists available agent classifications.

  GET /agents/classifications
  """
  @spec classifications(term(), term()) :: term()
  def classifications(conn, _params) do
    classifications =
      AgentRegistry.list_agents()
      |> Enum.map(& &1.classification)
      |> Enum.uniq()
      |> Enum.sort()

    json(conn, %{
      status: "success",
      data: %{
        classifications: classifications
      },
      meta: %{
        endpoint: "/agents/classifications",
        count: length(classifications)
      }
    })
  end

  @doc """
  Health check for agent registry system.

  GET /agents/health
  """
  @spec health(term(), term()) :: term()
  def health(conn, _params) do
    agents = AgentRegistry.list_agents()
    active_agents = Enum.count(agents, &(&1.status == "ACTIVE"))

    health_status = if active_agents > 0, do: "healthy", else: "degraded"

    json(conn, %{
      status: "success",
      data: %{
        health: health_status,
        agents_total: length(agents),
        agents_active: active_agents,
        agents_inactive: length(agents) - active_agents,
        last_check: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
      },
      meta: %{
        endpoint: "/agents/health",
        system: "agent_registry"
      }
    })
  end

  # Private helper functions

  defp filter_by_status(agents, nil), do: agents

  defp filter_by_status(agents, status) do
    Enum.filter(agents, &(&1.status == String.upcase(status)))
  end

  defp format_agents_for_api(agents) do
    Enum.map(agents, &format_agent_for_api/1)
  end

  defp format_agent_for_api(agent) do
    %{
      id: agent.id,
      name: agent.name,
      classification: agent.classification,
      authority_level: agent.authority_level,
      specialization: agent.specialization,
      status: agent.status,
      capabilities: agent.capabilities || [],
      tier: agent.tier,
      languages: agent.languages || [],
      clearance_level: agent.clearance_level,
      primary_sources: agent.primary_sources || [],
      last_updated: agent.last_updated,
      mission_statement: agent.mission_statement,
      success_metrics: agent.success_metrics || [],
      metadata: %{
        file_path: Path.relative_to_cwd(agent.file_path || ""),
        has_capabilities: length(agent.capabilities || []) > 0,
        has_sources: length(agent.primary_sources || []) > 0,
        multilingual: length(agent.languages || []) > 1
      }
    }
  end

  defp get_applied_filters(params) do
    params
    |> Map.take(["classification", "tier", "status", "search"])
    |> Enum.reject(fn {_k, v} -> is_nil(v) or v == "" end)
    |> Map.new()
  end

  defp format_classification_breakdown(by_classification) do
    by_classification
    |> Enum.map(fn {classification, count} ->
      %{
        classification: classification,
        count: count,
        description: get_classification_description(classification)
      }
    end)
    |> Enum.sort_by(& &1.count, :desc)
  end

  defp format_tier_breakdown(by_tier) do
    by_tier
    |> Enum.reject(fn {tier, _count} -> is_nil(tier) end)
    |> Enum.map(fn {tier, count} ->
      %{
        tier: tier,
        count: count,
        description: get_tier_description(tier)
      }
    end)
    |> Enum.sort_by(& &1.tier)
  end

  defp get_classification_description(classification) do
    case classification do
      "PRIMARY" -> "Core specialized agents for primary operations"
      "SECONDARY" -> "Supporting specialists for specialized analysis"
      "TACTICAL" -> "Rapid response and specialized mission agents"
      "COORDINATOR" -> "Multi-source intelligence coordination agents"
      "STANDARD" -> "Standard technical and operational specialists"
      "TACTICAL_SQUAD" -> "Squad-based tactical operations units"
      "DOMAIN_SPECIALIST" -> "Domain-specific expertise and command authority"
      "META_AGENT" -> "Cross-domain coordination and strategic command"
      "ELITE_COMMANDO" -> "Rapid response and special operations units"
      "WORKFLOW_ORCHESTRATION" -> "Process and workflow coordination specialists"
      _ -> "Specialized agent classification"
    end
  end

  defp get_tier_description(tier) do
    case tier do
      1 -> "Tier 1 - Primary Agents (Core specialists)"
      2 -> "Tier 2 - Secondary Agents (Supporting specialists)"
      3 -> "Tier 3 - Tactical Agents (Rapid response)"
      _ -> "Specialized tier classification"
    end
  end
end
