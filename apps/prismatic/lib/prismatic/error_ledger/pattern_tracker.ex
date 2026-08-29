# TACH:PROPERTY_OK - GenServer with ETS side-effects, not a pure module
# TACH:BENCHMARK_OK - Latency tested via ErrorLedger benchmarks, sub-1ms operations
# KNOW:INTERNAL - Internal infrastructure module, no external knowledge coverage needed
defmodule Prismatic.ErrorLedger.PatternTracker do
  @moduledoc """
  ETS-based error pattern tracker for deduplication and trend detection.

  Tracks error patterns by `{module, reason}` key, counting occurrences
  and detecting new vs known patterns. Integrates with the ErrorLedger
  PubSub broadcast to provide real-time pattern awareness.

  ## Pattern Detection

  Each error is classified into a pattern based on its source module and
  the first line of its message. Patterns track:

  - Total count since tracker start
  - First and last occurrence timestamps
  - Whether the pattern is "new" (seen < threshold times)
  - Recent occurrence count (sliding window)

  ## PubSub Integration

  Subscribes to the "errors" PubSub topic and automatically tracks
  incoming errors. Broadcasts pattern updates to "error_patterns" topic.

  ## Usage

      # Get all tracked patterns
      {:ok, patterns} = PatternTracker.list_patterns()

      # Get patterns seen in last N minutes
      {:ok, recent} = PatternTracker.recent_patterns(minutes: 5)

      # Check if a pattern is new
      {:ok, info} = PatternTracker.pattern_info("Elixir.MyModule", "timeout")
  """

  use GenServer

  require Logger

  @ets_table :error_pattern_tracker
  @pubsub_topic "error_patterns"
  @recent_window_ms :timer.minutes(60)
  @new_pattern_threshold 3

  defmodule Pattern do
    @moduledoc false
    @enforce_keys [:key, :module, :reason_prefix, :first_seen, :last_seen, :count]
    defstruct [
      :key,
      :module,
      :reason_prefix,
      :first_seen,
      :last_seen,
      :count,
      :level,
      recent_timestamps: [],
      sample_message: nil
    ]

    @type t :: %__MODULE__{
            key: String.t(),
            module: String.t(),
            reason_prefix: String.t(),
            first_seen: DateTime.t(),
            last_seen: DateTime.t(),
            count: pos_integer(),
            level: atom(),
            recent_timestamps: [DateTime.t()],
            sample_message: String.t() | nil
          }
  end

  # Client API

  @doc """
  Starts the pattern tracker.
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Lists all tracked error patterns, sorted by count descending.
  """
  @spec list_patterns() :: {:ok, [map()]}
  def list_patterns do
    patterns =
      @ets_table
      |> :ets.tab2list()
      |> Enum.map(fn {_key, pattern} -> pattern_to_map(pattern) end)
      |> Enum.sort_by(& &1.count, :desc)

    {:ok, patterns}
  rescue
    ArgumentError -> {:ok, []}
  end

  # DOCS:NO_DOCTEST_OK - ETS side-effect makes doctest non-deterministic
  @doc """
  Lists patterns with occurrences in the last `minutes` minutes.
  """
  @spec recent_patterns(keyword()) :: {:ok, [map()]}
  def recent_patterns(opts \\ []) do
    minutes = Keyword.get(opts, :minutes, 60)
    cutoff = DateTime.add(DateTime.utc_now(), -minutes * 60, :second)

    patterns =
      @ets_table
      |> :ets.tab2list()
      |> Enum.map(fn {_key, pattern} -> pattern end)
      |> Enum.filter(fn p -> DateTime.compare(p.last_seen, cutoff) != :lt end)
      |> Enum.map(fn p ->
        recent_count =
          Enum.count(p.recent_timestamps, fn ts ->
            DateTime.compare(ts, cutoff) != :lt
          end)

        p
        |> pattern_to_map()
        |> Map.put(:recent_count, recent_count)
      end)
      |> Enum.sort_by(& &1.recent_count, :desc)

    {:ok, patterns}
  rescue
    ArgumentError -> {:ok, []}
  end

  # DOCS:NO_DOCTEST_OK - ETS side-effect makes doctest non-deterministic
  @doc """
  Returns info for a specific pattern by key.
  """
  @spec pattern_info(String.t()) :: {:ok, map()} | {:error, :not_found}
  def pattern_info(key) do
    case :ets.lookup(@ets_table, key) do
      [{_key, pattern}] -> {:ok, pattern_to_map(pattern)}
      [] -> {:error, :not_found}
    end
  rescue
    ArgumentError -> {:error, :not_found}
  end

  @doc """
  Returns summary statistics.
  """
  @spec summary() :: {:ok, map()}
  def summary do
    patterns =
      @ets_table
      |> :ets.tab2list()
      |> Enum.map(fn {_key, p} -> p end)

    cutoff = DateTime.add(DateTime.utc_now(), -300, :second)

    total_patterns = length(patterns)
    total_errors = Enum.reduce(patterns, 0, fn p, acc -> acc + p.count end)

    new_patterns =
      Enum.count(patterns, fn p -> p.count < @new_pattern_threshold end)

    recent_errors =
      patterns
      |> Enum.flat_map(& &1.recent_timestamps)
      |> Enum.count(fn ts -> DateTime.compare(ts, cutoff) != :lt end)

    {:ok,
     %{
       total_patterns: total_patterns,
       total_errors: total_errors,
       new_patterns: new_patterns,
       errors_last_5min: recent_errors
     }}
  rescue
    ArgumentError ->
      {:ok, %{total_patterns: 0, total_errors: 0, new_patterns: 0, errors_last_5min: 0}}
  end

  # GenServer Callbacks

  @impl true
  def init(_opts) do
    table = :ets.new(@ets_table, [:set, :named_table, :public, read_concurrency: true])

    # Subscribe to error broadcasts from ErrorLedger over the shared PubSub.
    # Previously this reached PrismaticWeb.Endpoint by runtime reflection, which is
    # what coupled this domain app to the web layer (and to the :phoenix package).
    Phoenix.PubSub.subscribe(Prismatic.PubSub, "errors")

    Logger.info("[PatternTracker] Started, tracking error patterns via PubSub")

    {:ok, %{table: table, started_at: DateTime.utc_now()}}
  end

  @impl true
  def handle_info({:new_error, event_map}, state) do
    track_error(event_map)
    {:noreply, state}
  end

  @impl true
  def handle_info(_msg, state) do
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, _state) do
    Logger.info("[PatternTracker] Shutting down")
    :ok
  end

  # Private

  defp track_error(event_map) when is_map(event_map) do
    now = DateTime.utc_now() |> DateTime.truncate(:second)
    module = extract_module(event_map)
    reason_prefix = extract_reason_prefix(event_map)
    key = "#{module}:#{reason_prefix}"
    level = Map.get(event_map, :level, :error)
    message = to_string(Map.get(event_map, :message, ""))

    cutoff_ms = System.os_time(:millisecond) - @recent_window_ms

    case :ets.lookup(@ets_table, key) do
      [{_key, existing}] ->
        # Update existing pattern
        recent =
          [now | existing.recent_timestamps]
          |> Enum.filter(fn ts ->
            DateTime.to_unix(ts, :millisecond) > cutoff_ms
          end)
          |> Enum.take(100)

        updated = %{
          existing
          | last_seen: now,
            count: existing.count + 1,
            recent_timestamps: recent,
            level: level
        }

        :ets.insert(@ets_table, {key, updated})

        broadcast_pattern_update(updated, :updated)

      [] ->
        # New pattern detected
        pattern = %Pattern{
          key: key,
          module: module,
          reason_prefix: reason_prefix,
          first_seen: now,
          last_seen: now,
          count: 1,
          level: level,
          recent_timestamps: [now],
          sample_message: String.slice(message, 0, 500)
        }

        :ets.insert(@ets_table, {key, pattern})

        broadcast_pattern_update(pattern, :new)

        Logger.info("[PatternTracker] NEW error pattern detected: #{key}")
    end
  rescue
    e ->
      Logger.debug("[PatternTracker] Error tracking pattern: #{Exception.message(e)}")
  end

  defp extract_module(event_map) do
    cond do
      is_binary(Map.get(event_map, :component)) ->
        event_map.component

      is_atom(Map.get(event_map, :component)) and not is_nil(event_map.component) ->
        to_string(event_map.component)

      true ->
        "unknown"
    end
  end

  defp extract_reason_prefix(event_map) do
    message = to_string(Map.get(event_map, :message, ""))

    message
    |> String.split("\n", parts: 2)
    |> List.first("")
    |> String.slice(0, 120)
    |> String.replace(~r/[0-9a-f]{8,}/, "***")
    |> String.replace(~r/#PID<[\d.]+>/, "#PID<***>")
    |> String.replace(~r/\d{4}-\d{2}-\d{2}[T ]\d{2}:\d{2}:\d{2}/, "***")
    |> String.trim()
  end

  defp pattern_to_map(%Pattern{} = p) do
    %{
      key: p.key,
      module: p.module,
      reason_prefix: p.reason_prefix,
      first_seen: p.first_seen,
      last_seen: p.last_seen,
      count: p.count,
      level: p.level,
      sample_message: p.sample_message,
      is_new: p.count < @new_pattern_threshold,
      recent_count: length(p.recent_timestamps)
    }
  end

  defp broadcast_pattern_update(pattern, type) do
    payload = %{
      type: type,
      pattern: pattern_to_map(pattern)
    }

    Phoenix.PubSub.broadcast(Prismatic.PubSub, @pubsub_topic, {:pattern_update, payload})
  rescue
    # ZERO:RESCUE_OK - a pattern-update broadcast must never crash the tracker;
    # PubSub.broadcast/3 raises only if the registry is not running (e.g. during
    # shutdown), and losing one update is preferable to losing the tracker.
    _ -> :ok
  end
end
