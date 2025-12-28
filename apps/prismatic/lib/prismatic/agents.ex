defmodule Prismatic.Agents do
  @moduledoc """
  Agent management module providing access to platform agent registry.

  This module provides unified access to agent information from multiple sources:
  - AIAD agent definitions from `.aiad/agents/` directory
  - Runtime agents from PrismaticAgents.Registry
  - Schema-based agents from database

  Used by MetaEvolution framework and other platform components.
  """

  require Logger

  @aiad_agents_path ".aiad/agents"

  @doc """
  Lists all agents from all sources.

  Returns a combined list of agents from:
  1. AIAD agent definitions (markdown files)
  2. Runtime registered agents (ETS-based registry)
  3. Database schema agents (if available)

  ## Examples

      iex> agents = Prismatic.Agents.list_all()
      iex> is_list(agents)
      true

  """
  @spec list_all() :: list()
  def list_all do
    aiad_agents = list_aiad_agents()
    runtime_agents = list_runtime_agents()

    # Merge and deduplicate by agent ID
    (aiad_agents ++ runtime_agents)
    |> Enum.uniq_by(fn agent -> Map.get(agent, :id) || Map.get(agent, "id") end)
  end

  @doc """
  Lists agents from AIAD definitions.

  Scans the `.aiad/agents/` directory for agent definition files.
  """
  @spec list_aiad_agents() :: list()
  def list_aiad_agents do
    case File.ls(@aiad_agents_path) do
      {:ok, files} ->
        files
        |> Enum.filter(&String.ends_with?(&1, ".agent.md"))
        |> Enum.map(fn file ->
          agent_id = file |> String.replace(".agent.md", "")

          %{
            id: agent_id,
            source: :aiad,
            path: Path.join(@aiad_agents_path, file),
            type: :aiad_definition
          }
        end)

      {:error, _reason} ->
        # AIAD directory may not exist in all environments
        []
    end
  end

  @doc """
  Lists agents from runtime registry.

  Returns agents currently registered in the PrismaticAgents.Registry.
  """
  @spec list_runtime_agents() :: list()
  def list_runtime_agents do
    if Code.ensure_loaded?(PrismaticAgents.Registry) do
      case PrismaticAgents.Registry.list_all_agents() do
        {:ok, agents} ->
          Enum.map(agents, fn agent ->
            Map.put(agent, :source, :runtime)
          end)

        _ ->
          []
      end
    else
      []
    end
  end

  @doc """
  Returns count of all agents.
  """
  @spec count() :: non_neg_integer()
  def count do
    length(list_all())
  end
end
