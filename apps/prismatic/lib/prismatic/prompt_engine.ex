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

  @doc """
  Reloads the prompt engine configuration and cache.
  """
  @spec reload() :: :ok
  def reload do
    # TODO(PLAT-1198): Implement prompt engine reload [priority:medium, cache]
    :ok
  end

  @doc """
  Gets execution history for a specific prompt.
  """
  @spec get_history(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_history(_prompt_name, _opts \\ []) do
    # TODO(PLAT-1199): Implement execution history [priority:medium, data]
    {:ok, []}
  end
end
