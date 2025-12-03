defmodule Prismatic.Storage.Telemetry.HeartbeatEmitter do
  @moduledoc """
  GenServer that emits periodic heartbeat events via Phoenix.PubSub.

  Broadcasts a heartbeat every 5 seconds to the `"telemetry:heartbeat"` topic
  with system health metadata including:
  - Current timestamp
  - System health status
  - Active process count
  - Memory usage
  - Operation metrics

  ## PubSub Topic

  Broadcasts to: `"telemetry:heartbeat"`

  ## Heartbeat Interval

  Default: 5 seconds (5000ms)

  ## Heartbeat Payload

  ```elixir
  {:heartbeat, %{
    timestamp: ~U[2025-11-03 21:39:00Z],
    system_health: :healthy,
    active_processes: 245,
    memory_mb: 128.5,
    operation_metrics: %{...}
  }}
  ```

  ## Examples

      # Started automatically by TelemetrySupervisor
      {:ok, pid} = HeartbeatEmitter.start_link([])

      # Subscribe to heartbeat events
      Phoenix.PubSub.subscribe(Prismatic.PubSub, "telemetry:heartbeat")

      # Receive heartbeat
      receive do
        {:heartbeat, metadata} ->
          IO.inspect(metadata.timestamp)
      end
  """

  use GenServer
  require Logger

  @heartbeat_interval :timer.seconds(5)
  @pubsub_topic "telemetry:heartbeat"

  ## Client API

  @doc """
  Starts the HeartbeatEmitter GenServer.

  ## Options

  - `:interval` - Heartbeat interval in milliseconds (default: 5000)
  - `:name` - Registered name (default: `__MODULE__`)
  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    name = Keyword.get(opts, :name, __MODULE__)
    GenServer.start_link(__MODULE__, opts, name: name)
  end

  ## Server Callbacks

  @impl true
  @spec init(term()) ::
          {:ok, term()} | {:ok, term(), timeout() | :hibernate} | :ignore | {:stop, term()}
  @impl true
  def init(opts) do
    interval = Keyword.get(opts, :interval, @heartbeat_interval)

    Logger.info("Starting HeartbeatEmitter (interval: #{interval}ms, topic: #{@pubsub_topic})")

    # Schedule first heartbeat
    Process.send_after(self(), :emit_heartbeat, interval)

    state = %{
      interval: interval,
      heartbeat_count: 0,
      start_time: DateTime.utc_now() |> DateTime.truncate(:second)
    }

    {:ok, state}
  end

  @impl true
  @spec handle_info(term(), term()) :: {:noreply, term()} | {:stop, term(), term()}
  @impl true
  def handle_info(:emit_heartbeat, state) do
    # Gather system metadata
    metadata = gather_system_metadata(state)

    # Broadcast heartbeat via PubSub
    Phoenix.PubSub.broadcast(
      Prismatic.PubSub,
      @pubsub_topic,
      {:heartbeat, metadata}
    )

    # Log heartbeat (debug level to avoid spam)
    Logger.debug("Heartbeat #{state.heartbeat_count + 1} emitted: #{metadata.system_health}")

    # Schedule next heartbeat
    Process.send_after(self(), :emit_heartbeat, state.interval)

    new_state = %{state | heartbeat_count: state.heartbeat_count + 1}
    {:noreply, new_state}
  end

  ## Private Functions

  defp gather_system_metadata(state) do
    # Get current timestamp
    timestamp = DateTime.utc_now() |> DateTime.truncate(:second)

    # Get process count
    active_processes = :erlang.system_info(:process_count)

    # Get memory usage in MB
    memory_bytes = :erlang.memory(:total)
    memory_mb = Float.round(memory_bytes / 1_048_576, 2)

    # Get system health status
    system_health = determine_system_health()

    # Get operation metrics from OperationCollector
    operation_metrics =
      try do
        Prismatic.Storage.Telemetry.OperationCollector.get_metrics()
      rescue
        _ -> %{error: "OperationCollector unavailable"}
      catch
        :exit, _ -> %{error: "OperationCollector not started"}
      end

    # Calculate uptime
    uptime_seconds = DateTime.diff(timestamp, state.start_time, :second)

    %{
      timestamp: timestamp,
      system_health: system_health,
      active_processes: active_processes,
      memory_mb: memory_mb,
      operation_metrics: operation_metrics,
      heartbeat_count: state.heartbeat_count + 1,
      uptime_seconds: uptime_seconds,
      node: node(),
      emitter: __MODULE__
    }
  end

  defp determine_system_health do
    # Simple health check based on system metrics
    process_count = :erlang.system_info(:process_count)
    process_limit = :erlang.system_info(:process_limit)

    # Get memory usage percentage
    memory_total = :erlang.memory(:total)

    # Check if we're approaching limits
    cond do
      # More than 80% of process limit
      process_count > process_limit * 0.8 -> :degraded
      # More than 1GB memory usage
      memory_total > 1_073_741_824 -> :warning
      # Normal operation
      true -> :healthy
    end
  rescue
    _ -> :unknown
  end
end
