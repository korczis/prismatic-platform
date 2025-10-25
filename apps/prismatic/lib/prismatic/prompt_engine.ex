defmodule Prismatic.PromptEngine do
  @moduledoc """
  Main API for the Prismatic Prompt Engine.

  Provides a unified interface for prompt execution, template management,
  and result storage.
  """

  alias Prismatic.PromptEngine.Executor

  @doc """
  Lists all available prompts.
  """
  @spec list_prompts() :: {:ok, [map()]} | {:error, term()}
  def list_prompts do
    # TODO(PLAT-1196): Implement prompt registry [priority:high, misc]
    {:ok, []}
  end

  @doc """
  Gets metadata for a specific prompt.
  """
  @spec get_metadata(String.t()) :: {:ok, map()} | {:error, term()}
  def get_metadata(_prompt_name) do
    # TODO(PLAT-1197): Implement metadata retrieval [priority:high, data]
    {:ok, %{}}
  end

  @doc """
  Runs a prompt with given parameters.
  """
  @spec run(String.t(), map(), keyword()) :: {:ok, term()} | {:error, term()}
  def run(prompt_name, params, opts \\ []) do
    Executor.execute(prompt_name, params, opts)
  end
end
