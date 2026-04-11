defmodule Prismatic.SessionContext.MycelialCoordinator do
  @moduledoc """
  Mycelial coordination layer for SessionContext OSINT investigations.

  This module integrates SessionContext with the Mycelium network, enabling:
  - Real-time signal propagation for investigation events
  - Agent Society coordination for multi-agent investigations
  - MCP blackboard synchronization for cross-instance coordination
  - Telemetry for performance monitoring and observability

  ## Architecture

  ```
  SessionContext
       ↓
  MycelialCoordinator (coordination hub)
       ↓
       ├─→ Mycelium.Signals (event broadcasting)
       ├─→ Mycelium.AgentSociety (agent allocation)
       ├─→ MCP.Blackboard (state synchronization)
       └─→ Telemetry (observability)
  ```

  ## Signal Types

  Investigation lifecycle signals:
  - `:investigation_started` - New investigation created
  - `:investigation_progress` - Progress update (phase change, percentage)
  - `:investigation_completed` - Investigation successfully completed
  - `:investigation_failed` - Investigation failed with error

  Agent coordination signals:
  - `:agents_requested` - Request agent allocation for investigation
  - `:agents_allocated` - Agents successfully allocated
  - `:agent_result_ready` - Individual agent completed its work

  Detection signals:
  - `:artifact_collected` - New artifact added to detection state
  - `:signal_detected` - New signal detected by Detection Engine

  LLM coordination signals:
  - `:llm_request_initiated` - LLM request started
  - `:llm_provider_selected` - RouterV2 selected provider
  - `:llm_response_received` - LLM response completed
  - `:llm_learning_extracted` - Learned routing pattern identified
  - `:llm_failure` - LLM request failed (circuit breaker coordination)

  ## Usage

      # Initialize investigation coordination
      {:ok, ctx} = SessionContext.create(:email, "target@example.com")
      :ok = MycelialCoordinator.start_investigation(ctx)

      # Signal progress updates
      :ok = MycelialCoordinator.update_progress(ctx, 50, "detection_phase")

      # Request agent allocation
      {:ok, agents} = MycelialCoordinator.request_agents(ctx, [:email, :domain_intel])

      # Report agent completion
      :ok = MycelialCoordinator.agent_completed(ctx, "email-osint", result)

      # Complete investigation
      :ok = MycelialCoordinator.complete_investigation(ctx)

  ## MCP Integration

  Each investigation creates a blackboard frame for coordination:
  - Key: `investigation:<session_id>`
  - Contains: Agent assignments, intermediate results, coordination state

  ## Performance

  - Signal propagation: <100ms
  - Agent allocation: <500ms
  - Blackboard sync: <50ms
  - Total coordination overhead: <150ms per operation
  """

  require Logger
  alias Prismatic.Mycelium.{AgentSociety, Signals}
  alias Prismatic.SessionContext
  alias PrismaticBlackboard.MCP.Client, as: MCPClient

  ## Investigation Lifecycle

  @doc """
  Start investigation coordination.

  Emits `:investigation_started` signal and initializes MCP blackboard frame.
  """
  @spec start_investigation(SessionContext.t()) :: :ok | {:error, term()}
  def start_investigation(ctx) do
    # Create blackboard frame for investigation
    blackboard_key = "investigation:#{ctx.id}"

    case MCPClient.store(blackboard_key, %{
           session_id: ctx.id,
           investigation_type: ctx.investigation_type,
           identifier: ctx.identifier,
           status: :started,
           started_at:
             DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
           agents: [],
           results: []
         }) do
      {:ok, _} ->
        # Emit mycelial signal
        Signals.emit(:investigation_started, :moderate, %{
          session_id: ctx.id,
          investigation_type: ctx.investigation_type,
          identifier: ctx.identifier,
          priority: Map.get(ctx.metadata, "priority", :normal),
          tags: ctx.tags
        })

        # Emit telemetry
        emit_telemetry([:investigation, :started], %{session_id: ctx.id}, %{
          investigation_type: ctx.investigation_type,
          tags: ctx.tags
        })

        Logger.info(
          "Investigation started: #{ctx.investigation_type} investigation for #{ctx.identifier}",
          session_id: ctx.id
        )

        :ok

      {:error, reason} ->
        Logger.error("Failed to initialize investigation blackboard: #{inspect(reason)}",
          session_id: ctx.id
        )

        {:error, reason}
    end
  end

  @doc """
  Update investigation progress.

  Broadcasts progress to mycelial network and updates blackboard state.
  """
  @spec update_progress(SessionContext.t(), integer(), String.t()) :: :ok | {:error, term()}
  def update_progress(ctx, percentage, phase)
      when is_integer(percentage) and is_binary(phase) do
    blackboard_key = "investigation:#{ctx.id}"

    # Update blackboard
    case MCPClient.patch(blackboard_key, %{
           status: :running,
           progress: percentage,
           current_phase: phase,
           updated_at:
             DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
         }) do
      {:ok, _} ->
        # Emit progress signal
        Signals.emit(:investigation_progress, :subtle, %{
          session_id: ctx.id,
          progress: percentage,
          phase: phase
        })

        # Emit telemetry
        emit_telemetry(
          [:investigation, :progress],
          %{progress_percentage: percentage},
          %{
            session_id: ctx.id,
            phase: phase
          }
        )

        :ok

      {:error, reason} ->
        Logger.warning("Failed to update investigation progress: #{inspect(reason)}",
          session_id: ctx.id
        )

        {:error, reason}
    end
  end

  @doc """
  Complete investigation.

  Emits completion signal and archives blackboard state.
  """
  @spec complete_investigation(SessionContext.t()) :: :ok | {:error, term()}
  def complete_investigation(ctx) do
    blackboard_key = "investigation:#{ctx.id}"

    # Update final status
    case MCPClient.patch(blackboard_key, %{
           status: :completed,
           completed_at:
             DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second),
           duration_ms: ctx.duration_ms
         }) do
      {:ok, _} ->
        # Emit completion signal
        Signals.emit(:investigation_completed, :strong, %{
          session_id: ctx.id,
          investigation_type: ctx.investigation_type,
          duration_ms: ctx.duration_ms,
          results_count: length(Map.get(ctx.detection_state, "artifacts", []))
        })

        # Emit telemetry
        emit_telemetry(
          [:investigation, :completed],
          %{duration_ms: ctx.duration_ms || 0},
          %{
            session_id: ctx.id,
            investigation_type: ctx.investigation_type
          }
        )

        Logger.info("Investigation completed successfully",
          session_id: ctx.id,
          duration_ms: ctx.duration_ms
        )

        :ok

      {:error, reason} ->
        Logger.error("Failed to complete investigation: #{inspect(reason)}",
          session_id: ctx.id
        )

        {:error, reason}
    end
  end

  @doc """
  Fail investigation with error.

  Emits failure signal and records error in blackboard.
  """
  @spec fail_investigation(SessionContext.t(), String.t()) :: :ok | {:error, term()}
  def fail_investigation(ctx, error_message) do
    blackboard_key = "investigation:#{ctx.id}"

    # Update error status
    case MCPClient.patch(blackboard_key, %{
           status: :failed,
           error_message: error_message,
           failed_at: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
         }) do
      {:ok, _} ->
        # Emit failure signal
        Signals.emit(:investigation_failed, :critical, %{
          session_id: ctx.id,
          error_message: error_message,
          investigation_type: ctx.investigation_type
        })

        # Emit telemetry
        emit_telemetry(
          [:investigation, :failed],
          %{},
          %{
            session_id: ctx.id,
            error_message: error_message
          }
        )

        Logger.error("Investigation failed: #{error_message}", session_id: ctx.id)

        :ok

      {:error, reason} ->
        Logger.error("Failed to record investigation failure: #{inspect(reason)}",
          session_id: ctx.id
        )

        {:error, reason}
    end
  end

  ## Agent Coordination

  @doc """
  Request agent allocation for investigation.

  Queries Agent Society for available agents matching required capabilities.

  Returns list of allocated agent IDs.
  """
  @spec request_agents(SessionContext.t(), [atom()]) ::
          {:ok, [String.t()]} | {:error, term()}
  def request_agents(ctx, capabilities) when is_list(capabilities) do
    # Emit agent request signal
    Signals.emit(:agents_requested, :moderate, %{
      session_id: ctx.id,
      capabilities: capabilities,
      investigation_type: ctx.investigation_type
    })

    # Query Agent Society for matching agents
    allocated_agents =
      capabilities
      |> Enum.flat_map(fn capability ->
        case AgentSociety.agents_for_capability(capability) do
          {:ok, agents} -> agents
          {:error, _} -> []
        end
      end)
      |> Enum.uniq()

    if Enum.empty?(allocated_agents) do
      Logger.warning("No agents available for capabilities: #{inspect(capabilities)}",
        session_id: ctx.id
      )

      {:error, :no_agents_available}
    else
      # Update blackboard with agent assignments
      blackboard_key = "investigation:#{ctx.id}"

      case MCPClient.patch(blackboard_key, %{
             agents: allocated_agents,
             agent_allocation_at:
               DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
           }) do
        {:ok, _} ->
          # Emit allocation signal
          Signals.emit(:agents_allocated, :moderate, %{
            session_id: ctx.id,
            agents: allocated_agents,
            count: length(allocated_agents)
          })

          # Emit telemetry
          emit_telemetry(
            [:agents, :allocated],
            %{agent_count: length(allocated_agents)},
            %{
              session_id: ctx.id,
              capabilities: capabilities
            }
          )

          Logger.info("Allocated #{length(allocated_agents)} agents for investigation",
            session_id: ctx.id,
            agents: allocated_agents
          )

          {:ok, allocated_agents}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc """
  Report agent completion with result.

  Stores agent result in blackboard and emits signal for aggregation.
  """
  @spec agent_completed(SessionContext.t(), String.t(), map()) :: :ok | {:error, term()}
  def agent_completed(ctx, agent_id, result)
      when is_binary(agent_id) and is_map(result) do
    blackboard_key = "investigation:#{ctx.id}"

    # Append agent result
    case MCPClient.append(blackboard_key, "results", %{
           agent_id: agent_id,
           result: result,
           completed_at:
             DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
         }) do
      {:ok, _} ->
        # Emit result ready signal
        Signals.emit(:agent_result_ready, :moderate, %{
          session_id: ctx.id,
          agent_id: agent_id,
          result_size: map_size(result)
        })

        # Emit telemetry
        emit_telemetry(
          [:agent, :completed],
          %{result_size: map_size(result)},
          %{
            session_id: ctx.id,
            agent_id: agent_id
          }
        )

        Logger.debug("Agent #{agent_id} completed work", session_id: ctx.id)

        :ok

      {:error, reason} ->
        Logger.error("Failed to record agent result: #{inspect(reason)}",
          session_id: ctx.id,
          agent_id: agent_id
        )

        {:error, reason}
    end
  end

  ## Detection Integration

  @doc """
  Report artifact collection.

  Emits signal for new artifact added to detection state.
  """
  @spec artifact_collected(SessionContext.t(), map()) :: :ok
  def artifact_collected(ctx, artifact) when is_map(artifact) do
    # Emit artifact signal
    Signals.emit(:artifact_collected, :subtle, %{
      session_id: ctx.id,
      artifact_type: Map.get(artifact, :type, :unknown),
      source: Map.get(artifact, :source, :unknown)
    })

    # Emit telemetry
    emit_telemetry(
      [:detection, :artifact],
      %{artifact_count: 1},
      %{
        session_id: ctx.id,
        artifact_type: Map.get(artifact, :type, :unknown)
      }
    )

    :ok
  end

  @doc """
  Report signal detection.

  Emits signal for new detection engine signal.
  """
  @spec signal_detected(SessionContext.t(), map()) :: :ok
  def signal_detected(ctx, signal) when is_map(signal) do
    # Emit detection signal
    Signals.emit(:signal_detected, :subtle, %{
      session_id: ctx.id,
      signal_type: Map.get(signal, :type, :unknown),
      severity: Map.get(signal, :severity, :low)
    })

    # Emit telemetry
    emit_telemetry(
      [:detection, :signal],
      %{signal_count: 1},
      %{
        session_id: ctx.id,
        signal_type: Map.get(signal, :type, :unknown)
      }
    )

    :ok
  end

  @doc """
  Propagate signals to mycelial network.

  Broadcasts signal detection events and updates blackboard state.
  """
  @spec propagate_signals(SessionContext.t(), [Prismatic.Detection.Signal.t()]) ::
          :ok | {:error, term()}
  def propagate_signals(ctx, signals) when is_list(signals) do
    # Emit signal for each detection signal
    Enum.each(signals, fn signal ->
      signal_detected(ctx, Prismatic.Detection.Signal.to_map(signal))
    end)

    # Update blackboard with signals
    blackboard_key = "investigation:#{ctx.id}"

    case MCPClient.patch(blackboard_key, %{
           signals_detected: length(signals),
           latest_signal_at:
             DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
         }) do
      {:ok, _} ->
        Logger.debug("Propagated #{length(signals)} signals to mycelial network",
          session_id: ctx.id
        )

        :ok

      {:error, reason} ->
        Logger.warning("Failed to propagate signals: #{inspect(reason)}",
          session_id: ctx.id
        )

        {:error, reason}
    end
  end

  @doc """
  Append data to blackboard key.

  Appends value to specified blackboard key for investigation.
  """
  @spec append_to_blackboard(String.t(), any()) :: :ok | {:error, term()}
  def append_to_blackboard(key, value) when is_binary(key) do
    case MCPClient.append(key, "values", value) do
      {:ok, _} ->
        Logger.debug("Appended value to blackboard", key: key)
        :ok

      {:error, reason} ->
        Logger.warning("Failed to append to blackboard: #{inspect(reason)}", key: key)
        {:error, reason}
    end
  end

  @doc """
  Persist signals to blackboard with indexing for fast retrieval.

  Creates indexed signal entries in blackboard memory for:
  - Fast retrieval by category, severity, source
  - Cross-investigation correlation
  - Real-time signal querying
  - Long-term signal storage

  ## Signal Blackboard Schema

  ```
  # Primary signal storage
  osint:signals:{session_id}:{signal_id} → signal_data

  # Category index
  osint:signals:index:category:{category} → [signal_ids]

  # Severity index
  osint:signals:index:severity:{severity} → [signal_ids]

  # Source index
  osint:signals:index:source:{source} → [signal_ids]

  # Session index
  osint:signals:index:session:{session_id} → [signal_ids]
  ```

  ## Parameters

  - `ctx` - SessionContext instance
  - `signals` - List of Signal structs to persist

  ## Returns

  - `{:ok, persisted_count}` - Number of signals successfully persisted
  - `{:error, term()}` - Persistence error

  ## Examples

      signals = SessionContext.get_signals(ctx)
      {:ok, count} = MycelialCoordinator.persist_signals_to_blackboard(ctx, signals)
      # => {:ok, 15}  # 15 signals persisted with indexes

  """
  @spec persist_signals_to_blackboard(SessionContext.t(), [Prismatic.Detection.Signal.t()]) ::
          {:ok, non_neg_integer()} | {:error, term()}
  def persist_signals_to_blackboard(ctx, signals) when is_list(signals) do
    start_time = System.monotonic_time(:millisecond)

    Logger.info("[MycelialCoordinator] Persisting signals to blackboard",
      session_id: ctx.id,
      signal_count: length(signals)
    )

    # Persist each signal with indexing
    results =
      signals
      |> Enum.map(fn signal ->
        persist_single_signal_with_indexes(ctx, signal)
      end)

    # Count successes
    persisted_count =
      results
      |> Enum.count(fn
        {:ok, _} -> true
        _ -> false
      end)

    # Check for errors
    errors =
      results
      |> Enum.filter(fn
        {:error, _} -> true
        _ -> false
      end)

    if Enum.empty?(errors) do
      duration_ms = System.monotonic_time(:millisecond) - start_time

      Logger.info("[MycelialCoordinator] Signal persistence completed",
        session_id: ctx.id,
        persisted_count: persisted_count,
        duration_ms: duration_ms
      )

      emit_telemetry(
        [:signals, :persisted],
        %{
          persisted_count: persisted_count,
          duration_ms: duration_ms
        },
        %{session_id: ctx.id}
      )

      {:ok, persisted_count}
    else
      Logger.error("[MycelialCoordinator] Signal persistence had errors",
        session_id: ctx.id,
        error_count: length(errors),
        errors: Enum.map(errors, fn {:error, reason} -> reason end)
      )

      {:error, :partial_persistence}
    end
  end

  @doc """
  Retrieve signals from blackboard by session ID.

  Loads all signals for a given investigation from blackboard storage.

  ## Parameters

  - `session_id` - SessionContext ID

  ## Returns

  - `{:ok, [signal_map]}` - List of signal maps
  - `{:error, term()}` - Retrieval error

  ## Examples

      {:ok, signals} = MycelialCoordinator.retrieve_signals_from_blackboard(session_id)

  """
  @spec retrieve_signals_from_blackboard(String.t()) :: {:ok, [map()]} | {:error, term()}
  def retrieve_signals_from_blackboard(session_id) when is_binary(session_id) do
    index_key = "osint:signals:index:session:#{session_id}"

    case MCPClient.retrieve(index_key) do
      {:ok, %{"signal_ids" => signal_ids}} when is_list(signal_ids) ->
        # Retrieve each signal
        signals =
          signal_ids
          |> Enum.map(fn signal_id ->
            signal_key = "osint:signals:#{session_id}:#{signal_id}"

            case MCPClient.retrieve(signal_key) do
              {:ok, signal_data} -> {:ok, signal_data}
              {:error, reason} -> {:error, reason}
            end
          end)
          |> Enum.filter(fn
            {:ok, _} -> true
            _ -> false
          end)
          |> Enum.map(fn {:ok, signal} -> signal end)

        {:ok, signals}

      {:ok, _other} ->
        # No signals found
        {:ok, []}

      {:error, :not_found} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Query signals by category from blackboard.

  Fast retrieval of signals by category using blackboard indexes.

  ## Parameters

  - `category` - Signal category (:threat, :anomaly, :pattern, :correlation, :indicator)

  ## Returns

  - `{:ok, [signal_map]}` - List of matching signals
  - `{:error, term()}` - Query error

  """
  @spec query_signals_by_category(Prismatic.Detection.Signal.category()) ::
          {:ok, [map()]} | {:error, term()}
  def query_signals_by_category(category) when is_atom(category) do
    index_key = "osint:signals:index:category:#{category}"

    case MCPClient.retrieve(index_key) do
      {:ok, %{"signal_refs" => signal_refs}} when is_list(signal_refs) ->
        # Retrieve each signal
        signals =
          signal_refs
          |> Enum.map(fn %{"session_id" => session_id, "signal_id" => signal_id} ->
            signal_key = "osint:signals:#{session_id}:#{signal_id}"

            case MCPClient.retrieve(signal_key) do
              {:ok, signal_data} -> {:ok, signal_data}
              {:error, _} -> nil
            end
          end)
          |> Enum.filter(& &1)
          |> Enum.map(fn {:ok, signal} -> signal end)

        {:ok, signals}

      {:ok, _other} ->
        {:ok, []}

      {:error, :not_found} ->
        {:ok, []}

      {:error, reason} ->
        {:error, reason}
    end
  end

  ## Private Helpers - Signal Persistence

  @spec persist_single_signal_with_indexes(SessionContext.t(), Prismatic.Detection.Signal.t()) ::
          {:ok, String.t()} | {:error, term()}
  defp persist_single_signal_with_indexes(ctx, signal) do
    signal_map = Prismatic.Detection.Signal.to_map(signal)
    signal_key = "osint:signals:#{ctx.id}:#{signal.id}"

    # Persist signal data
    with {:ok, _} <- MCPClient.store(signal_key, signal_map),
         :ok <- update_session_index(ctx.id, signal.id),
         :ok <- update_category_index(ctx.id, signal.id, signal.category),
         :ok <- update_severity_index(ctx.id, signal.id, signal.severity),
         :ok <- update_source_index(ctx.id, signal.id, signal.source) do
      {:ok, signal.id}
    else
      {:error, reason} = error ->
        Logger.warning("[MycelialCoordinator] Failed to persist signal with indexes",
          session_id: ctx.id,
          signal_id: signal.id,
          error: inspect(reason)
        )

        error
    end
  end

  @spec update_session_index(String.t(), String.t()) :: :ok | {:error, term()}
  defp update_session_index(session_id, signal_id) do
    index_key = "osint:signals:index:session:#{session_id}"

    case MCPClient.retrieve(index_key) do
      {:ok, %{"signal_ids" => signal_ids}} when is_list(signal_ids) ->
        updated_ids = [signal_id | signal_ids] |> Enum.uniq()
        MCPClient.store(index_key, %{"signal_ids" => updated_ids})
        :ok

      {:ok, _other} ->
        MCPClient.store(index_key, %{"signal_ids" => [signal_id]})
        :ok

      {:error, :not_found} ->
        MCPClient.store(index_key, %{"signal_ids" => [signal_id]})
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec update_category_index(String.t(), String.t(), atom()) :: :ok | {:error, term()}
  defp update_category_index(session_id, signal_id, category) do
    index_key = "osint:signals:index:category:#{category}"

    signal_ref = %{"session_id" => session_id, "signal_id" => signal_id}

    case MCPClient.retrieve(index_key) do
      {:ok, %{"signal_refs" => signal_refs}} when is_list(signal_refs) ->
        updated_refs = [signal_ref | signal_refs] |> Enum.uniq()
        MCPClient.store(index_key, %{"signal_refs" => updated_refs})
        :ok

      {:ok, _other} ->
        MCPClient.store(index_key, %{"signal_refs" => [signal_ref]})
        :ok

      {:error, :not_found} ->
        MCPClient.store(index_key, %{"signal_refs" => [signal_ref]})
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec update_severity_index(String.t(), String.t(), atom()) :: :ok | {:error, term()}
  defp update_severity_index(session_id, signal_id, severity) do
    index_key = "osint:signals:index:severity:#{severity}"

    signal_ref = %{"session_id" => session_id, "signal_id" => signal_id}

    case MCPClient.retrieve(index_key) do
      {:ok, %{"signal_refs" => signal_refs}} when is_list(signal_refs) ->
        updated_refs = [signal_ref | signal_refs] |> Enum.uniq()
        MCPClient.store(index_key, %{"signal_refs" => updated_refs})
        :ok

      {:ok, _other} ->
        MCPClient.store(index_key, %{"signal_refs" => [signal_ref]})
        :ok

      {:error, :not_found} ->
        MCPClient.store(index_key, %{"signal_refs" => [signal_ref]})
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  @spec update_source_index(String.t(), String.t(), String.t()) :: :ok | {:error, term()}
  defp update_source_index(session_id, signal_id, source) do
    # Sanitize source for key usage (remove special characters)
    sanitized_source = source |> String.replace(~r/[^a-zA-Z0-9_-]/, "_")
    index_key = "osint:signals:index:source:#{sanitized_source}"

    signal_ref = %{"session_id" => session_id, "signal_id" => signal_id}

    case MCPClient.retrieve(index_key) do
      {:ok, %{"signal_refs" => signal_refs}} when is_list(signal_refs) ->
        updated_refs = [signal_ref | signal_refs] |> Enum.uniq()
        MCPClient.store(index_key, %{"signal_refs" => updated_refs})
        :ok

      {:ok, _other} ->
        MCPClient.store(index_key, %{"signal_refs" => [signal_ref]})
        :ok

      {:error, :not_found} ->
        MCPClient.store(index_key, %{"signal_refs" => [signal_ref]})
        :ok

      {:error, reason} ->
        {:error, reason}
    end
  end

  @doc """
  Subscribe to signal updates for investigation.

  Registers the calling process to receive signal updates via Phoenix.PubSub.
  """
  @spec subscribe_to_signals(String.t()) :: :ok | {:error, term()}
  def subscribe_to_signals(session_id) when is_binary(session_id) do
    topic = "investigation:signals:#{session_id}"

    Phoenix.PubSub.subscribe(Prismatic.PubSub, topic)
  end

  @doc """
  Unsubscribe from signal updates for investigation.

  Unregisters the calling process from signal updates.
  """
  @spec unsubscribe_from_signals(String.t()) :: :ok
  def unsubscribe_from_signals(session_id) when is_binary(session_id) do
    topic = "investigation:signals:#{session_id}"

    Phoenix.PubSub.unsubscribe(Prismatic.PubSub, topic)
  end

  ## LLM Coordination

  @doc """
  Propagate LLM request initiation to mycelial network.

  Broadcasts request start event for network-wide load tracking and monitoring.

  ## Parameters
  - `request_metadata` - Request metadata map with keys:
    - `:request_id` - Unique request identifier (required)
    - `:task_id` - Optional task identifier for hysteresis tracking
    - `:complexity` - Request complexity (`:simple` | `:moderate` | `:complex`)
    - `:estimated_tokens` - Estimated token count
    - `:strategy` - Routing strategy
    - `:required_capabilities` - List of required capabilities
    - `:timestamp` - Request timestamp

  ## Returns
  - `:ok` - Event successfully propagated

  ## Examples

      MycelialCoordinator.propagate_llm_request(%{
        request_id: "req-123",
        complexity: :moderate,
        estimated_tokens: 1500,
        strategy: :cost_optimized,
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      })
      # => :ok
  """
  @spec propagate_llm_request(map()) :: :ok
  def propagate_llm_request(request_metadata) when is_map(request_metadata) do
    Signals.emit(:llm_request_initiated, :subtle, request_metadata)

    emit_telemetry(
      [:llm, :request, :initiated],
      %{estimated_tokens: Map.get(request_metadata, :estimated_tokens, 0)},
      %{
        request_id: Map.get(request_metadata, :request_id),
        complexity: Map.get(request_metadata, :complexity)
      }
    )

    :ok
  end

  @doc """
  Propagate LLM provider selection decision to mycelial network.

  Broadcasts routing decision for learning propagation and optimization.

  ## Parameters
  - `selection_metadata` - Provider selection metadata with keys:
    - `:request_id` - Request identifier
    - `:task_id` - Optional task identifier
    - `:provider` - Selected provider atom
    - `:strategy` - Routing strategy used
    - `:selection_reason` - Reason for selection (`:handoff_executed`, `:sticky_lease`, etc.)
    - `:previous_provider` - Previous provider if handoff occurred
    - `:affinity_score` - Provider affinity score
    - `:estimated_cost` - Estimated request cost
    - `:timestamp` - Selection timestamp

  ## Returns
  - `:ok` - Event successfully propagated

  ## Examples

      MycelialCoordinator.propagate_llm_selection(%{
        request_id: "req-123",
        provider: :anthropic,
        strategy: :cost_optimized,
        selection_reason: :handoff_executed,
        affinity_score: 0.85,
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      })
      # => :ok
  """
  @spec propagate_llm_selection(map()) :: :ok
  def propagate_llm_selection(selection_metadata) when is_map(selection_metadata) do
    Signals.emit(:llm_provider_selected, :moderate, selection_metadata)

    emit_telemetry(
      [:llm, :provider, :selected],
      %{count: 1},
      %{
        provider: Map.get(selection_metadata, :provider),
        strategy: Map.get(selection_metadata, :strategy),
        reason: Map.get(selection_metadata, :selection_reason)
      }
    )

    :ok
  end

  @doc """
  Propagate LLM response completion to mycelial network.

  Broadcasts performance metrics for aggregate analysis and optimization.

  ## Parameters
  - `response_metadata` - Response metadata with keys:
    - `:request_id` - Request identifier
    - `:task_id` - Optional task identifier
    - `:provider` - Provider atom
    - `:success` - Boolean indicating success/failure
    - `:performance` - Performance metrics map:
      - `:latency_ms` - Request latency in milliseconds
      - `:tokens_input` - Input token count
      - `:tokens_output` - Output token count
      - `:actual_cost` - Actual cost in USD
      - `:throughput_tokens_per_sec` - Throughput rate
    - `:quality` - Optional quality metrics
    - `:timestamp` - Response timestamp

  ## Returns
  - `:ok` - Event successfully propagated

  ## Examples

      MycelialCoordinator.propagate_llm_response(%{
        request_id: "req-123",
        provider: :anthropic,
        success: true,
        performance: %{
          latency_ms: 1234,
          tokens_input: 1500,
          tokens_output: 800,
          actual_cost: 0.023
        },
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      })
      # => :ok
  """
  @spec propagate_llm_response(map()) :: :ok
  def propagate_llm_response(response_metadata) when is_map(response_metadata) do
    priority = if Map.get(response_metadata, :success, false), do: :moderate, else: :strong

    Signals.emit(:llm_response_received, priority, response_metadata)

    emit_telemetry(
      [:llm, :response, :received],
      %{
        latency_ms: get_in(response_metadata, [:performance, :latency_ms]) || 0,
        tokens_total:
          (get_in(response_metadata, [:performance, :tokens_input]) || 0) +
            (get_in(response_metadata, [:performance, :tokens_output]) || 0)
      },
      %{
        request_id: Map.get(response_metadata, :request_id),
        provider: Map.get(response_metadata, :provider),
        success: Map.get(response_metadata, :success, false)
      }
    )

    :ok
  end

  @doc """
  Propagate learned LLM routing pattern to mycelial network.

  Broadcasts learned optimization patterns for network-wide intelligence.

  ## Parameters
  - `learning_metadata` - Learned pattern metadata with keys:
    - `:pattern_type` - Type of pattern learned
    - `:learning` - Learning data map:
      - `:complexity` - Request complexity level
      - `:optimal_provider` - Identified optimal provider
      - `:confidence` - Confidence score (0.0-1.0)
      - `:sample_size` - Number of samples analyzed
      - `:avg_latency_ms` - Average latency
      - `:avg_cost` - Average cost
      - `:success_rate` - Success rate (0.0-1.0)
    - `:timestamp` - Learning timestamp

  ## Returns
  - `:ok` - Event successfully propagated

  ## Examples

      MycelialCoordinator.propagate_llm_learning(%{
        pattern_type: :optimal_provider_for_complexity,
        learning: %{
          complexity: :moderate,
          optimal_provider: :anthropic,
          confidence: 0.92,
          sample_size: 150
        },
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      })
      # => :ok
  """
  @spec propagate_llm_learning(map()) :: :ok
  def propagate_llm_learning(learning_metadata) when is_map(learning_metadata) do
    Signals.emit(:llm_learning_extracted, :moderate, learning_metadata)

    emit_telemetry(
      [:llm, :learning, :extracted],
      %{confidence: get_in(learning_metadata, [:learning, :confidence]) || 0.0},
      %{
        pattern_type: Map.get(learning_metadata, :pattern_type),
        sample_size: get_in(learning_metadata, [:learning, :sample_size]) || 0
      }
    )

    :ok
  end

  @doc """
  Propagate LLM failure to mycelial network for rapid circuit breaker coordination.

  Broadcasts critical failure events for network-wide circuit breaker synchronization.

  ## Parameters
  - `failure_metadata` - Failure metadata with keys:
    - `:request_id` - Request identifier (may be nil)
    - `:task_id` - Optional task identifier
    - `:provider` - Provider atom that failed
    - `:error_type` - Error type (`:circuit_breaker_open`, `:timeout`, `:api_error`, `:rate_limit`)
    - `:error_message` - Human-readable error message
    - `:failure_count` - Number of consecutive failures
    - `:latency_ms` - Request latency (including timeout duration)
    - `:circuit_breaker_status` - Circuit breaker status (`:open`, `:half_open`, `:closed`)
    - `:timestamp` - Failure timestamp

  ## Returns
  - `:ok` - Event successfully propagated

  ## Examples

      MycelialCoordinator.propagate_llm_failure(%{
        request_id: "req-123",
        provider: :openai,
        error_type: :circuit_breaker_open,
        error_message: "Circuit breaker open after 5 consecutive failures",
        failure_count: 5,
        circuit_breaker_status: :open,
        timestamp: DateTime.truncate(DateTime.utc_now() |> DateTime.truncate(:second), :second)
      })
      # => :ok
  """
  @spec propagate_llm_failure(map()) :: :ok
  def propagate_llm_failure(failure_metadata) when is_map(failure_metadata) do
    Signals.emit(:llm_failure, :critical, failure_metadata)

    emit_telemetry(
      [:llm, :failure],
      %{failure_count: Map.get(failure_metadata, :failure_count, 1)},
      %{
        request_id: Map.get(failure_metadata, :request_id),
        provider: Map.get(failure_metadata, :provider),
        error_type: Map.get(failure_metadata, :error_type)
      }
    )

    Logger.error(
      "[MycelialCoordinator] LLM failure propagated",
      provider: Map.get(failure_metadata, :provider),
      error_type: Map.get(failure_metadata, :error_type),
      failure_count: Map.get(failure_metadata, :failure_count, 1)
    )

    :ok
  end

  ## MCP Blackboard Operations

  @doc """
  Get investigation state from blackboard.

  Returns current coordination state including agents and results.
  """
  @spec get_blackboard_state(SessionContext.t()) :: {:ok, map()} | {:error, term()}
  def get_blackboard_state(ctx) do
    blackboard_key = "investigation:#{ctx.id}"
    MCPClient.retrieve(blackboard_key)
  end

  @doc """
  Clear investigation blackboard (cleanup after completion).
  """
  @spec clear_blackboard(SessionContext.t()) :: :ok | {:error, term()}
  def clear_blackboard(ctx) do
    blackboard_key = "investigation:#{ctx.id}"

    case MCPClient.delete(blackboard_key) do
      {:ok, _} ->
        Logger.debug("Cleared investigation blackboard", session_id: ctx.id)
        :ok

      {:error, reason} ->
        Logger.warning("Failed to clear investigation blackboard: #{inspect(reason)}",
          session_id: ctx.id
        )

        {:error, reason}
    end
  end

  ## Telemetry

  @spec emit_telemetry([atom()], map(), map()) :: :ok
  defp emit_telemetry(event_name, measurements, metadata) do
    :telemetry.execute(
      [:prismatic, :session_context] ++ event_name,
      measurements,
      metadata
    )

    :ok
  end
end
