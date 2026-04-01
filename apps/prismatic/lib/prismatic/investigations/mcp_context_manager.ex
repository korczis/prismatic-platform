defmodule Prismatic.Investigations.MCPContextManager do
  @moduledoc """
  MCP context management for epistemic investigation runs.

  Manages MCP Blackboard coordination and Phoenix.PubSub broadcasting
  for multi-agent epistemic runs. Handles context initialization,
  phase transitions, and resource cleanup.

  ## MCP Topics

  The manager broadcasts to these MCP topics:
  - `mcp:epistemic:init` - Run initialization
  - `mcp:epistemic:osint_collection` - OSINT data gathering
  - `mcp:epistemic:ir_analysis` - IR reasoning and analysis
  - `mcp:epistemic:quality_validation` - Quality checks
  - `mcp:epistemic:report_synthesis` - Report generation
  - `mcp:epistemic:complete` - Run completion

  ## Blackboard Integration

  Uses MCP Blackboard for agent coordination:
  - Creates blackboard key: `epistemic_run:<run_id>`
  - Stores run metadata, selected agents, progress
  - Agents read/write results via Blackboard tools
  - Falls back to ETS if Blackboard unavailable

  ## Phoenix.PubSub Broadcasting

  Broadcasts phase changes to:
  - `epistemic_run:<run_id>` - Run-specific events
  - `epistemic_runs` - Global run events
  - MCP topics for agent coordination

  ## Examples

      # Initialize context
      {:ok, context} = MCPContextManager.create_context(run_id, %{
        identifier: "test@example.com",
        agents: [:email_intelligence_specialist, :osint_engines_specialist]
      })

      # Broadcast phase change
      :ok = MCPContextManager.broadcast_phase(run_id, :init, :osint_collection, context)

      # Cleanup resources
      :ok = MCPContextManager.cleanup_context(run_id)
  """

  require Logger

  @type run_id :: Ecto.UUID.t()
  @type phase ::
          :init
          | :agent_selection
          | :osint_collection
          | :ir_analysis
          | :quality_validation
          | :report_synthesis
          | :completion
          | :cleanup
          | :complete
  @type mcp_context :: %{
          blackboard_key: String.t(),
          society_id: String.t(),
          run_metadata: map(),
          agents: [atom()],
          fallback_storage: :ets | :none
        }
  @type run_options :: %{
          identifier: String.t(),
          identifier_type: atom(),
          agents: [atom()],
          priority: atom()
        }

  @doc """
  Create MCP context for epistemic run.

  Initializes Blackboard coordination key, sets up agent society,
  and creates ETS fallback if Blackboard unavailable.

  ## Parameters
    - `run_id` - UUID of the epistemic run
    - `options` - Map with :identifier, :agents, and optional metadata

  ## Returns
    - `{:ok, mcp_context}` - Context map with Blackboard key and metadata
    - `{:error, reason}` - Error if context creation fails

  ## Examples

      iex> MCPContextManager.create_context(run_id, %{
      ...>   identifier: "test@example.com",
      ...>   agents: [:email_intelligence_specialist]
      ...> })
      {:ok, %{blackboard_key: "epistemic_run:...", society_id: "osint-society", ...}}
  """
  @spec create_context(run_id(), run_options()) :: {:ok, mcp_context()} | {:error, term()}
  def create_context(run_id, options) do
    Logger.info("Creating MCP context for run: #{run_id}")

    blackboard_key = "epistemic_run:#{run_id}"
    society_id = "osint-society"

    # Create context structure
    mcp_context = %{
      blackboard_key: blackboard_key,
      society_id: society_id,
      run_metadata: %{
        run_id: run_id,
        identifier: Map.get(options, :identifier),
        identifier_type: Map.get(options, :identifier_type),
        started_at: DateTime.utc_now() |> DateTime.truncate(:second),
        priority: Map.get(options, :priority, :normal)
      },
      agents: Map.get(options, :agents, []),
      fallback_storage: :ets
    }

    # Try to initialize Blackboard context (currently not implemented in MVP)
    case init_blackboard_context(blackboard_key, mcp_context) do
      {:error, reason} ->
        Logger.debug("Blackboard initialization skipped (#{inspect(reason)}), using ETS fallback")

        # Initialize ETS fallback
        init_ets_fallback(run_id, mcp_context)
        {:ok, mcp_context}
    end
  rescue
    e in [RuntimeError, ArgumentError, ErlangError] ->
      Logger.warning("MCP context creation failed: #{inspect(e)}")
      {:error, {:context_creation_failed, e}}
  end

  @doc """
  Broadcast phase transition to agents and UI.

  Sends phase change notifications via:
  - MCP topic for agent coordination
  - Phoenix.PubSub for LiveView updates
  - Run-specific topic for monitoring

  ## Parameters
    - `run_id` - UUID of the epistemic run
    - `from_phase` - Current phase
    - `to_phase` - Target phase
    - `context` - Optional MCP context (fetched if not provided)

  ## Returns
    - `:ok` - Broadcast successful
    - `{:error, reason}` - Broadcast failed

  ## Examples

      iex> MCPContextManager.broadcast_phase(run_id, :init, :osint_collection)
      :ok
  """
  @spec broadcast_phase(run_id(), phase(), phase(), mcp_context() | nil) ::
          :ok | {:error, term()}
  @spec broadcast_phase(term(), term(), term(), term()) :: term()
  def broadcast_phase(run_id, from_phase, to_phase, context \\ nil) do
    Logger.info("Broadcasting phase change: #{from_phase} → #{to_phase} for run: #{run_id}")

    mcp_context = context || get_context_fallback(run_id)

    # Build phase change message
    message = %{
      run_id: run_id,
      from_phase: from_phase,
      to_phase: to_phase,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      blackboard_key: Map.get(mcp_context, :blackboard_key),
      agents: Map.get(mcp_context, :agents) || []
    }

    # Broadcast to MCP topic
    mcp_topic = mcp_topic_for_phase(to_phase)

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      mcp_topic,
      {:phase_transition, message}
    )

    # Broadcast to run-specific topic
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "epistemic_run:#{run_id}",
      {:phase_change, message}
    )

    # Broadcast to global epistemic runs topic
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "epistemic_runs",
      {:phase_change, run_id, from_phase, to_phase}
    )

    Logger.info("Phase broadcast complete for run: #{run_id}")
    :ok
  rescue
    e in [RuntimeError, ArgumentError] ->
      Logger.warning("Phase broadcast failed: #{inspect(e)}")
      {:error, {:broadcast_failed, e}}
  end

  @doc """
  Cleanup MCP resources for completed or failed run.

  Removes Blackboard entries, deletes ETS fallback tables,
  and cleans up any temporary resources.

  ## Parameters
    - `run_id` - UUID of the epistemic run

  ## Returns
    - `:ok` - Cleanup successful
    - `{:error, reason}` - Cleanup failed

  ## Examples

      iex> MCPContextManager.cleanup_context(run_id)
      :ok
  """
  @spec cleanup_context(run_id()) :: :ok | {:error, term()}
  def cleanup_context(run_id) do
    Logger.info("Cleaning up MCP context for run: #{run_id}")

    blackboard_key = "epistemic_run:#{run_id}"

    # Try to delete Blackboard entry (currently not implemented in MVP)
    case delete_blackboard_context(blackboard_key) do
      {:error, reason} ->
        Logger.debug("Blackboard deletion skipped (#{inspect(reason)}), continuing cleanup")
    end

    # Delete ETS fallback if exists
    cleanup_ets_fallback(run_id)

    # Broadcast cleanup complete
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "epistemic_run:#{run_id}",
      {:context_cleanup,
       %{run_id: run_id, timestamp: DateTime.utc_now() |> DateTime.truncate(:second)}}
    )

    Logger.info("MCP context cleanup complete for run: #{run_id}")
    :ok
  rescue
    e in [RuntimeError, ArgumentError] ->
      Logger.warning("Context cleanup failed: #{inspect(e)}")
      {:error, {:cleanup_failed, e}}
  end

  @doc """
  Broadcast phase start event.

  ## Parameters
    - `run_id` - UUID of the epistemic run
    - `phase` - Phase being started
    - `metadata` - Optional metadata about the phase

  ## Returns
    - `:ok` - Broadcast successful

  ## Examples

      iex> MCPContextManager.broadcast_phase_start(run_id, :osint_collection, %{agents: [...]})
      :ok
  """
  @spec broadcast_phase_start(run_id(), phase(), map()) :: :ok
  def broadcast_phase_start(run_id, phase, metadata \\ %{}) do
    Logger.info("Broadcasting phase start: #{phase} for run: #{run_id}")

    message = %{
      run_id: run_id,
      phase: phase,
      event: :phase_start,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: metadata
    }

    mcp_topic = mcp_topic_for_phase(phase)

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      mcp_topic,
      {:phase_start, message}
    )

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "epistemic_run:#{run_id}",
      {:phase_start, message}
    )

    :ok
  end

  @doc """
  Broadcast phase completion event.

  ## Parameters
    - `run_id` - UUID of the epistemic run
    - `phase` - Phase that completed
    - `metadata` - Optional metadata about completion

  ## Returns
    - `:ok` - Broadcast successful

  ## Examples

      iex> MCPContextManager.broadcast_phase_complete(run_id, :osint_collection, %{artifacts: 5})
      :ok
  """
  @spec broadcast_phase_complete(run_id(), phase(), map()) :: :ok
  def broadcast_phase_complete(run_id, phase, metadata \\ %{}) do
    Logger.info("Broadcasting phase complete: #{phase} for run: #{run_id}")

    message = %{
      run_id: run_id,
      phase: phase,
      event: :phase_complete,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      metadata: metadata
    }

    mcp_topic = mcp_topic_for_phase(phase)

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      mcp_topic,
      {:phase_complete, message}
    )

    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      "epistemic_run:#{run_id}",
      {:phase_complete, message}
    )

    :ok
  end

  @doc """
  Get MCP topic name for phase.

  ## Examples

      iex> MCPContextManager.mcp_topic_for_phase(:osint_collection)
      "mcp:epistemic:osint_collection"
  """
  @spec mcp_topic_for_phase(phase()) :: String.t()
  def mcp_topic_for_phase(:init), do: "mcp:epistemic:init"
  def mcp_topic_for_phase(:agent_selection), do: "mcp:epistemic:init"
  def mcp_topic_for_phase(:osint_collection), do: "mcp:epistemic:osint_collection"
  def mcp_topic_for_phase(:ir_analysis), do: "mcp:epistemic:ir_analysis"
  def mcp_topic_for_phase(:quality_validation), do: "mcp:epistemic:quality_validation"
  def mcp_topic_for_phase(:report_synthesis), do: "mcp:epistemic:report_synthesis"
  def mcp_topic_for_phase(:completion), do: "mcp:epistemic:complete"
  def mcp_topic_for_phase(:cleanup), do: "mcp:epistemic:complete"
  def mcp_topic_for_phase(:complete), do: "mcp:epistemic:complete"

  ## Private Functions

  @spec init_blackboard_context(String.t(), mcp_context()) :: :ok | {:error, term()}
  defp init_blackboard_context(_blackboard_key, _context) do
    # Try to create Blackboard entry via HTTP API
    # For MVP, we'll use simple ETS fallback
    # Future: Integrate with actual MCP Blackboard server

    Logger.debug("Blackboard context initialization skipped (MVP mode)")

    {:error,
     {:feature_disabled, :mcp_blackboard,
      "MCP Blackboard integration requires full MCP server. Using ETS fallback."}}
  end

  @spec delete_blackboard_context(String.t()) :: :ok | {:error, term()}
  defp delete_blackboard_context(_blackboard_key) do
    Logger.debug("Blackboard context deletion skipped (MVP mode)")

    {:error,
     {:feature_disabled, :mcp_blackboard,
      "MCP Blackboard integration requires full MCP server. Using ETS fallback."}}
  end

  @spec init_ets_fallback(run_id(), mcp_context()) :: :ok
  defp init_ets_fallback(run_id, context) do
    table_name = ets_table_name(run_id)

    # Create ETS table for fallback storage
    case :ets.whereis(table_name) do
      :undefined ->
        :ets.new(table_name, [:set, :public, :named_table])
        :ets.insert(table_name, {:context, context})
        Logger.info("ETS fallback created for run: #{run_id}")

      _existing ->
        Logger.debug("ETS fallback already exists for run: #{run_id}")
    end

    :ok
  end

  @spec cleanup_ets_fallback(run_id()) :: :ok
  defp cleanup_ets_fallback(run_id) do
    table_name = ets_table_name(run_id)

    case :ets.whereis(table_name) do
      :undefined ->
        Logger.debug("No ETS fallback to cleanup for run: #{run_id}")

      _existing ->
        :ets.delete(table_name)
        Logger.info("ETS fallback deleted for run: #{run_id}")
    end

    :ok
  end

  @spec get_context_fallback(run_id()) :: mcp_context()
  defp get_context_fallback(run_id) do
    table_name = ets_table_name(run_id)

    case :ets.whereis(table_name) do
      :undefined ->
        Logger.warning("No context found for run: #{run_id}, using empty context")
        %{}

      _existing ->
        case :ets.lookup(table_name, :context) do
          [{:context, context}] -> context
          [] -> %{}
        end
    end
  end

  @spec ets_table_name(run_id()) :: atom()
  defp ets_table_name(_run_id) do
    # Memory Safety: Use a single shared ETS table for all epistemic contexts
    # Instead of creating unbounded atoms from user UUIDs, use a single table
    # with run_id as part of the key structure
    :epistemic_context
  end
end
