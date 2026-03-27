defmodule PrismaticAgents.DSL.AgentDefinition do
  @moduledoc """
  Struct for compile-time validated agent definitions.

  ## Examples

      iex> %PrismaticAgents.DSL.AgentDefinition{id: :test, tier: :tactical, version: "1.0.0", description: "Test agent"}
      %PrismaticAgents.DSL.AgentDefinition{id: :test, tier: :tactical, version: "1.0.0", description: "Test agent", capabilities: [], tools: [], doctrines: [:nmnd], category: :general, priority: :p2, model: :"claude-sonnet-4", collaborates_with: [], reports_to: nil, status: :active}

  """

  @enforce_keys [:id]
  defstruct [
    :id,
    :reports_to,
    tier: :operational,
    version: "1.0.0",
    description: "",
    capabilities: [],
    tools: [],
    doctrines: [:nmnd],
    category: :general,
    priority: :p2,
    model: :"claude-sonnet-4",
    collaborates_with: [],
    status: :active
  ]

  @type t :: %__MODULE__{
          id: atom(),
          tier: :strategic | :tactical | :operational | :foundation,
          version: String.t(),
          description: String.t(),
          capabilities: [atom()],
          tools: [atom()],
          doctrines: [atom()],
          category: atom(),
          priority: :p0 | :p1 | :p2 | :p3,
          model: atom(),
          collaborates_with: [atom()],
          reports_to: atom() | nil,
          status: :active | :inactive | :development | :deprecated
        }
end
