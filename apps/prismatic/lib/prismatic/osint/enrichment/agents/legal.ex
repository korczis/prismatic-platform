defmodule Prismatic.OSINT.Enrichment.Agents.Legal do
  @moduledoc """
  Documents legal and compliance requirements.
  """

  use Prismatic.OSINT.Enrichment.Agents.BaseAgent

  @impl true
  def get_agent_config do
    %{
      model: "claude-sonnet-4-20250514",
      max_tokens: 6000,
      temperature: 0.4
    }
  end
end
