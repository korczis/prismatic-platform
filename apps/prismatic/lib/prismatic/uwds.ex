defmodule Prismatic.UWDS do
  @moduledoc """
  Universal Workflow Definition System (UWDS) - Main Interface.

  UWDS enables LLM-agnostic workflow definition and execution across
  multiple AI providers (Claude, Gemini, Zed, etc.).

  ## Features

  - **Universal Workflows**: Define once, run on any provider
  - **Knowledge Chunks**: Modular documentation for efficient context
  - **Provider Adapters**: Automatic tool mapping per provider
  - **Session Sync**: Cross-provider state synchronization

  ## Quick Start

      # Execute startup workflow
      Prismatic.UWDS.startup(:claude)

      # Execute custom workflow
      Prismatic.UWDS.execute_workflow("my-workflow", provider: :gemini)

      # Session management
      Prismatic.UWDS.start_session(:claude, "Implement feature X")
      Prismatic.UWDS.log_action("create_file", "Created module", ["lib/foo.ex"])
      Prismatic.UWDS.end_session()

  ## Architecture

      .aiad/
      ├── universal/          # UWDS schemas and workflows
      ├── knowledge-chunks/   # Modular documentation
      ├── providers/          # Provider adapters
      └── sync/               # Session state

  """

  alias Prismatic.UWDS.{Executor, Loader, SessionSync}

  # ============================================================================
  # Workflow Execution
  # ============================================================================

  @doc """
  Executes the universal startup workflow.

  This is the main entry point for LLM session initialization.
  Automatically loads documentation, session context, and generates debrief.

  ## Examples

      iex> Prismatic.UWDS.startup(:claude)
      {:ok, %{outputs: %{DEBRIEF_REPORT: "..."}, ...}}

  """
  @spec startup(atom(), keyword()) :: {:ok, map()} | {:error, term()}
  def startup(provider, opts \\ []) do
    execute_workflow("startup-workflow", Keyword.put(opts, :provider, provider))
  end

  @doc """
  Executes a UWDS workflow.

  ## Options

    - `:provider` - Target provider (`:claude`, `:gemini`, `:zed`)
    - `:variables` - Initial workflow variables
    - `:dry_run` - Validate without executing

  ## Examples

      iex> Prismatic.UWDS.execute_workflow("my-workflow", provider: :claude)
      {:ok, %{outputs: %{...}}}

  """
  @spec execute_workflow(String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def execute_workflow(workflow_id, opts \\ []) do
    provider = Keyword.get(opts, :provider, :claude)

    Executor.execute(workflow_id, %{
      provider: provider,
      variables: Keyword.get(opts, :variables, %{}),
      dry_run: Keyword.get(opts, :dry_run, false)
    })
  end

  @doc """
  Validates a workflow can run on a provider.

  ## Examples

      iex> Prismatic.UWDS.validate_workflow("startup-workflow", :gemini)
      :ok

  """
  @spec validate_workflow(String.t(), atom()) :: :ok | {:error, [String.t()]}
  def validate_workflow(workflow_id, provider) do
    Executor.validate_execution(workflow_id, provider)
  end

  # ============================================================================
  # Knowledge Management
  # ============================================================================

  @doc """
  Loads knowledge chunks by priority.

  ## Options

    - `:max_priority` - Maximum priority to load (`:P0`, `:P1`, `:P2`, `:P3`)
    - `:categories` - Filter by categories
    - `:max_tokens` - Total token budget

  ## Examples

      iex> Prismatic.UWDS.load_knowledge(max_priority: :P1)
      {:ok, [%{chunk_id: "platform-core-rules", ...}]}

  """
  @spec load_knowledge(keyword()) :: {:ok, [map()]} | {:error, term()}
  def load_knowledge(opts \\ []) do
    case Loader.list_knowledge_chunks() do
      {:ok, chunk_ids} ->
        chunks =
          chunk_ids
          |> load_all_chunks()
          |> filter_by_priority(Keyword.get(opts, :max_priority))
          |> filter_by_categories(Keyword.get(opts, :categories))
          |> limit_by_tokens(Keyword.get(opts, :max_tokens))

        {:ok, chunks}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Gets a specific knowledge chunk.
  """
  @spec get_chunk(String.t()) :: {:ok, map()} | {:error, term()}
  def get_chunk(chunk_id) do
    Loader.load_knowledge_chunk(chunk_id)
  end

  # ============================================================================
  # Session Management
  # ============================================================================

  @doc """
  Starts a new session with mission description.

  ## Examples

      iex> Prismatic.UWDS.start_session(:claude, "Implement authentication")
      {:ok, %{session_id: "2025-12-05-1234", ...}}

  """
  @spec start_session(atom(), String.t()) :: {:ok, map()} | {:error, term()}
  def start_session(provider, mission_description) do
    case SessionSync.acquire_session(provider) do
      {:ok, state} ->
        SessionSync.update_state(%{
          mission: %{
            description: mission_description,
            status: "active",
            progress_percent: 0
          }
        })

        {:ok, state}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Ends the current session and saves state.
  """
  @spec end_session() :: :ok | {:error, term()}
  def end_session do
    SessionSync.release_session()
  end

  @doc """
  Logs an action in the current session.

  ## Examples

      iex> Prismatic.UWDS.log_action("create_file", "Created user module", ["lib/user.ex"])
      :ok

  """
  @spec log_action(String.t(), String.t(), [String.t()]) :: :ok
  def log_action(type, description, files_affected \\ []) do
    SessionSync.log_action(type, description, files_affected)
  end

  @doc """
  Adds a deliverable to the session.

  ## Examples

      iex> Prismatic.UWDS.add_deliverable("User Module", "code", "lib/user.ex")
      :ok

  """
  @spec add_deliverable(String.t(), String.t(), String.t()) :: :ok
  def add_deliverable(name, type, path) do
    SessionSync.add_deliverable(name, type, path)
  end

  @doc """
  Updates session progress.
  """
  @spec update_progress(integer()) :: :ok | {:error, term()}
  def update_progress(percent) when percent >= 0 and percent <= 100 do
    SessionSync.update_state(%{
      mission: %{progress_percent: percent}
    })
  end

  @doc """
  Gets current session state.
  """
  @spec get_session() :: {:ok, map()} | {:error, :no_session}
  def get_session do
    SessionSync.get_state()
  end

  @doc """
  Hands off session to another provider.

  ## Examples

      iex> Prismatic.UWDS.handoff_to(:gemini)
      {:ok, "## Session Handoff Summary..."}

  """
  @spec handoff_to(atom()) :: {:ok, String.t()} | {:error, term()}
  def handoff_to(target_provider) do
    SessionSync.handoff_to(target_provider)
  end

  # ============================================================================
  # Provider Information
  # ============================================================================

  @doc """
  Lists available providers.
  """
  @spec list_providers() :: {:ok, [atom()]} | {:error, term()}
  def list_providers do
    Loader.list_providers()
  end

  @doc """
  Gets provider adapter configuration.
  """
  @spec get_provider(atom()) :: {:ok, map()} | {:error, term()}
  def get_provider(provider) do
    Loader.load_provider_adapter(provider)
  end

  @doc """
  Lists available workflows.
  """
  @spec list_workflows() :: {:ok, [String.t()]} | {:error, term()}
  def list_workflows do
    Loader.list_workflows()
  end

  # ============================================================================
  # Private Helpers
  # ============================================================================

  defp load_all_chunks(chunk_ids) do
    chunk_ids
    |> Enum.map(fn id ->
      case Loader.load_knowledge_chunk(id) do
        {:ok, chunk} -> chunk
        _ -> nil
      end
    end)
    |> Enum.reject(&is_nil/1)
  end

  defp filter_by_priority(chunks, nil), do: chunks

  defp filter_by_priority(chunks, max_priority) do
    priority_order = ["P0-MANDATORY", "P1-CRITICAL", "P2-IMPORTANT", "P3-OPTIONAL"]

    max_index =
      Enum.find_index(priority_order, &String.starts_with?(&1, Atom.to_string(max_priority)))

    if max_index do
      allowed = Enum.take(priority_order, max_index + 1)
      Enum.filter(chunks, fn chunk -> Map.get(chunk, :priority) in allowed end)
    else
      chunks
    end
  end

  defp filter_by_categories(chunks, nil), do: chunks

  defp filter_by_categories(chunks, categories) when is_list(categories) do
    Enum.filter(chunks, fn chunk -> Map.get(chunk, :category) in categories end)
  end

  defp limit_by_tokens(chunks, nil), do: chunks

  defp limit_by_tokens(chunks, max_tokens) do
    {selected, _} =
      Enum.reduce_while(chunks, {[], 0}, fn chunk, {acc, total} ->
        chunk_tokens = Map.get(chunk, :max_tokens) || 1000

        if total + chunk_tokens <= max_tokens do
          {:cont, {[chunk | acc], total + chunk_tokens}}
        else
          {:halt, {acc, total}}
        end
      end)

    Enum.reverse(selected)
  end
end
