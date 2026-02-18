defmodule Prismatic.PromptEngine do
  @moduledoc """
  Main API for the Prismatic Prompt Engine.

  Provides a unified interface for prompt execution, template management,
  and result storage. Delegates to PromptEngine.Registry for filesystem-based
  prompt discovery from `.claude/prompts/`.
  """

  alias Prismatic.PromptEngine.Executor
  alias Prismatic.PromptEngine.Registry

  require Logger

  @doc """
  Lists all available prompts from the filesystem registry.
  """
  @spec list_prompts() :: {:ok, [map()]} | {:error, term()}
  def list_prompts do
    try do
      Registry.list_all()
    rescue
      error ->
        Logger.error("Error listing prompts: #{inspect(error)}")
        {:error, :list_prompts_failed}
    end
  end

  @doc """
  Gets metadata for a specific prompt.
  """
  @spec get_metadata(String.t()) :: {:ok, map()} | {:error, term()}
  def get_metadata(prompt_name) when is_binary(prompt_name) do
    try do
      Registry.get_metadata(prompt_name)
    rescue
      error ->
        Logger.error("Error getting prompt metadata: #{inspect(error)}")
        {:error, :metadata_retrieval_failed}
    end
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
    # Broadcast reload event via PubSub for any caching layers
    try do
      Phoenix.PubSub.broadcast(
        Prismatic.PubSub,
        "prompt_engine:reload",
        {:prompt_engine, :reload}
      )

      Logger.info("[PromptEngine] Configuration reload broadcast sent")
      :ok
    rescue
      error ->
        Logger.error("[PromptEngine] Failed to broadcast reload: #{inspect(error)}")
        :ok
    end
  end

  @doc """
  Gets execution history for a specific prompt.

  Returns an empty list since prompts are filesystem-based and execution
  history is not yet persisted. Will be populated when prompt execution
  tracking is implemented.
  """
  @spec get_history(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_history(prompt_name, _opts \\ []) when is_binary(prompt_name) do
    {:ok, []}
  end
end
