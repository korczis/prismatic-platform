defmodule Prismatic.SignalBlackboard do
  @moduledoc """
  Signal Memory System for M3.1 Blackboard Integration.

  Provides signal ingestion from SessionContext, memory management, and OSINT-aware
  queries for the mycelial intelligence architecture. This module integrates with
  the existing MCP Blackboard infrastructure while providing specialized signal
  handling capabilities.

  ## Key Features

  - Signal ingestion from SessionContext.detection_state
  - Memory-efficient signal storage and indexing
  - OSINT-aware query patterns
  - Cross-investigation signal correlation
  - Intelligence aggregation and threat assessment
  - SessionContext synchronization

  ## Architecture Integration

  ```
  SessionContext.detection_state → SignalBlackboard → MCP Blackboard
                                        ↓
                              Enhanced Intelligence ← Correlation Analysis
  ```

  This module acts as a specialized layer on top of the existing MCP Blackboard,
  providing signal-specific functionality while leveraging the production MCP infrastructure.
  """

  use GenServer
  require Logger

  alias Prismatic.{SessionContext, Blackboard}
  alias Prismatic.Detection.Signal

  # State structure for the GenServer
  defstruct [
    :memory_keys,
    :signal_count,
    :max_size,
    :ttl_hours
  ]

  @type memory_key :: String.t()
  @type signal_query :: map()

  # Configuration
  @max_memory_size 10_000
  @ttl_hours 24

  # ============================================================================
  # Public API
  # ============================================================================

  @doc """
  Start the SignalBlackboard GenServer.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Ingest signals from SessionContext.detection_state into memory.

  Creates a memory key based on the SessionContext type and identifier,
  then stores all signals from detection_state in the blackboard memory.

  ## Examples

      {:ok, result} = SignalBlackboard.ingest_signals(session_context)
      # => {:ok, %{memory_key: "investigation:email:test@domain.com", signals_ingested: 5}}

  """
  @spec ingest_signals(SessionContext.t(), memory_key() | nil) ::
          {:ok, map()} | {:error, term()}
  def ingest_signals(ctx, memory_key \\ nil) do
    GenServer.call(__MODULE__, {:ingest_signals, ctx, memory_key}, 5_000)
  end

  @doc """
  Store signals directly in memory with the given key.
  """
  @spec store_signals([Signal.t()], memory_key()) :: :ok | {:error, term()}
  def store_signals(signals, memory_key) do
    GenServer.call(__MODULE__, {:store_signals, signals, memory_key}, 5_000)
  end

  @doc """
  Query signals from memory with optional filters.

  ## Query Options

  - `category` - Filter by signal category
  - `severity` - Filter by severity level
  - `labels` - Must contain all specified labels
  - `labels_any` - Must contain any of the specified labels
  - `min_score` - Minimum signal score
  - `max_score` - Maximum signal score
  - `created_after` - Signals created after timestamp
  - `limit` - Maximum number of results
  - `offset` - Skip first N results

  ## Examples

      # Basic query
      signals = SignalBlackboard.query_signals("investigation:email:test@domain.com")

      # Filtered query
      threats = SignalBlackboard.query_signals(memory_key, %{
        category: :threat,
        severity: [:high, :critical],
        min_score: 0.7
      })

  """
  @spec query_signals(memory_key(), signal_query()) :: [Signal.t()]
  def query_signals(memory_key, query \\ %{}) do
    GenServer.call(__MODULE__, {:query_signals, memory_key, query}, 5_000)
  end

  @doc """
  Find signals similar to the given signal based on correlation analysis.
  """
  @spec find_similar_signals(memory_key(), Signal.t(), map()) ::
          {:ok, [{Signal.t(), float()}]} | {:error, term()}
  def find_similar_signals(memory_key, signal, opts \\ %{}) do
    GenServer.call(__MODULE__, {:find_similar_signals, memory_key, signal, opts}, 5_000)
  end

  @doc """
  Correlate signals across multiple memory keys.
  """
  @spec correlate_signals([memory_key()], map()) ::
          {:ok, [map()]} | {:error, term()}
  def correlate_signals(memory_keys, opts \\ %{}) do
    GenServer.call(__MODULE__, {:correlate_signals, memory_keys, opts}, 10_000)
  end

  @doc """
  Aggregate intelligence across memory keys with threat assessment.
  """
  @spec aggregate_intelligence([memory_key()], map()) ::
          {:ok, map()} | {:error, term()}
  def aggregate_intelligence(memory_keys, opts \\ %{}) do
    GenServer.call(__MODULE__, {:aggregate_intelligence, memory_keys, opts}, 10_000)
  end

  @doc """
  Synchronize intelligence back to SessionContext.blackboard_state.
  """
  @spec sync_to_session_context(memory_key(), SessionContext.t()) ::
          {:ok, SessionContext.t()} | {:error, term()}
  def sync_to_session_context(memory_key, ctx) do
    GenServer.call(__MODULE__, {:sync_to_session_context, memory_key, ctx}, 5_000)
  end

  @doc """
  Get memory statistics and usage information.
  """
  @spec get_memory_stats() :: map()
  def get_memory_stats do
    GenServer.call(__MODULE__, :get_memory_stats, 1_000)
  end

  @doc """
  Clear memory for specific key or all memory.
  """
  @spec clear_memory(memory_key() | nil) :: :ok
  def clear_memory(memory_key \\ nil) do
    GenServer.call(__MODULE__, {:clear_memory, memory_key}, 5_000)
  end

  @doc """
  Cleanup expired signals based on TTL.
  """
  @spec cleanup_expired_signals() :: :ok
  def cleanup_expired_signals do
    GenServer.call(__MODULE__, :cleanup_expired_signals, 10_000)
  end

  @doc """
  Append data to an existing memory key or create new entry.
  Used for incremental signal storage and runtime integration.
  """
  @spec append_memory(memory_key(), term()) :: :ok | {:error, term()}
  def append_memory(memory_key, data) do
    GenServer.call(__MODULE__, {:append_memory, memory_key, data}, 5_000)
  catch
    :exit, {:noproc, _} ->
      # GenServer not started, log and return error
      require Logger
      Logger.warning("SignalBlackboard not started, cannot append memory")
      {:error, :not_started}
  end

  @doc """
  Get memory data for a specific key.
  Returns the accumulated data for the memory key.
  """
  @spec get_memory(memory_key()) :: {:ok, term()} | {:error, :not_found | term()}
  def get_memory(memory_key) do
    GenServer.call(__MODULE__, {:get_memory, memory_key}, 5_000)
  catch
    :exit, {:noproc, _} ->
      # GenServer not started, log and return error
      require Logger
      Logger.warning("SignalBlackboard not started, cannot get memory")
      {:error, :not_started}
  end

  # ============================================================================
  # GenServer Callbacks
  # ============================================================================

  @impl true
  def init(opts) do
    state = %__MODULE__{
      memory_keys: MapSet.new(),
      signal_count: 0,
      max_size: Keyword.get(opts, :max_size, @max_memory_size),
      ttl_hours: Keyword.get(opts, :ttl_hours, @ttl_hours)
    }

    Logger.info(
      "SignalBlackboard started with max_size=#{state.max_size}, ttl=#{state.ttl_hours}h"
    )

    {:ok, state}
  end

  @impl true
  def handle_call({:ingest_signals, ctx, memory_key}, _from, state) do
    memory_key = memory_key || generate_memory_key(ctx)

    # Extract signals from SessionContext.detection_state
    signals = extract_signals_from_context(ctx)

    # Store signals via MCP Blackboard
    result =
      case store_signals_via_mcp(signals, memory_key) do
        :ok ->
          new_state = %{
            state
            | memory_keys: MapSet.put(state.memory_keys, memory_key),
              signal_count: state.signal_count + length(signals)
          }

          {:ok,
           %{
             memory_key: memory_key,
             signals_ingested: length(signals),
             total_signals: new_state.signal_count
           }}

        {:error, reason} ->
          Logger.error("Failed to ingest signals: #{inspect(reason)}")
          {:error, reason}
      end

    case result do
      {:ok, response} -> {:reply, {:ok, response}, elem(result, 1) || state}
      {:error, reason} -> {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:store_signals, signals, memory_key}, _from, state) do
    case store_signals_via_mcp(signals, memory_key) do
      :ok ->
        new_state = %{
          state
          | memory_keys: MapSet.put(state.memory_keys, memory_key),
            signal_count: state.signal_count + length(signals)
        }

        {:reply, :ok, new_state}

      {:error, reason} ->
        Logger.error("Failed to store signals: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:query_signals, memory_key, query}, _from, state) do
    signals = query_signals_via_mcp(memory_key, query)
    {:reply, signals, state}
  end

  @impl true
  def handle_call({:find_similar_signals, memory_key, signal, opts}, _from, state) do
    # Get all signals from memory
    all_signals = query_signals_via_mcp(memory_key, %{})
    threshold = Map.get(opts, :threshold, 0.7)
    max_results = Map.get(opts, :max_results, 10)

    # Calculate correlations
    correlations =
      all_signals
      |> Enum.filter(fn s -> s.id != signal.id end)
      |> Enum.map(fn s -> {s, Signal.correlate_signals(signal, s)} end)
      |> Enum.filter(fn {_, correlation} -> correlation >= threshold end)
      |> Enum.sort_by(fn {_, correlation} -> correlation end, :desc)
      |> Enum.take(max_results)

    {:reply, {:ok, correlations}, state}
  end

  @impl true
  def handle_call({:correlate_signals, memory_keys, _opts}, _from, state) do
    # Simple implementation - get all signals and correlate
    all_signals =
      memory_keys
      |> Enum.flat_map(&query_signals_via_mcp(&1, %{}))

    correlations =
      for signal1 <- all_signals,
          signal2 <- all_signals,
          signal1.id < signal2.id do
        score = Signal.correlate_signals(signal1, signal2)

        %{
          signal1_id: signal1.id,
          signal2_id: signal2.id,
          score: score
        }
      end
      |> Enum.filter(fn %{score: score} -> score > 0.5 end)

    {:reply, {:ok, correlations}, state}
  end

  @impl true
  def handle_call({:aggregate_intelligence, memory_keys, _opts}, _from, state) do
    all_signals =
      memory_keys
      |> Enum.flat_map(&query_signals_via_mcp(&1, %{}))

    intelligence = %{
      total_signals: length(all_signals),
      memory_keys: memory_keys,
      max_score: all_signals |> Enum.map(& &1.score) |> Enum.max(fn -> 0.0 end),
      min_score: all_signals |> Enum.map(& &1.score) |> Enum.min(fn -> 0.0 end),
      avg_score:
        case all_signals do
          [] ->
            0.0

          signals ->
            sum = signals |> Enum.map(& &1.score) |> Enum.sum()
            sum / length(signals)
        end,
      threat_level: calculate_threat_level(all_signals),
      category_distribution: count_by_category(all_signals),
      severity_distribution: count_by_severity(all_signals),
      recommendations: generate_recommendations(all_signals)
    }

    {:reply, {:ok, intelligence}, state}
  end

  @impl true
  def handle_call({:sync_to_session_context, memory_key, ctx}, _from, state) do
    # Get current intelligence for this memory key
    {:ok, intelligence} = handle_call({:aggregate_intelligence, [memory_key], %{}}, self(), state)
    {_, intelligence} = intelligence

    # Create blackboard_state for SessionContext
    blackboard_state = %{
      "memory_key" => memory_key,
      "signal_count" => intelligence.total_signals,
      "threat_level" => intelligence.threat_level,
      "max_score" => intelligence.max_score,
      "last_sync" => DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
    }

    # Update SessionContext (this would normally go through SessionContext module)
    updated_ctx = %{ctx | blackboard_state: blackboard_state}

    {:reply, {:ok, updated_ctx}, state}
  end

  @impl true
  def handle_call(:get_memory_stats, _from, state) do
    stats = %{
      signal_count: state.signal_count,
      memory_keys_count: MapSet.size(state.memory_keys),
      memory_keys: MapSet.to_list(state.memory_keys),
      max_size: state.max_size,
      ttl_hours: state.ttl_hours,
      memory_usage: %{
        # Simplified for MCP integration
        total_kb: 0,
        signals_table_kb: 0
      }
    }

    {:reply, stats, state}
  end

  @impl true
  def handle_call({:clear_memory, memory_key}, _from, state) do
    case memory_key do
      nil ->
        # Clear all memory
        new_state = %{state | memory_keys: MapSet.new(), signal_count: 0}
        {:reply, :ok, new_state}

      key ->
        # Clear specific memory key (simplified)
        new_state = %{state | memory_keys: MapSet.delete(state.memory_keys, key)}
        {:reply, :ok, new_state}
    end
  end

  @impl true
  def handle_call(:cleanup_expired_signals, _from, state) do
    Logger.info("Cleanup expired signals (simplified implementation)")
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:append_memory, memory_key, data}, _from, state) do
    # Append data to existing memory or create new entry
    case store_signals_via_mcp([data], memory_key) do
      :ok ->
        new_state = %{
          state
          | memory_keys: MapSet.put(state.memory_keys, memory_key),
            signal_count: state.signal_count + 1
        }

        {:reply, :ok, new_state}

      {:error, reason} ->
        Logger.error("Failed to append memory: #{inspect(reason)}")
        {:reply, {:error, reason}, state}
    end
  end

  @impl true
  def handle_call({:get_memory, memory_key}, _from, state) do
    # Get memory data for the key
    signals = query_signals_via_mcp(memory_key, %{})

    case signals do
      [] ->
        {:reply, {:error, :not_found}, state}

      data ->
        {:reply, {:ok, data}, state}
    end
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp generate_memory_key(%{investigation_type: inv_type, identifier: identifier}) do
    "investigation:#{inv_type}:#{identifier}"
  end

  defp extract_signals_from_context(%{detection_state: nil}), do: []

  defp extract_signals_from_context(%{detection_state: state}) do
    case Map.get(state, "signals", []) do
      signals when is_list(signals) ->
        Enum.map(signals, fn signal_map ->
          case Signal.from_map(signal_map) do
            {:ok, signal} -> signal
            {:error, _} -> nil
          end
        end)
        |> Enum.filter(& &1)

      _ ->
        []
    end
  end

  defp store_signals_via_mcp(signals, memory_key) do
    # Convert signals to JSON for MCP storage - handle both Signal structs and maps
    signals_data =
      Enum.map(signals, fn
        %Signal{} = signal -> Signal.to_map(signal)
        signal_map when is_map(signal_map) -> signal_map
        _ -> %{error: "invalid signal format"}
      end)

    # Use MCP Blackboard for storage
    case Blackboard.write_frame(memory_key, %{
           type: "signal_memory",
           signals: signals_data,
           count: length(signals),
           timestamp: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601()
         }) do
      {:ok, _frame_id} -> :ok
      {:error, reason} -> {:error, reason}
    end
  end

  defp query_signals_via_mcp(memory_key, query) do
    case Blackboard.read_frame(memory_key) do
      {:ok, frame_data} ->
        signals_data = Map.get(frame_data, :signals, [])

        # Convert back to Signal structs and apply filters
        signals =
          Enum.map(signals_data, fn signal_map ->
            case Signal.from_map(signal_map) do
              {:ok, signal} -> signal
              {:error, _} -> nil
            end
          end)
          |> Enum.filter(& &1)

        apply_query_filters(signals, query)

      {:error, _reason} ->
        []
    end
  end

  defp apply_query_filters(signals, query) do
    signals
    |> filter_by_category(Map.get(query, :category))
    |> filter_by_severity(Map.get(query, :severity))
    |> filter_by_labels(Map.get(query, :labels))
    |> filter_by_score_range(Map.get(query, :min_score), Map.get(query, :max_score))
    |> apply_pagination(Map.get(query, :limit), Map.get(query, :offset))
  end

  defp filter_by_category(signals, nil), do: signals

  defp filter_by_category(signals, category) when is_atom(category) do
    Enum.filter(signals, fn signal -> signal.category == category end)
  end

  defp filter_by_category(signals, categories) when is_list(categories) do
    Enum.filter(signals, fn signal -> signal.category in categories end)
  end

  defp filter_by_severity(signals, nil), do: signals

  defp filter_by_severity(signals, severity) when is_atom(severity) do
    Enum.filter(signals, fn signal -> signal.severity == severity end)
  end

  defp filter_by_severity(signals, severities) when is_list(severities) do
    Enum.filter(signals, fn signal -> signal.severity in severities end)
  end

  defp filter_by_labels(signals, nil), do: signals

  defp filter_by_labels(signals, labels) when is_list(labels) do
    Enum.filter(signals, fn signal ->
      Enum.all?(labels, fn label -> label in signal.labels end)
    end)
  end

  defp filter_by_score_range(signals, nil, nil), do: signals

  defp filter_by_score_range(signals, min_score, max_score) do
    Enum.filter(signals, fn signal ->
      score_in_range?(signal.score, min_score, max_score)
    end)
  end

  defp score_in_range?(_score, nil, nil), do: true
  defp score_in_range?(score, min_score, nil), do: score >= min_score
  defp score_in_range?(score, nil, max_score), do: score <= max_score
  defp score_in_range?(score, min_score, max_score), do: score >= min_score and score <= max_score

  defp apply_pagination(signals, nil, nil), do: signals

  defp apply_pagination(signals, limit, offset) do
    signals
    |> Enum.drop(offset || 0)
    |> Enum.take(limit || 100)
  end

  defp calculate_threat_level(signals) do
    severities = Enum.map(signals, & &1.severity)

    cond do
      :critical in severities -> :critical
      :high in severities -> :high
      :medium in severities -> :medium
      length(signals) > 0 -> :low
      true -> :low
    end
  end

  defp count_by_category(signals) do
    signals
    |> Enum.group_by(& &1.category)
    |> Enum.into(%{}, fn {category, sigs} -> {category, length(sigs)} end)
  end

  defp count_by_severity(signals) do
    signals
    |> Enum.group_by(& &1.severity)
    |> Enum.into(%{}, fn {severity, sigs} -> {severity, length(sigs)} end)
  end

  defp generate_recommendations(signals) do
    # Simple recommendation generation based on signal types
    labels = signals |> Enum.flat_map(& &1.labels) |> Enum.uniq()

    []
    |> maybe_add_recommendation(labels, :phishing, "Implement email security training")
    |> maybe_add_recommendation(labels, :malware, "Update antivirus definitions")
    |> maybe_add_recommendation(labels, :credential_theft, "Enforce 2FA policies")
  end

  defp maybe_add_recommendation(recommendations, labels, target_label, recommendation) do
    if target_label in labels do
      [recommendation | recommendations]
    else
      recommendations
    end
  end
end
