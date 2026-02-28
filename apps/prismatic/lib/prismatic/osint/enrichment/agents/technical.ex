defmodule Prismatic.OSINT.Enrichment.Agents.Technical do
  @moduledoc """
  Generates technical documentation and code examples.
  """

  use Prismatic.OSINT.Enrichment.Agents.BaseAgent

  @spec get_agent_config() :: {:ok, term()} | {:error, term()}
  def get_agent_config do
    %{
      model: "claude-sonnet-4-20250514",
      max_tokens: 8000,
      temperature: 0.2
    }
  end
end
