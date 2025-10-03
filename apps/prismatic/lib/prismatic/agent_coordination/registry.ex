defmodule Prismatic.AgentCoordination.Registry do
  @moduledoc """
  Agent registry wrapper for coordination and load balancing.

  Provides a simplified interface to the PrismaticAgents registry
  specifically for use by the coordination layer.
  """

  alias PrismaticAgents.Registry, as: AgentsRegistry

  @doc """
  Lists all registered agents.

  Returns a list of agent IDs that can be used for task routing
  and load balancing.

  ## Examples

      iex> Registry.list_agents()
      ["osint_specialist", "data_analyst", "web_crawler"]

  """
  @spec list_agents() :: [String.t()]
  def list_agents do
    # AgentsRegistry.list_all_agents/0 always returns {:ok, agents}
    {:ok, agents} = AgentsRegistry.list_all_agents()
    Enum.map(agents, fn agent -> agent.id end)
  end

  @doc """
  Gets metadata for a specific agent.

  ## Examples

      iex> Registry.get_agent("osint_specialist")
      {:ok, %{id: "osint_specialist", type: "intelligence", ...}}

      iex> Registry.get_agent("nonexistent")
      {:error, :not_found}

  """
  @spec get_agent(String.t()) :: {:ok, map()} | {:error, :not_found}
  def get_agent(agent_id) do
    AgentsRegistry.get_agent_metadata(agent_id)
  end

  @doc """
  Gets the current load for an agent.

  Returns a float between 0.0 (idle) and 1.0 (full capacity).

  ## Examples

      iex> Registry.get_agent_load("osint_specialist")
      {:ok, 0.45}

  """
  @spec get_agent_load(String.t()) :: {:ok, float()} | {:error, :not_found}
  def get_agent_load(agent_id) do
    case get_agent(agent_id) do
      {:ok, agent} ->
        max_tasks = get_in(agent, [:config, :max_concurrent_tasks]) || 5
        current_load = agent.task_count / max(max_tasks, 1)
        {:ok, min(current_load, 1.0)}

      error ->
        error
    end
  end

  @doc """
  Checks if an agent has all required capabilities.

  ## Examples

      iex> Registry.has_capabilities?("osint_specialist", ["osint", "analysis"])
      true

      iex> Registry.has_capabilities?("osint_specialist", ["osint", "medical"])
      false

  """
  @spec has_capabilities?(String.t(), [String.t()]) :: boolean()
  def has_capabilities?(agent_id, required_capabilities) do
    case get_agent(agent_id) do
      {:ok, agent} ->
        agent_capabilities = MapSet.new(agent.capabilities || [])

        Enum.all?(required_capabilities, fn capability ->
          MapSet.member?(agent_capabilities, capability)
        end)

      {:error, _} ->
        false
    end
  end
end
