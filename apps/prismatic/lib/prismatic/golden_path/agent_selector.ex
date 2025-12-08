defmodule Prismatic.GoldenPath.AgentSelector do
  @moduledoc """
  Selects appropriate intelligence agents based on investigation type.

  Maps identifier types to specialized OSINT and analysis agents
  for comprehensive intelligence gathering.
  """

  @type identifier_type :: :email | :domain | :ico | :phone | :ip | :person | :unknown
  @type agent_list :: [String.t()]

  @doc """
  Selects agents appropriate for the given normalized input.

  ## Examples

      iex> AgentSelector.select_agents(%{type: :email, value: "jan@company.cz"})
      {:ok, ["email-intelligence-specialist", "osint-engines-specialist", "risk-intelligence-commander"]}
  """
  @spec select_agents(map()) :: {:ok, agent_list()} | {:error, term()}
  def select_agents(%{type: type}) do
    agents = agents_for_type(type)
    {:ok, agents}
  end

  def select_agents(_), do: {:error, :invalid_input}

  @doc """
  Returns the list of agents for a specific identifier type.
  """
  @spec agents_for_type(identifier_type()) :: agent_list()
  def agents_for_type(:email) do
    [
      "email-intelligence-specialist",
      "osint-engines-specialist",
      "risk-intelligence-commander",
      "identity-intelligence-commander"
    ]
  end

  def agents_for_type(:domain) do
    [
      "multi-engine-osint-specialist",
      "osint-engines-specialist",
      "risk-intelligence-commander",
      "network-intelligence-commander"
    ]
  end

  def agents_for_type(:ico) do
    [
      "czech-business-intelligence-specialist",
      "risk-intelligence-commander",
      "financial-intelligence-commander",
      "identity-intelligence-commander"
    ]
  end

  def agents_for_type(:phone) do
    [
      "osint-engines-specialist",
      "identity-intelligence-commander",
      "risk-intelligence-commander"
    ]
  end

  def agents_for_type(:ip) do
    [
      "network-intelligence-commander",
      "osint-shodan-specialist",
      "risk-intelligence-commander"
    ]
  end

  def agents_for_type(:person) do
    [
      "osint-engines-specialist",
      "identity-intelligence-commander",
      "social-media-network-analyst",
      "risk-intelligence-commander"
    ]
  end

  def agents_for_type(_) do
    [
      "osint-engines-specialist",
      "risk-intelligence-commander"
    ]
  end

  @doc """
  Returns the primary agent for a given type (first in priority).
  """
  @spec primary_agent(identifier_type()) :: String.t()
  def primary_agent(type), do: type |> agents_for_type() |> List.first()

  @doc """
  Returns all available agent IDs across all types.
  """
  @spec all_agents() :: agent_list()
  def all_agents do
    [:email, :domain, :ico, :phone, :ip, :person]
    |> Enum.flat_map(&agents_for_type/1)
    |> Enum.uniq()
  end
end
