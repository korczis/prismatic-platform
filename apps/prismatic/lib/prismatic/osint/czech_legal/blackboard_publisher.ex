defmodule Prismatic.OSINT.CzechLegal.BlackboardPublisher do
  @moduledoc """
  MCP Blackboard publisher for Czech Legal OSINT agents.

  Provides cross-agent coordination by publishing agent results to the MCP Blackboard,
  enabling real-time visibility and aggregation of Czech legal intelligence data.

  ## Architecture

  Uses frame-per-investigation pattern:
  - Frame: `czech_legal_investigation:{investigation_id}`
  - Keys: `metadata`, `{agent_id}_result`, `aggregated_result`

  ## Features

  - **Agent Result Publishing**: All agent results published to blackboard
  - **Investigation Lifecycle**: Create → Execute → Aggregate → Complete
  - **Cross-Agent Visibility**: Any agent can query investigation status
  - **Real-time Coordination**: AggregatorAgent monitors for completion

  ## Usage

      # Start investigation
      BlackboardPublisher.start_investigation("inv-123", "12345678")

      # Publish agent result
      BlackboardPublisher.publish_agent_result("inv-123", "isir_agent", result)

      # Check completion
      BlackboardPublisher.investigation_complete?("inv-123")

      # Get all results
      {:ok, results} = BlackboardPublisher.get_investigation_results("inv-123")
  """

  require Logger

  @frame_prefix "czech_legal_investigation"

  @source_agents [:isir, :court_cases, :executors, :commercial_register]

  # ============================================================================
  # Investigation Lifecycle
  # ============================================================================

  @doc """
  Start a new Czech legal investigation.

  Creates the investigation frame with metadata tracking:
  - Investigation status
  - Pending/complete agents
  - Entity information
  - Timestamps

  ## Parameters

  - `investigation_id` - Unique investigation identifier
  - `entity_id` - Entity being investigated (IČO, name, etc.)
  - `opts` - Optional settings:
    - `:entity_type` - `:company` or `:individual` (default: `:company`)
    - `:agents` - List of agents to use (default: all source agents)

  ## Returns

  - `{:ok, metadata}` - Investigation started successfully
  - `{:error, reason}` - Failed to start investigation

  ## Examples

      iex> alias Prismatic.OSINT.CzechLegal.BlackboardPublisher
      iex> {:ok, meta} = BlackboardPublisher.start_investigation("inv-doc-1", "12345678")
      iex> meta.investigation_id
      "inv-doc-1"
      iex> meta.status
      :in_progress
      iex> meta.entity_type
      :company

      iex> alias Prismatic.OSINT.CzechLegal.BlackboardPublisher
      iex> {:ok, meta} = BlackboardPublisher.start_investigation("inv-doc-2", "Jan Novák", entity_type: :individual)
      iex> meta.entity_type
      :individual
      iex> meta.status
      :in_progress
  """
  @spec start_investigation(String.t(), String.t(), keyword()) :: {:ok, map()} | {:error, term()}
  def start_investigation(investigation_id, entity_id, opts \\ []) do
    entity_type = Keyword.get(opts, :entity_type, :company)
    agents = Keyword.get(opts, :agents, @source_agents)

    frame = investigation_frame(investigation_id)

    metadata = %{
      investigation_id: investigation_id,
      entity_id: entity_id,
      entity_type: entity_type,
      status: :in_progress,
      agents_pending: agents,
      agents_complete: [],
      created_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
      updated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    case blackboard_put(frame, "metadata", metadata) do
      {:ok, _} ->
        Logger.info(
          "[BlackboardPublisher] Started investigation #{investigation_id} for #{entity_id}"
        )

        {:ok, metadata}

      {:error, reason} = error ->
        Logger.error("[BlackboardPublisher] Failed to start investigation: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Publish an agent result to the investigation blackboard.

  This is called by Czech Legal agents after completing their task.
  Automatically updates investigation metadata to track completion.

  ## Parameters

  - `investigation_id` - Investigation identifier
  - `agent_id` - Agent that produced the result (e.g., "isir_agent")
  - `result` - Agent result data (any term)
  - `opts` - Optional settings:
    - `:confidence` - Confidence score (0.0-1.0)
    - `:metadata` - Additional metadata

  ## Returns

  - `{:ok, entry}` - Result published successfully
  - `{:error, reason}` - Failed to publish

  ## Examples

      iex> alias Prismatic.OSINT.CzechLegal.BlackboardPublisher
      iex> # First start an investigation (required)
      iex> {:ok, _meta} = BlackboardPublisher.start_investigation("inv-pub-1", "12345678")
      iex> # Then publish a result
      iex> {:ok, entry} = BlackboardPublisher.publish_agent_result("inv-pub-1", "isir_agent", %{proceedings: []})
      iex> entry.agent_id
      "isir_agent"
      iex> entry.result
      %{proceedings: []}
  """
  @spec publish_agent_result(String.t(), String.t(), term(), keyword()) ::
          {:ok, map()} | {:error, term()}
  def publish_agent_result(investigation_id, agent_id, result, opts \\ []) do
    frame = investigation_frame(investigation_id)
    key = "#{agent_id}_result"

    entry = %{
      agent_id: agent_id,
      result: result,
      confidence: Keyword.get(opts, :confidence, 1.0),
      metadata: Keyword.get(opts, :metadata, %{}),
      timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    with {:ok, _} <- blackboard_put(frame, key, entry),
         :ok <- mark_agent_complete(investigation_id, agent_id) do
      Logger.info(
        "[BlackboardPublisher] Published result from #{agent_id} for investigation #{investigation_id}"
      )

      {:ok, entry}
    else
      {:error, reason} = error ->
        Logger.error("[BlackboardPublisher] Failed to publish result: #{inspect(reason)}")
        error
    end
  end

  @doc """
  Mark an agent as complete in the investigation metadata.

  Atomically updates the metadata to move agent from pending to complete.
  """
  @spec mark_agent_complete(String.t(), String.t()) :: :ok | {:error, term()}
  def mark_agent_complete(investigation_id, agent_id) do
    frame = investigation_frame(investigation_id)
    agent_atom = normalize_agent_id(agent_id)

    case blackboard_update(frame, "metadata", fn meta ->
           updated_pending = List.delete(meta.agents_pending, agent_atom)
           updated_complete = [agent_atom | meta.agents_complete] |> Enum.uniq()

           new_status =
             if Enum.empty?(updated_pending), do: :ready_for_aggregation, else: meta.status

           %{
             meta
             | agents_pending: updated_pending,
               agents_complete: updated_complete,
               status: new_status,
               updated_at:
                 DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
           }
         end) do
      {:ok, _} -> :ok
      error -> error
    end
  end

  @doc """
  Check if an investigation has all agent results.

  ## Returns

  - `true` - All agents have completed
  - `false` - Some agents still pending
  """
  @spec investigation_complete?(String.t()) :: boolean()
  def investigation_complete?(investigation_id) do
    case get_metadata(investigation_id) do
      {:ok, metadata} ->
        Enum.empty?(metadata.agents_pending)

      {:error, _} ->
        false
    end
  end

  @doc """
  Complete an investigation and publish final aggregated result.

  ## Parameters

  - `investigation_id` - Investigation identifier
  - `aggregated_result` - Final aggregated data
  - `opts` - Optional settings

  ## Returns

  - `{:ok, report}` - Investigation completed successfully
  - `{:error, reason}` - Failed to complete
  """
  @spec complete_investigation(String.t(), map(), keyword()) :: {:ok, map()} | {:error, term()}
  def complete_investigation(investigation_id, aggregated_result, opts \\ []) do
    frame = investigation_frame(investigation_id)

    report = %{
      aggregated_result: aggregated_result,
      risk_score: Keyword.get(opts, :risk_score),
      summary: Keyword.get(opts, :summary),
      completed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
    }

    with {:ok, _} <- blackboard_put(frame, "aggregated_result", report),
         {:ok, _} <- update_investigation_status(investigation_id, :completed) do
      Logger.info("[BlackboardPublisher] Completed investigation #{investigation_id}")
      {:ok, report}
    end
  end

  # ============================================================================
  # Query Functions
  # ============================================================================

  @doc """
  Get investigation metadata.

  ## Returns

  - `{:ok, metadata}` - Metadata found
  - `{:error, :not_found}` - Investigation not found
  """
  @spec get_metadata(String.t()) :: {:ok, map()} | {:error, term()}
  def get_metadata(investigation_id) do
    frame = investigation_frame(investigation_id)

    case blackboard_get(frame, "metadata") do
      {:ok, %{value: metadata}} -> {:ok, metadata}
      {:ok, nil} -> {:error, :not_found}
      {:error, :not_found} -> {:error, :not_found}
      error -> error
    end
  end

  @doc """
  Get all results for an investigation.

  Returns a map of agent_id => result for all completed agents.

  ## Returns

  - `{:ok, results}` - Map of results by agent
  - `{:error, reason}` - Failed to query
  """
  @spec get_investigation_results(String.t()) :: {:ok, map()} | {:error, term()}
  def get_investigation_results(investigation_id) do
    frame = investigation_frame(investigation_id)

    case blackboard_query(frame) do
      {:ok, entries} ->
        results =
          entries
          |> Enum.filter(fn entry -> String.ends_with?(to_string(entry.key), "_result") end)
          |> Enum.map(fn entry ->
            agent_id = String.replace_suffix(to_string(entry.key), "_result", "")
            {agent_id, entry.value}
          end)
          |> Map.new()

        {:ok, results}

      error ->
        error
    end
  end

  @doc """
  Get a specific agent's result from an investigation.
  """
  @spec get_agent_result(String.t(), String.t()) :: {:ok, term()} | {:error, term()}
  def get_agent_result(investigation_id, agent_id) do
    frame = investigation_frame(investigation_id)
    key = "#{agent_id}_result"

    case blackboard_get(frame, key) do
      {:ok, %{value: entry}} -> {:ok, entry.result}
      {:ok, nil} -> {:error, :not_found}
      error -> error
    end
  end

  # ============================================================================
  # Utility Functions
  # ============================================================================

  @doc """
  Generate the frame name for an investigation.
  """
  @spec investigation_frame(String.t()) :: String.t()
  def investigation_frame(investigation_id) do
    "#{@frame_prefix}:#{investigation_id}"
  end

  @doc """
  List all active investigations.
  """
  @spec list_active_investigations() :: {:ok, [map()]}
  def list_active_investigations do
    {:ok, frames} = blackboard_list_frames()

    investigations =
      frames
      |> Enum.filter(&String.starts_with?(&1, @frame_prefix))
      |> Enum.map(fn frame ->
        investigation_id = String.replace_prefix(frame, "#{@frame_prefix}:", "")

        case get_metadata(investigation_id) do
          {:ok, metadata} -> metadata
          _ -> nil
        end
      end)
      |> Enum.reject(&is_nil/1)
      |> Enum.filter(&(&1.status in [:in_progress, :ready_for_aggregation]))

    {:ok, investigations}
  end

  @doc """
  Clean up an investigation (remove frame).
  """
  @spec cleanup_investigation(String.t()) :: :ok | {:error, term()}
  def cleanup_investigation(investigation_id) do
    frame = investigation_frame(investigation_id)
    blackboard_clear_frame(frame)
  end

  # ============================================================================
  # Private Functions
  # ============================================================================

  defp update_investigation_status(investigation_id, new_status) do
    frame = investigation_frame(investigation_id)

    blackboard_update(frame, "metadata", fn meta ->
      %{
        meta
        | status: new_status,
          updated_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      }
    end)
  end

  # Memory Safety: Whitelist of valid agent source atoms
  @valid_agent_sources [
    :isir,
    :court_cases,
    :executors,
    :commercial_register,
    :ares,
    :cuzk,
    :justice,
    :aggregator
  ]

  defp normalize_agent_id(agent_id) when is_binary(agent_id) do
    source_name = String.replace(agent_id, "_agent", "")

    # Memory Safety: Try existing atom first, then validate against whitelist
    try do
      atom = String.to_existing_atom(source_name)

      if atom in @valid_agent_sources do
        atom
      else
        # Fallback: keep as string to prevent unbounded atom creation
        source_name
      end
    rescue
      ArgumentError ->
        # Check whitelist before creating new atom
        case Enum.find(@valid_agent_sources, fn valid -> Atom.to_string(valid) == source_name end) do
          nil -> source_name
          valid_atom -> valid_atom
        end
    end
  end

  defp normalize_agent_id(agent_id) when is_atom(agent_id), do: agent_id

  # ============================================================================
  # Blackboard API Wrappers
  # ============================================================================
  # These wrappers provide a consistent interface and allow for easy testing

  defp blackboard_put(frame, key, value) do
    if blackboard_available?() do
      Prismatic.MCP.Blackboard.put(frame, key, value)
    else
      # Fallback for when blackboard is not available (testing, development)
      Logger.debug("[BlackboardPublisher] Blackboard not available, using mock")
      {:ok, %{frame: frame, key: key, value: value}}
    end
  end

  defp blackboard_get(frame, key) do
    if blackboard_available?() do
      Prismatic.MCP.Blackboard.get(frame, key)
    else
      {:error, :not_found}
    end
  end

  defp blackboard_update(frame, key, update_fn) do
    if blackboard_available?() do
      Prismatic.MCP.Blackboard.update(frame, key, update_fn)
    else
      {:ok, %{frame: frame, key: key}}
    end
  end

  defp blackboard_query(frame) do
    if blackboard_available?() do
      Prismatic.MCP.Blackboard.query(frame)
    else
      {:ok, []}
    end
  end

  defp blackboard_list_frames do
    if blackboard_available?() do
      {:ok, Prismatic.MCP.Blackboard.list_frames()}
    else
      {:ok, []}
    end
  end

  defp blackboard_clear_frame(frame) do
    if blackboard_available?() do
      case Prismatic.MCP.Blackboard.clear_frame(frame) do
        {:ok, _} -> :ok
        :ok -> :ok
        error -> error
      end
    else
      :ok
    end
  end

  defp blackboard_available? do
    case Process.whereis(Prismatic.MCP.Blackboard) do
      nil -> false
      _pid -> true
    end
  end
end
