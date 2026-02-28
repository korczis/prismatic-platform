defmodule Prismatic.OSINT.Enrichment.Agents.Validator do
  @moduledoc """
  Validates enriched content for quality and completeness.
  """

  use Prismatic.OSINT.Enrichment.Agents.BaseAgent

  @spec get_agent_config() :: {:ok, term()} | {:error, term()}
  def get_agent_config do
    %{
      model: "claude-sonnet-4-20250514",
      max_tokens: 4000,
      temperature: 0.1
    }
  end
end
