defmodule Prismatic.Investigations.AgentSelector do
  @moduledoc """
  Agent selection logic for epistemic investigation runs.

  Selects appropriate OSINT and reasoning agents based on the investigation
  target identifier type. Uses static mapping for MVP with extensibility
  for future dynamic selection.

  ## Agent Types

  ### OSINT Fetchers
  - `:email_intelligence_specialist` - Email breaches, reputation, WHOIS
  - `:osint_engines_specialist` - Multi-engine OSINT (Google, Bing, etc.)
  - `:czech_business_intelligence_specialist` - Czech business registry (IČO)
  - `:google_hacking_specialist` - Advanced Google dorking
  - `:web_crawler_specialist` - Deep web crawling

  ### IR/Reasoning Agents
  - `:risk_intelligence_commander` - Risk assessment and scoring
  - `:identity_intelligence_commander` - Identity verification
  - `:pattern_analysis_specialist` - Pattern recognition

  ## Selection Strategy

  Agent selection is based on identifier type:
  - Email → Email specialists + OSINT engines + risk analysis
  - IČO (Czech) → Czech business specialists + identity verification
  - Domain/URL → Web specialists + OSINT engines + risk analysis
  - Default → General OSINT + risk analysis

  ## Examples

      iex> AgentSelector.select_agents(%Case{identifier_type: :email})
      {:ok, [:email_intelligence_specialist, :osint_engines_specialist, :risk_intelligence_commander]}

      iex> AgentSelector.select_agents(%Case{identifier_type: :ico})
      {:ok, [:czech_business_intelligence_specialist, :osint_engines_specialist, :identity_intelligence_commander]}

      iex> AgentSelector.select_agents(%Case{identifier_type: :domain})
      {:ok, [:osint_engines_specialist, :google_hacking_specialist, :risk_intelligence_commander]}
  """

  require Logger

  alias Prismatic.Investigations.Case

  @type agent_id :: atom()
  @type identifier_type :: :email | :ico | :phone | :url | :domain | :ip | :person | :organization
  @type selection_result :: {:ok, [agent_id()]} | {:error, term()}

  # Agent pool definitions
  @osint_agents [
    :email_intelligence_specialist,
    :osint_engines_specialist,
    :czech_business_intelligence_specialist,
    :google_hacking_specialist,
    :web_crawler_specialist
  ]

  @reasoning_agents [
    :risk_intelligence_commander,
    :identity_intelligence_commander,
    :pattern_analysis_specialist
  ]

  @all_agents @osint_agents ++ @reasoning_agents

  @doc """
  Select agents for investigation based on case identifier type.

  Returns a list of 5-8 agent IDs optimized for the identifier type.

  ## Parameters
    - `case` - Investigation case with identifier_type field

  ## Returns
    - `{:ok, [agent_id]}` - List of selected agent IDs
    - `{:error, reason}` - Error if selection fails

  ## Examples

      iex> case = %Case{identifier: "test@example.com", identifier_type: :email}
      iex> AgentSelector.select_agents(case)
      {:ok, [:email_intelligence_specialist, :osint_engines_specialist, :risk_intelligence_commander]}
  """
  @spec select_agents(Case.t()) :: selection_result()
  def select_agents(%Case{} = investigation_case) do
    identifier_type = investigation_case.identifier_type

    Logger.info("Selecting agents for identifier_type: #{identifier_type}")

    agents = select_by_type(identifier_type)

    Logger.info("Selected #{length(agents)} agents: #{inspect(agents)}")

    {:ok, agents}
  rescue
    e in [RuntimeError, ArgumentError, KeyError] ->
      Logger.warning("Agent selection failed: #{inspect(e)}")
      {:error, {:agent_selection_failed, e}}
  end

  @doc """
  Get all available OSINT agents.

  ## Returns
    - List of OSINT agent IDs

  ## Examples

      iex> AgentSelector.osint_agents()
      [:email_intelligence_specialist, :osint_engines_specialist, ...]
  """
  @spec osint_agents() :: [agent_id()]
  def osint_agents, do: @osint_agents

  @doc """
  Get all available reasoning agents.

  ## Returns
    - List of reasoning agent IDs

  ## Examples

      iex> AgentSelector.reasoning_agents()
      [:risk_intelligence_commander, :identity_intelligence_commander, ...]
  """
  @spec reasoning_agents() :: [agent_id()]
  def reasoning_agents, do: @reasoning_agents

  @doc """
  Get all available agents.

  ## Returns
    - List of all agent IDs

  ## Examples

      iex> AgentSelector.all_agents()
      [:email_intelligence_specialist, :osint_engines_specialist, ...]
  """
  @spec all_agents() :: [agent_id()]
  def all_agents, do: @all_agents

  ## Private Functions

  @spec select_by_type(identifier_type()) :: [agent_id()]
  defp select_by_type(:email) do
    [
      :email_intelligence_specialist,
      :osint_engines_specialist,
      :google_hacking_specialist,
      :risk_intelligence_commander,
      :identity_intelligence_commander
    ]
  end

  defp select_by_type(:ico) do
    [
      :czech_business_intelligence_specialist,
      :osint_engines_specialist,
      :identity_intelligence_commander,
      :pattern_analysis_specialist,
      :risk_intelligence_commander
    ]
  end

  defp select_by_type(:domain) do
    [
      :osint_engines_specialist,
      :google_hacking_specialist,
      :web_crawler_specialist,
      :risk_intelligence_commander,
      :pattern_analysis_specialist
    ]
  end

  defp select_by_type(:url) do
    [
      :web_crawler_specialist,
      :osint_engines_specialist,
      :google_hacking_specialist,
      :risk_intelligence_commander,
      :pattern_analysis_specialist
    ]
  end

  defp select_by_type(:phone) do
    [
      :osint_engines_specialist,
      :identity_intelligence_commander,
      :pattern_analysis_specialist,
      :risk_intelligence_commander
    ]
  end

  defp select_by_type(:ip) do
    [
      :osint_engines_specialist,
      :pattern_analysis_specialist,
      :risk_intelligence_commander
    ]
  end

  defp select_by_type(:person) do
    [
      :osint_engines_specialist,
      :google_hacking_specialist,
      :identity_intelligence_commander,
      :pattern_analysis_specialist,
      :risk_intelligence_commander
    ]
  end

  defp select_by_type(:organization) do
    [
      :osint_engines_specialist,
      :google_hacking_specialist,
      :czech_business_intelligence_specialist,
      :pattern_analysis_specialist,
      :risk_intelligence_commander
    ]
  end

  # Default fallback for unknown types
  defp select_by_type(_unknown) do
    Logger.warning("Unknown identifier type, using default agent selection")

    [
      :osint_engines_specialist,
      :risk_intelligence_commander,
      :identity_intelligence_commander,
      :pattern_analysis_specialist
    ]
  end
end
