defmodule Prismatic.PromptEngine do
  @moduledoc """
  Main API for the Prismatic Prompt Engine.

  Provides a unified interface for prompt execution, template management,
  and result storage.
  """

  import Ecto.Query, warn: false

  alias Prismatic.PromptEngine.Executor
  alias Prismatic.Prompts
  alias Prismatic.Prompts.PromptRun
  alias Prismatic.Repo

  require Logger

  @doc """
  Lists all available prompts.
  """
  @spec list_prompts() :: {:ok, [map()]} | {:error, term()}
  def list_prompts do
    # Use Prismatic.Prompts module to list all prompts from storage
    try do
      case Prompts.list() do
        {:ok, prompts} ->
          # Convert prompt structs to simplified maps
          prompt_list =
            Enum.map(prompts, fn prompt ->
              %{
                id: prompt.id,
                name: prompt.name,
                category: Map.get(prompt, :category),
                status: Map.get(prompt, :status, :active),
                description: Map.get(prompt, :description),
                version: Map.get(prompt, :version),
                created_at: Map.get(prompt, :inserted_at),
                updated_at: Map.get(prompt, :updated_at)
              }
            end)

          {:ok, prompt_list}

        {:error, reason} ->
          Logger.error("Failed to list prompts: #{inspect(reason)}")
          {:error, reason}
      end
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
    # Retrieve prompt metadata from Prismatic.Prompts storage
    try do
      case Prompts.get(prompt_name) do
        {:ok, prompt} ->
          # Extract comprehensive metadata
          metadata = %{
            id: prompt.id,
            name: prompt.name,
            description: Map.get(prompt, :description),
            category: Map.get(prompt, :category),
            status: Map.get(prompt, :status, :active),
            version: Map.get(prompt, :version),
            content_preview:
              prompt.content
              |> String.slice(0, 200)
              |> then(&if(String.length(prompt.content) > 200, do: &1 <> "...", else: &1)),
            parameters: Map.get(prompt, :parameters, []),
            tags: Map.get(prompt, :tags, []),
            metadata: Map.get(prompt, :metadata, %{}),
            created_at: Map.get(prompt, :inserted_at),
            updated_at: Map.get(prompt, :updated_at)
          }

          {:ok, metadata}

        {:error, :not_found} ->
          {:error, :prompt_not_found}

        {:error, reason} ->
          Logger.error("Failed to get prompt metadata for '#{prompt_name}': #{inspect(reason)}")
          {:error, reason}
      end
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
  """
  @spec get_history(String.t(), keyword()) :: {:ok, [map()]} | {:error, term()}
  def get_history(prompt_name, opts \\ []) when is_binary(prompt_name) do
    # Query PromptRun schema for execution history
    try do
      limit = Keyword.get(opts, :limit, 50)
      offset = Keyword.get(opts, :offset, 0)

      # Get prompt_version_id from prompt name
      case Prompts.get(prompt_name) do
        {:ok, prompt} ->
          # Query prompt runs for this prompt
          runs =
            from(pr in PromptRun,
              where: pr.prompt_version_id == ^prompt.id or pr.prompt_name == ^prompt_name,
              order_by: [desc: pr.started_at],
              limit: ^limit,
              offset: ^offset,
              select: %{
                id: pr.id,
                status: pr.status,
                started_at: pr.started_at,
                finished_at: pr.finished_at,
                latency_ms: pr.latency_ms,
                tokens_in: pr.tokens_in,
                tokens_out: pr.tokens_out,
                cost: pr.cost,
                params_used: pr.params_used,
                agent_id: pr.agent_id,
                client_id: pr.client_id
              }
            )
            |> Repo.all()

          {:ok, runs}

        {:error, :not_found} ->
          # Prompt not found, but still search by name in case runs exist
          runs =
            from(pr in PromptRun,
              where: pr.prompt_name == ^prompt_name,
              order_by: [desc: pr.started_at],
              limit: ^limit,
              offset: ^offset,
              select: %{
                id: pr.id,
                status: pr.status,
                started_at: pr.started_at,
                finished_at: pr.finished_at,
                latency_ms: pr.latency_ms,
                tokens_in: pr.tokens_in,
                tokens_out: pr.tokens_out,
                cost: pr.cost,
                params_used: pr.params_used,
                agent_id: pr.agent_id,
                client_id: pr.client_id
              }
            )
            |> Repo.all()

          {:ok, runs}

        {:error, reason} ->
          Logger.error("Failed to get prompt history for '#{prompt_name}': #{inspect(reason)}")
          {:error, reason}
      end
    rescue
      error ->
        Logger.error("Error getting prompt history: #{inspect(error)}")
        {:error, :history_retrieval_failed}
    end
  end
end
