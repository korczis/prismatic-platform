defmodule Prismatic.OSINT.Enrichment.Agents.Technical do
  @moduledoc """
  Generates technical documentation and code examples.
  """

  use Prismatic.OSINT.Enrichment.Agents.BaseAgent

  @impl true
  def get_agent_config do
    %{
      model: "claude-sonnet-4-20250514",
      max_tokens: 8000,
      temperature: 0.2
    }
  end
end
