defmodule PrismaticWeb.Test.AgentRegistryBehavior do
  @moduledoc """
  Behavior defining the contract for AgentRegistry mocking.

  This behavior defines all the callbacks needed for testing
  AgentRegistryLive and other components that interact with
  the AgentRegistry context.
  """

  alias PrismaticWeb.Contexts.AgentRegistry.Agent

  @doc """
  Lists all agents in the registry.
  """
  @callback list_agents() :: [Agent.t()]

  @doc """
  Gets a specific agent by ID.
  """
  @callback get_agent(agent_id :: String.t()) :: Agent.t() | nil

  @doc """
  Gets agent statistics.
  """
  @callback get_agent_stats() :: %{
              total: non_neg_integer(),
              by_classification: map(),
              by_status: map(),
              by_tier: map()
            }

  @doc """
  Searches agents by query string.
  """
  @callback search_agents(query :: String.t()) :: [Agent.t()]

  @doc """
  Gets agents filtered by classification.
  """
  @callback get_agents_by_classification(classification :: String.t()) :: [Agent.t()]

  @doc """
  Gets agents filtered by tier.
  """
  @callback get_agents_by_tier(tier :: non_neg_integer()) :: [Agent.t()]
end
