defmodule Prismatic.OSINT.Enrichment.Agents.UseCase do
  @moduledoc """
  Generates practical use cases and examples.
  """

  use Prismatic.OSINT.Enrichment.Agents.BaseAgent

  @impl true
  def get_agent_config do
    %{
      model: "claude-sonnet-4-20250514",
      max_tokens: 8000,
      temperature: 0.5
    }
  end
end
