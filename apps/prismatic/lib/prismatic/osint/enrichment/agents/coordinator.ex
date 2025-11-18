defmodule Prismatic.OSINT.Enrichment.Agents.Coordinator do
  @moduledoc """
  Plans the enrichment strategy and coordinates other agents.
  """

  use Prismatic.OSINT.Enrichment.Agents.BaseAgent

  @spec get_agent_config() :: {:ok, term()} | {:error, term()}
  def get_agent_config do
    %{
      model: "claude-sonnet-4-20250514",
      max_tokens: 4000,
      temperature: 0.3
    }
  end
end
