defmodule Prismatic.LLM.Clients.OpenRouter do
  @moduledoc """
  OpenRouter LLM client implementation.

  Placeholder for actual OpenRouter API integration.
  For now, delegates to Local adapter for development.
  """

  @behaviour Prismatic.LLM.Client

  require Logger

  @impl Prismatic.LLM.Client
  @spec execute(term(), term()) :: term()
  def execute(prompt, opts \\ %{}) do
    Logger.info("OpenRouter client not implemented, using Local adapter for execute/2")
    # Delegate to local for now
    Prismatic.LLM.Clients.Local.execute(prompt, opts)
  end

  @impl Prismatic.LLM.Client
  @spec run(term(), term(), term()) :: term()
  def run(model, prompt, opts \\ []) do
    Logger.info("OpenRouter client not implemented, using Local adapter")
    # Delegate to local for now
    Prismatic.LLM.Clients.Local.run(model, prompt, opts)
  end
end
