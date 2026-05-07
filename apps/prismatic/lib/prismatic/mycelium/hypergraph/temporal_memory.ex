defmodule Prismatic.Mycelium.Hypergraph.TemporalMemory do
  @moduledoc """
  Temporal Pattern Memory System for Hypergraph Intelligence

  This module implements a sophisticated temporal memory system that tracks
  event sequences, detects temporal patterns, and enables time-based
  pattern prediction in the hypergraph network.

  ## Architecture

  ```
  +------------------------------------------------------------------+
  |                    TEMPORAL MEMORY SYSTEM                         |
  +------------------------------------------------------------------+
  |                                                                   |
  |  +-------------------+    +-------------------+                   |
  |  | Event Buffer      |    | Sequence Detector |                   |
  |  | (Ring Buffer)     |    | (Pattern Mining)  |                   |
  |  +--------+----------+    +--------+----------+                   |
  |           |                        |                              |
  |           v                        v                              |
  |  +-------------------------------------------+                    |
  |  |          Temporal Index                   |                    |
  |  |   (Time-Based, Type-Based, Entity-Based)  |                    |
  |  +---------------------+---------------------+                    |
  |                        |                                          |
  |            +-----------+-----------+                              |
  |            v                       v                              |
  |  +-------------------+    +-------------------+                   |
  |  | Pattern Cache     |    | Prediction Engine |                   |
  |  | (Frequent Seqs)   |    | (Next Event)      |                   |
  |  +-------------------+    +-------------------+                   |
  +------------------------------------------------------------------+
  ```

  ## Capabilities

  1. **Event Recording** - Capture events with temporal context
  2. **Sequence Detection** - Find recurring event sequences
  3. **Temporal Patterns** - Identify time-based patterns (bursts, cycles)
  4. **Predictive Analytics** - Forecast likely next events
  5. **Decay Management** - Automatic aging of old patterns

  ## Usage

  ```elixir
  # Start temporal memory
  {:ok, _pid} = TemporalMemory.start_link()

  # Record events
  TemporalMemory.record(:agent_activation, %{agent: "osint-commander"})
  TemporalMemory.record(:pattern_detected, %{pattern: "email_breach"})

  # Find sequences
  {:ok, sequences} = TemporalMemory.find_sequences(min_occurrences: 3)

  # Predict next event
  {:ok, prediction} = TemporalMemory.predict_next([:agent_activation, :data_fetch])
  ```
  """

  use GenServer
  require Logger

  # Configuration
  @buffer_size 50_000
  @sequence_min_length 2
  @sequence_max_length 10
  @pattern_decay_hours 72
  @prediction_confidence_threshold 0.3

  defstruct [
    :memory_id,
    :started_at,
    :config,
    :event_buffer,
    :sequence_cache,
    :temporal_index,
    :metrics
  ]

  @type event :: %{
          id: String.t(),
          type: atom(),
          data: map(),
          timestamp: DateTime.t(),
          context: map()
        }

  @type sequence :: %{
          events: [atom()],
          occurrences: non_neg_integer(),
          avg_interval_ms: float(),
          confidence: float(),
          last_seen: DateTime.t()
        }

  @type prediction :: %{
          next_event: atom(),
          probability: float(),
          expected_in_ms: non_neg_integer(),
          based_on_sequence: [atom()]
        }

  # ============================================================================
  # Client API
  # ============================================================================

  @doc """
  Start the Temporal Memory system.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Record an event with temporal context.

  ## Parameters

  - `event_type` - Type of event (atom)
  - `data` - Event data map
  - `opts` - Options including :context

  ## Returns

  - `{:ok, event_id}` - Event recorded
  """
  @spec record(atom(), map(), keyword()) :: {:ok, String.t()}
  def record(event_type, data \\ %{}, opts \\ []) do
    GenServer.call(__MODULE__, {:record, event_type, data, opts}, 5_000)
  end

  @doc """
  Find recurring event sequences.

  ## Parameters

  - `opts` - Options including :min_occurrences, :min_length, :max_length

  ## Returns

  - `{:ok, [sequence]}` - Detected sequences
  """
  @spec find_sequences(keyword()) :: {:ok, [sequence()]} | {:error, term()}
  def find_sequences(opts \\ []) do
    GenServer.call(__MODULE__, {:find_sequences, opts}, 60_000)
  end

  @doc """
  Predict the next likely event given a prefix sequence.

  ## Parameters

  - `prefix` - List of preceding event types
  - `opts` - Options including :min_confidence

  ## Returns

  - `{:ok, prediction}` - Predicted next event
  - `{:error, :insufficient_data}` - Not enough data for prediction
  """
  @spec predict_next([atom()], keyword()) :: {:ok, prediction()} | {:error, term()}
  def predict_next(prefix, opts \\ []) do
    GenServer.call(__MODULE__, {:predict_next, prefix, opts}, 5_000)
  end

  @doc """
  Find temporal patterns (bursts, cycles, trends).

  ## Parameters

  - `opts` - Options including :pattern_types, :window_hours

  ## Returns

  - `{:ok, [pattern]}` - Detected temporal patterns
  """
  @spec find_temporal_patterns(keyword()) :: {:ok, list()} | {:error, term()}
  def find_temporal_patterns(opts \\ []) do
    GenServer.call(__MODULE__, {:find_temporal_patterns, opts}, 30_000)
  end

  @doc """
  Get events within a time window.

  ## Parameters

  - `window_hours` - Hours to look back
  - `opts` - Options including :event_types

  ## Returns

  - `{:ok, [event]}` - Events in window
  """
  @spec get_events_in_window(pos_integer(), keyword()) :: {:ok, [event()]}
  def get_events_in_window(window_hours, opts \\ []) do
    GenServer.call(__MODULE__, {:get_events_in_window, window_hours, opts}, 5_000)
  end

  @doc """
  Get memory statistics.
  """
  @spec get_stats() :: {:ok, map()}
  def get_stats do
    GenServer.call(__MODULE__, :get_stats, 5_000)
  end

  @doc """
  Clear old events beyond retention window.
  """
  @spec cleanup(pos_integer()) :: {:ok, non_neg_integer()}
  def cleanup(retention_hours \\ 72) do
    GenServer.call(__MODULE__, {:cleanup, retention_hours}, 5_000)
  end

  @doc """
  Get sequence by prefix.
  """
  @spec get_sequence([atom()]) :: {:ok, sequence() | nil}
  def get_sequence(prefix) do
    GenServer.call(__MODULE__, {:get_sequence, prefix}, 5_000)
  end

  # ============================================================================
  # GenServer Implementation
  # ============================================================================

  @impl true
  def init(opts) do
    memory_id = "temporal-memory-#{:rand.uniform(100_000)}"

    state = %__MODULE__{
      memory_id: memory_id,
      started_at: DateTime.utc_now() |> DateTime.truncate(:second),
      config: %{
        buffer_size: Keyword.get(opts, :buffer_size, @buffer_size),
        min_sequence_length: Keyword.get(opts, :min_sequence_length, @sequence_min_length),
        max_sequence_length: Keyword.get(opts, :max_sequence_length, @sequence_max_length),
        decay_hours: Keyword.get(opts, :decay_hours, @pattern_decay_hours),
        prediction_threshold:
          Keyword.get(opts, :prediction_threshold, @prediction_confidence_threshold)
      },
      event_buffer: :queue.new(),
      sequence_cache: %{},
      temporal_index: %{
        by_type: %{},
        by_hour: %{},
        by_entity: %{}
      },
      metrics: %{
        events_recorded: 0,
        sequences_detected: 0,
        predictions_made: 0,
        successful_predictions: 0,
        buffer_size: 0
      }
    }

    Logger.info("[TemporalMemory] Initialized: #{memory_id}")

    # Schedule periodic maintenance
    schedule_maintenance()
    schedule_sequence_mining()

    {:ok, state}
  end

  @impl true
  def handle_call({:record, event_type, data, opts}, _from, state) do
    context = Keyword.get(opts, :context, %{})

    event = %{
      id: generate_event_id(),
      type: event_type,
      data: data,
      timestamp: DateTime.utc_now() |> DateTime.truncate(:second),
      context: context
    }

    # Add to buffer
    new_buffer = :queue.in(event, state.event_buffer)

    # Trim if exceeds size
    {trimmed_buffer, _} = trim_buffer(new_buffer, state.config.buffer_size)

    # Update temporal index
    new_index = update_temporal_index(state.temporal_index, event)

    # Update sequence cache if we have enough recent events
    new_cache = update_sequence_cache(state.sequence_cache, event, trimmed_buffer)

    new_metrics = %{
      state.metrics
      | events_recorded: state.metrics.events_recorded + 1,
        buffer_size: :queue.len(trimmed_buffer)
    }

    new_state = %{
      state
      | event_buffer: trimmed_buffer,
        temporal_index: new_index,
        sequence_cache: new_cache,
        metrics: new_metrics
    }

    {:reply, {:ok, event.id}, new_state}
  end

  @impl true
  def handle_call({:find_sequences, opts}, _from, state) do
    min_occurrences = Keyword.get(opts, :min_occurrences, 2)
    min_length = Keyword.get(opts, :min_length, state.config.min_sequence_length)
    max_length = Keyword.get(opts, :max_length, state.config.max_sequence_length)

    sequences =
      mine_sequences(
        state.event_buffer,
        min_occurrences,
        min_length,
        max_length
      )

    new_metrics = %{
      state.metrics
      | sequences_detected: state.metrics.sequences_detected + Enum.count(sequences)
    }

    {:reply, {:ok, sequences}, %{state | metrics: new_metrics}}
  end

  @impl true
  def handle_call({:predict_next, prefix, opts}, _from, state) do
    min_confidence = Keyword.get(opts, :min_confidence, state.config.prediction_threshold)

    prediction = make_prediction(prefix, state.sequence_cache, min_confidence)

    new_metrics = %{state.metrics | predictions_made: state.metrics.predictions_made + 1}

    {:reply, prediction, %{state | metrics: new_metrics}}
  end

  @impl true
  def handle_call({:find_temporal_patterns, opts}, _from, state) do
    window_hours = Keyword.get(opts, :window_hours, 24)
    pattern_types = Keyword.get(opts, :pattern_types, [:burst, :cycle, :trend])

    patterns = detect_temporal_patterns(state, window_hours, pattern_types)

    {:reply, {:ok, patterns}, state}
  end

  @impl true
  def handle_call({:get_events_in_window, window_hours, opts}, _from, state) do
    event_types = Keyword.get(opts, :event_types, nil)

    cutoff =
      DateTime.add(
        DateTime.utc_now() |> DateTime.truncate(:second),
        -window_hours * 3600,
        :second
      )

    events =
      :queue.to_list(state.event_buffer)
      |> Enum.filter(fn event ->
        in_window = DateTime.compare(event.timestamp, cutoff) == :gt

        type_match =
          if event_types do
            event.type in event_types
          else
            true
          end

        in_window and type_match
      end)

    {:reply, {:ok, events}, state}
  end

  @impl true
  def handle_call(:get_stats, _from, state) do
    stats = %{
      memory_id: state.memory_id,
      started_at: state.started_at,
      uptime_seconds:
        DateTime.diff(
          DateTime.utc_now() |> DateTime.truncate(:second),
          state.started_at,
          :second
        ),
      config: state.config,
      buffer_size: :queue.len(state.event_buffer),
      sequence_cache_size: map_size(state.sequence_cache),
      type_index_size: map_size(state.temporal_index.by_type),
      hour_index_size: map_size(state.temporal_index.by_hour),
      metrics: state.metrics,
      prediction_accuracy:
        if state.metrics.predictions_made > 0 do
          state.metrics.successful_predictions / state.metrics.predictions_made
        else
          0.0
        end
    }

    {:reply, {:ok, stats}, state}
  end

  @impl true
  def handle_call({:cleanup, retention_hours}, _from, state) do
    cutoff =
      DateTime.add(
        DateTime.utc_now() |> DateTime.truncate(:second),
        -retention_hours * 3600,
        :second
      )

    old_size = :queue.len(state.event_buffer)

    new_buffer =
      :queue.to_list(state.event_buffer)
      |> Enum.filter(fn event ->
        DateTime.compare(event.timestamp, cutoff) == :gt
      end)
      |> Enum.reduce(:queue.new(), fn event, q -> :queue.in(event, q) end)

    removed = old_size - :queue.len(new_buffer)

    new_metrics = %{state.metrics | buffer_size: :queue.len(new_buffer)}

    {:reply, {:ok, removed}, %{state | event_buffer: new_buffer, metrics: new_metrics}}
  end

  @impl true
  def handle_call({:get_sequence, prefix}, _from, state) do
    key = Enum.join(Enum.map(prefix, &Atom.to_string/1), "->")
    sequence = Map.get(state.sequence_cache, key)
    {:reply, {:ok, sequence}, state}
  end

  @impl true
  def handle_info(:maintenance, state) do
    # Cleanup expired patterns from cache
    cutoff =
      DateTime.add(
        DateTime.utc_now() |> DateTime.truncate(:second),
        -state.config.decay_hours * 3600,
        :second
      )

    new_cache =
      state.sequence_cache
      |> Enum.filter(fn {_, seq} ->
        DateTime.compare(seq.last_seen, cutoff) == :gt
      end)
      |> Map.new()

    schedule_maintenance()

    {:noreply, %{state | sequence_cache: new_cache}}
  end

  @impl true
  def handle_info(:mine_sequences, state) do
    # Background sequence mining
    sequences =
      mine_sequences(
        state.event_buffer,
        2,
        state.config.min_sequence_length,
        state.config.max_sequence_length
      )

    new_cache =
      Enum.reduce(sequences, state.sequence_cache, fn seq, cache ->
        key = Enum.join(Enum.map(seq.events, &Atom.to_string/1), "->")
        Map.put(cache, key, seq)
      end)

    schedule_sequence_mining()

    {:noreply, %{state | sequence_cache: new_cache}}
  end

  # ============================================================================
  # Private Implementation
  # ============================================================================

  defp trim_buffer(buffer, max_size) do
    current_size = :queue.len(buffer)

    if current_size > max_size do
      to_remove = current_size - max_size
      trim_buffer_n(buffer, to_remove, [])
    else
      {buffer, []}
    end
  end

  defp trim_buffer_n(buffer, 0, removed), do: {buffer, removed}

  defp trim_buffer_n(buffer, n, removed) do
    case :queue.out(buffer) do
      {{:value, item}, new_buffer} ->
        trim_buffer_n(new_buffer, n - 1, [item | removed])

      {:empty, buffer} ->
        {buffer, removed}
    end
  end

  defp update_temporal_index(index, event) do
    # Index by type
    by_type =
      Map.update(
        index.by_type,
        event.type,
        [event.timestamp],
        &[event.timestamp | Enum.take(&1, 999)]
      )

    # Index by hour
    hour_key = DateTime.to_unix(event.timestamp) |> div(3600)

    by_hour =
      Map.update(
        index.by_hour,
        hour_key,
        [event.type],
        &[event.type | &1]
      )

    # Index by entity if present
    by_entity =
      case Map.get(event.data, :entity) || Map.get(event.context, :entity) do
        nil ->
          index.by_entity

        entity ->
          Map.update(
            index.by_entity,
            entity,
            [event.type],
            &[event.type | Enum.take(&1, 99)]
          )
      end

    %{by_type: by_type, by_hour: by_hour, by_entity: by_entity}
  end

  defp update_sequence_cache(cache, event, buffer) do
    # Get recent events for sequence detection
    events = :queue.to_list(buffer) |> Enum.take(100)

    if Enum.count(events) < 3 do
      cache
    else
      # Look for sequences ending with this event
      recent_types = Enum.map(Enum.take(events, 5), & &1.type)

      # Build sequences of length 2-5
      recent_types_count = Enum.count(recent_types)

      new_sequences =
        for len <- 2..min(5, recent_types_count) do
          seq_types = Enum.take(recent_types, len)
          key = Enum.join(Enum.map(seq_types, &Atom.to_string/1), "->")

          existing = Map.get(cache, key)

          if existing do
            # Update existing sequence
            %{existing | occurrences: existing.occurrences + 1, last_seen: event.timestamp}
          else
            # Create new sequence
            %{
              events: seq_types,
              occurrences: 1,
              avg_interval_ms: 0.0,
              confidence: 0.1,
              last_seen: event.timestamp
            }
          end
        end

      Enum.reduce(new_sequences, cache, fn seq, c ->
        key = Enum.join(Enum.map(seq.events, &Atom.to_string/1), "->")
        Map.put(c, key, seq)
      end)
    end
  end

  defp mine_sequences(buffer, min_occurrences, min_length, max_length) do
    events = :queue.to_list(buffer)

    if Enum.count(events) < min_length do
      []
    else
      event_types = Enum.map(events, & &1.type)

      # Count n-gram occurrences
      min_length..max_length
      |> Enum.flat_map(fn n ->
        ngrams = chunk_with_overlap(event_types, n)

        ngrams
        |> Enum.frequencies()
        |> Enum.filter(fn {_, count} -> count >= min_occurrences end)
        |> Enum.map(fn {seq, count} ->
          %{
            events: seq,
            occurrences: count,
            # Would compute from timestamps
            avg_interval_ms: 0.0,
            confidence: min(count / 10.0, 1.0),
            last_seen: DateTime.utc_now() |> DateTime.truncate(:second)
          }
        end)
      end)
      |> Enum.sort_by(& &1.occurrences, :desc)
    end
  end

  defp chunk_with_overlap(list, size) do
    list_length = Enum.count(list)

    if list_length < size do
      []
    else
      0..(list_length - size)
      |> Enum.map(fn i -> Enum.slice(list, i, size) end)
    end
  end

  defp make_prediction(prefix, sequence_cache, min_confidence) do
    prefix_key = Enum.join(Enum.map(prefix, &Atom.to_string/1), "->")

    # Find all sequences starting with this prefix
    matching_sequences =
      sequence_cache
      |> Enum.filter(fn {key, _seq} ->
        String.starts_with?(key, prefix_key <> "->")
      end)
      |> Enum.map(fn {key, seq} ->
        # Extract the next event after prefix
        parts = String.split(key, "->")
        next_event = Enum.at(parts, Enum.count(prefix))

        if next_event do
          # Use String.to_existing_atom for memory safety (avoid atom table exhaustion)
          # Fall back to keeping as string if atom doesn't exist
          atom_event =
            try do
              String.to_existing_atom(next_event)
            rescue
              ArgumentError -> next_event
            end

          {atom_event, seq}
        else
          nil
        end
      end)
      |> Enum.reject(&is_nil/1)

    if matching_sequences == [] do
      {:error, :insufficient_data}
    else
      # Find most likely next event
      {best_next, best_seq} =
        Enum.max_by(matching_sequences, fn {_, seq} ->
          seq.occurrences * seq.confidence
        end)

      if best_seq.confidence >= min_confidence do
        prediction = %{
          next_event: best_next,
          probability: best_seq.confidence,
          expected_in_ms: round(best_seq.avg_interval_ms),
          based_on_sequence: best_seq.events
        }

        {:ok, prediction}
      else
        {:error, :low_confidence}
      end
    end
  end

  defp detect_temporal_patterns(state, window_hours, pattern_types) do
    patterns = []

    # Get events in window
    cutoff =
      DateTime.add(
        DateTime.utc_now() |> DateTime.truncate(:second),
        -window_hours * 3600,
        :second
      )

    events =
      :queue.to_list(state.event_buffer)
      |> Enum.filter(&(DateTime.compare(&1.timestamp, cutoff) == :gt))

    # Detect bursts
    patterns =
      if :burst in pattern_types do
        patterns ++ detect_burst_patterns(events)
      else
        patterns
      end

    # Detect cycles
    patterns =
      if :cycle in pattern_types do
        patterns ++ detect_cycle_patterns(events)
      else
        patterns
      end

    # Detect trends
    patterns =
      if :trend in pattern_types do
        patterns ++ detect_trend_patterns(events)
      else
        patterns
      end

    patterns
  end

  defp detect_burst_patterns(events) do
    # Group by type and find bursts
    by_type = Enum.group_by(events, & &1.type)

    by_type
    |> Enum.flat_map(fn {type, type_events} ->
      type_events_count = Enum.count(type_events)

      if type_events_count >= 5 do
        # Check for temporal clustering
        timestamps =
          type_events
          |> Enum.map(&DateTime.to_unix(&1.timestamp))
          |> Enum.sort()

        # Calculate intervals
        intervals =
          timestamps
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.map(fn [t1, t2] -> t2 - t1 end)

        intervals_count = Enum.count(intervals)
        avg_interval = if intervals_count == 0, do: 0, else: Enum.sum(intervals) / intervals_count

        # Check for burst (short intervals)
        if avg_interval < 60 and type_events_count >= 5 do
          [
            %{
              type: :burst,
              event_type: type,
              count: type_events_count,
              duration_seconds: List.last(timestamps) - hd(timestamps),
              intensity: type_events_count / max(1, List.last(timestamps) - hd(timestamps)),
              confidence: min(type_events_count / 10.0, 1.0)
            }
          ]
        else
          []
        end
      else
        []
      end
    end)
  end

  defp detect_cycle_patterns(events) do
    # Look for periodic patterns
    by_type = Enum.group_by(events, & &1.type)

    by_type
    |> Enum.flat_map(fn {type, type_events} ->
      type_events_count = Enum.count(type_events)

      if type_events_count >= 4 do
        # Check for regular intervals
        timestamps =
          type_events
          |> Enum.map(&DateTime.to_unix(&1.timestamp))
          |> Enum.sort()

        intervals =
          timestamps
          |> Enum.chunk_every(2, 1, :discard)
          |> Enum.map(fn [t1, t2] -> t2 - t1 end)

        intervals_count = Enum.count(intervals)

        if intervals_count >= 3 do
          avg_interval = Enum.sum(intervals) / intervals_count

          variance =
            Enum.sum(Enum.map(intervals, &:math.pow(&1 - avg_interval, 2))) / intervals_count

          std_dev = :math.sqrt(variance)

          # Low variance = regular cycle
          if std_dev < avg_interval * 0.3 and avg_interval > 60 do
            [
              %{
                type: :cycle,
                event_type: type,
                period_seconds: round(avg_interval),
                variance: variance,
                confidence: 1.0 - min(std_dev / avg_interval, 0.5),
                occurrences: type_events_count
              }
            ]
          else
            []
          end
        else
          []
        end
      else
        []
      end
    end)
  end

  defp detect_trend_patterns(events) do
    if Enum.empty?(events) do
      []
    else
      # Split events into time buckets and check for trend
      by_hour =
        Enum.group_by(events, fn event ->
          DateTime.to_unix(event.timestamp) |> div(3600)
        end)

      hours = Map.keys(by_hour) |> Enum.sort()

      if Enum.count(hours) >= 3 do
        counts = Enum.map(hours, &Enum.count(Map.get(by_hour, &1, [])))

        # Simple linear trend detection
        counts_length = Enum.count(counts)
        {slope, _intercept} = linear_regression(Enum.to_list(0..(counts_length - 1)), counts)

        hours_count = Enum.count(hours)

        cond do
          slope > 0.5 ->
            [
              %{
                type: :trend,
                direction: :increasing,
                slope: slope,
                hours_analyzed: hours_count,
                confidence: min(abs(slope), 1.0)
              }
            ]

          slope < -0.5 ->
            [
              %{
                type: :trend,
                direction: :decreasing,
                slope: slope,
                hours_analyzed: hours_count,
                confidence: min(abs(slope), 1.0)
              }
            ]

          true ->
            []
        end
      else
        []
      end
    end
  end

  defp linear_regression(xs, ys) do
    n = Enum.count(xs)

    if n == 0 do
      {0.0, 0.0}
    else
      sum_x = Enum.sum(xs)
      sum_y = Enum.sum(ys)
      sum_xy = Enum.zip(xs, ys) |> Enum.map(fn {x, y} -> x * y end) |> Enum.sum()
      sum_x2 = Enum.map(xs, &(&1 * &1)) |> Enum.sum()

      denominator = n * sum_x2 - sum_x * sum_x

      if denominator == 0 do
        {0.0, Enum.sum(ys) / n}
      else
        slope = (n * sum_xy - sum_x * sum_y) / denominator
        intercept = (sum_y - slope * sum_x) / n
        {slope, intercept}
      end
    end
  end

  defp schedule_maintenance do
    # Run maintenance every hour
    Process.send_after(self(), :maintenance, 3_600_000)
  end

  defp schedule_sequence_mining do
    # Mine sequences every 5 minutes
    Process.send_after(self(), :mine_sequences, 300_000)
  end

  defp generate_event_id do
    timestamp = DateTime.utc_now() |> DateTime.to_unix(:millisecond)
    random = :crypto.strong_rand_bytes(4) |> Base.encode16(case: :lower)
    "evt-#{timestamp}-#{random}"
  end
end
