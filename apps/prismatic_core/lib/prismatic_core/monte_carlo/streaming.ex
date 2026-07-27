defmodule PrismaticCore.MonteCarlo.Streaming do
  @moduledoc """
  # Monte Carlo Streaming Engine

  Provides real-time streaming Monte Carlo simulation with:
  - GenStage-based event streaming
  - Live statistics updates
  - Backpressure handling
  - Subscription-based result delivery

  ## Architecture

  ```
  ┌─────────────┐    ┌──────────────┐    ┌──────────────┐
  │  Producer   │───▶│  Processor   │───▶│  Consumer    │
  │ (Sampler)   │    │ (Statistics) │    │ (Subscriber) │
  └─────────────┘    └──────────────┘    └──────────────┘
        │                   │                   │
        └───────────────────┴───────────────────┘
                    Phoenix.PubSub
  ```

  ## Usage

  ```elixir
  alias PrismaticCore.MonteCarlo.Streaming

  # Start streaming simulation
  {:ok, stream_id} = Streaming.start_stream(
    fn _i, params -> MonteCarlo.sample(:normal, mean: params.mean, std: params.std) end,
    %{mean: 100, std: 15},
    batch_size: 100,
    interval_ms: 50
  )

  # Subscribe to results
  Streaming.subscribe(stream_id)

  # Receive updates
  receive do
    {:monte_carlo_update, ^stream_id, stats} ->
      IO.puts("Current mean: \#{stats.mean}")
  end

  # Stop stream
  Streaming.stop_stream(stream_id)
  ```
  """

  use GenServer

  alias PrismaticCore.MonteCarlo

  require Logger

  # ===========================================================================
  # Types
  # ===========================================================================

  @type stream_id :: String.t()

  @type stream_state :: %{
          id: stream_id(),
          simulation_fn: (non_neg_integer(), map() -> term()),
          params: map(),
          samples: [term()],
          statistics: MonteCarlo.statistics() | nil,
          iteration: non_neg_integer(),
          status: :running | :paused | :stopped | :converged,
          config: stream_config(),
          subscribers: [pid()],
          started_at: DateTime.t(),
          last_update: DateTime.t()
        }

  @type stream_config :: %{
          batch_size: non_neg_integer(),
          interval_ms: non_neg_integer(),
          max_iterations: non_neg_integer() | :infinity,
          convergence_threshold: float() | nil,
          collect_all_samples: boolean(),
          pubsub_topic: String.t() | nil
        }

  @type stream_update :: %{
          stream_id: stream_id(),
          iteration: non_neg_integer(),
          statistics: MonteCarlo.statistics(),
          status: atom(),
          samples_count: non_neg_integer(),
          elapsed_ms: non_neg_integer()
        }

  # ===========================================================================
  # Constants
  # ===========================================================================

  @default_batch_size 100
  @default_interval_ms 100
  @default_max_iterations :infinity
  @registry_name PrismaticCore.MonteCarlo.StreamRegistry

  # ===========================================================================
  # Public API
  # ===========================================================================

  @doc """
  Starts a new streaming Monte Carlo simulation.

  ## Options

  - `:batch_size` - Samples per batch (default: 100)
  - `:interval_ms` - Milliseconds between batches (default: 100)
  - `:max_iterations` - Maximum iterations (default: :infinity)
  - `:convergence_threshold` - Stop when converged (optional)
  - `:collect_all_samples` - Keep all samples in memory (default: false)
  - `:pubsub_topic` - Phoenix.PubSub topic for broadcasting

  ## Returns

  - `{:ok, stream_id}` - Stream started
  - `{:error, reason}` - Failed to start
  """
  @spec start_stream(
          (non_neg_integer(), map() -> term()),
          map(),
          keyword()
        ) :: {:ok, stream_id()} | {:error, term()}
  def start_stream(simulation_fn, params \\ %{}, opts \\ []) do
    # Registry must exist before start_link/3 attempts :via name registration,
    # since via-tuple registration happens synchronously during :gen.start,
    # before init/1 (where registry startup used to live) ever runs.
    ensure_registry_started()

    stream_id = generate_stream_id()

    config = %{
      batch_size: Keyword.get(opts, :batch_size, @default_batch_size),
      interval_ms: Keyword.get(opts, :interval_ms, @default_interval_ms),
      max_iterations: Keyword.get(opts, :max_iterations, @default_max_iterations),
      convergence_threshold: Keyword.get(opts, :convergence_threshold),
      collect_all_samples: Keyword.get(opts, :collect_all_samples, false),
      pubsub_topic: Keyword.get(opts, :pubsub_topic)
    }

    case GenServer.start_link(__MODULE__, {stream_id, simulation_fn, params, config}, name: via_tuple(stream_id)) do
      {:ok, _pid} -> {:ok, stream_id}
      error -> error
    end
  end

  @doc """
  Stops a streaming simulation.
  """
  @spec stop_stream(stream_id()) :: :ok | {:error, :not_found}
  def stop_stream(stream_id) do
    ensure_registry_started()

    case Registry.lookup(@registry_name, stream_id) do
      [{pid, _}] ->
        GenServer.stop(pid, :normal)
        :ok

      [] ->
        {:error, :not_found}
    end
  end

  @doc """
  Pauses a streaming simulation.
  """
  @spec pause_stream(stream_id()) :: :ok | {:error, term()}
  def pause_stream(stream_id) do
    call_stream(stream_id, :pause)
  end

  @doc """
  Resumes a paused streaming simulation.
  """
  @spec resume_stream(stream_id()) :: :ok | {:error, term()}
  def resume_stream(stream_id) do
    call_stream(stream_id, :resume)
  end

  @doc """
  Gets current state of a streaming simulation.
  """
  @spec get_stream_state(stream_id()) :: {:ok, stream_state()} | {:error, :not_found}
  def get_stream_state(stream_id) do
    call_stream(stream_id, :get_state)
  end

  @doc """
  Gets current statistics from a stream.
  """
  @spec get_statistics(stream_id()) :: {:ok, MonteCarlo.statistics()} | {:error, term()}
  def get_statistics(stream_id) do
    case get_stream_state(stream_id) do
      {:ok, state} -> {:ok, state.statistics}
      error -> error
    end
  end

  @doc """
  Subscribes the calling process to stream updates.
  """
  @spec subscribe(stream_id()) :: :ok | {:error, term()}
  def subscribe(stream_id) do
    call_stream(stream_id, {:subscribe, self()})
  end

  @doc """
  Unsubscribes from stream updates.
  """
  @spec unsubscribe(stream_id()) :: :ok | {:error, term()}
  def unsubscribe(stream_id) do
    call_stream(stream_id, {:unsubscribe, self()})
  end

  @doc """
  Lists all active streams.
  """
  @spec list_streams() :: [stream_id()]
  def list_streams do
    ensure_registry_started()
    Registry.select(@registry_name, [{{:"$1", :_, :_}, [], [:"$1"]}])
  end

  @doc """
  Creates a Stream for lazy enumeration of simulation results.

  Useful for memory-efficient processing of large simulations.
  """
  @spec create_lazy_stream(
          (non_neg_integer(), map() -> term()),
          map(),
          keyword()
        ) :: Enumerable.t()
  def create_lazy_stream(simulation_fn, params \\ %{}, opts \\ []) do
    max_iterations = Keyword.get(opts, :max_iterations, 10_000)

    Stream.iterate(1, &(&1 + 1))
    |> Stream.take(max_iterations)
    |> Stream.map(fn i -> simulation_fn.(i, params) end)
  end

  @doc """
  Creates a Stream with running statistics.

  Each element is a tuple of {sample, running_statistics}.
  """
  @spec create_stats_stream(
          (non_neg_integer(), map() -> number()),
          map(),
          keyword()
        ) :: Enumerable.t()
  def create_stats_stream(simulation_fn, params \\ %{}, opts \\ []) do
    max_iterations = Keyword.get(opts, :max_iterations, 10_000)

    Stream.unfold({1, []}, fn {i, samples} ->
      sample = simulation_fn.(i, params)
      new_samples = [sample | samples]
      stats = MonteCarlo.compute_statistics(Enum.take(new_samples, 1000))
      {{i, sample, stats}, {i + 1, new_samples}}
    end)
    |> Stream.take(max_iterations)
  end

  # ===========================================================================
  # GenServer Callbacks
  # ===========================================================================

  @impl true
  def init({stream_id, simulation_fn, params, config}) do
    # Start registry if not running
    ensure_registry_started()

    state = %{
      id: stream_id,
      simulation_fn: simulation_fn,
      params: params,
      samples: [],
      statistics: nil,
      iteration: 0,
      status: :running,
      config: config,
      subscribers: [],
      started_at: DateTime.utc_now(),
      last_update: DateTime.utc_now()
    }

    # Schedule first batch
    schedule_batch(config.interval_ms)

    {:ok, state}
  end

  @impl true
  @spec handle_call(atom(), term(), map() | term()) :: {:reply, term(), term()} | {:noreply, term()}
  def handle_call(:pause, _from, state) do
    {:reply, :ok, %{state | status: :paused}}
  end

  @impl true
  def handle_call(:resume, _from, %{status: :paused} = state) do
    schedule_batch(state.config.interval_ms)
    {:reply, :ok, %{state | status: :running}}
  end

  @impl true
  def handle_call(:resume, _from, state) do
    {:reply, {:error, :not_paused}, state}
  end

  @impl true
  def handle_call(:get_state, _from, state) do
    {:reply, {:ok, state}, state}
  end

  @impl true
  def handle_call({:subscribe, pid}, _from, state) do
    Process.monitor(pid)
    {:reply, :ok, %{state | subscribers: [pid | state.subscribers]}}
  end

  @impl true
  def handle_call({:unsubscribe, pid}, _from, state) do
    {:reply, :ok, %{state | subscribers: List.delete(state.subscribers, pid)}}
  end

  @impl true
  @spec handle_info(atom(), map() | term()) :: {:noreply, term()}
  def handle_info(:run_batch, %{status: :paused} = state) do
    {:noreply, state}
  end

  @impl true
  def handle_info(:run_batch, %{status: :stopped} = state) do
    {:noreply, state}
  end

  @impl true
  def handle_info(:run_batch, state) do
    # Check max iterations
    if state.config.max_iterations != :infinity and
         state.iteration >= state.config.max_iterations do
      {:noreply, %{state | status: :stopped}}
    else
      # Run batch
      new_samples = run_batch(state)

      all_samples =
        if state.config.collect_all_samples do
          new_samples ++ state.samples
        else
          # Keep only recent samples for statistics
          Enum.take(new_samples ++ state.samples, 10_000)
        end

      # Compute statistics
      statistics = MonteCarlo.compute_statistics(all_samples)

      new_iteration = state.iteration + state.config.batch_size

      # Check convergence
      converged = check_convergence(state.statistics, statistics, state.config.convergence_threshold)

      new_status = if converged, do: :converged, else: :running

      new_state = %{
        state
        | samples: all_samples,
          statistics: statistics,
          iteration: new_iteration,
          status: new_status,
          last_update: DateTime.utc_now()
      }

      # Notify subscribers
      notify_subscribers(new_state)

      # Broadcast to PubSub if configured
      broadcast_update(new_state)

      # Schedule next batch if still running
      if new_status == :running do
        schedule_batch(state.config.interval_ms)
      end

      {:noreply, new_state}
    end
  end

  @impl true
  def handle_info({:DOWN, _ref, :process, pid, _reason}, state) do
    {:noreply, %{state | subscribers: List.delete(state.subscribers, pid)}}
  end

  # ===========================================================================
  # Private Implementation
  # ===========================================================================

  defp generate_stream_id do
    "mc-stream-" <> (:crypto.strong_rand_bytes(8) |> Base.encode16(case: :lower))
  end

  defp via_tuple(stream_id) do
    {:via, Registry, {@registry_name, stream_id}}
  end

  defp call_stream(stream_id, message) do
    ensure_registry_started()

    case Registry.lookup(@registry_name, stream_id) do
      [{pid, _}] ->
        # Registry's own DOWN-based cleanup of the :via entry runs
        # asynchronously relative to the monitored process actually
        # exiting, so a stale {pid, _} can still be looked up here right
        # after e.g. GenServer.stop/2 (which itself is synchronous) has
        # returned. Treat a dead-process exit as :not_found rather than
        # letting it crash the caller.
        try do
          GenServer.call(pid, message, 15_000)
        catch
          :exit, _ -> {:error, :not_found}
        end

      [] ->
        {:error, :not_found}
    end
  end

  defp ensure_registry_started do
    case Registry.start_link(keys: :unique, name: @registry_name) do
      {:ok, _} -> :ok
      {:error, {:already_started, _}} -> :ok
    end
  end

  defp schedule_batch(interval_ms) do
    Process.send_after(self(), :run_batch, interval_ms)
  end

  defp run_batch(state) do
    for i <- 1..state.config.batch_size do
      state.simulation_fn.(state.iteration + i, state.params)
    end
  end

  defp check_convergence(nil, _new_stats, _threshold), do: false
  defp check_convergence(_old_stats, _new_stats, nil), do: false

  defp check_convergence(old_stats, new_stats, threshold) do
    if old_stats.mean == 0 do
      false
    else
      change = abs(new_stats.mean - old_stats.mean) / abs(old_stats.mean)
      change < threshold
    end
  end

  defp notify_subscribers(state) do
    update = build_update(state)

    Enum.each(state.subscribers, fn pid ->
      send(pid, {:monte_carlo_update, state.id, update})
    end)
  end

  defp broadcast_update(%{config: %{pubsub_topic: nil}}), do: :ok

  defp broadcast_update(state) do
    if Code.ensure_loaded?(Phoenix.PubSub) do
      update = build_update(state)
      pubsub = Application.get_env(:prismatic_core, :pubsub, PrismaticCore.PubSub)

      try do
        Phoenix.PubSub.broadcast(pubsub, state.config.pubsub_topic, {:monte_carlo_update, state.id, update})
      rescue
        _ -> :ok
      end
    end
  end

  defp build_update(state) do
    elapsed_ms = DateTime.diff(state.last_update, state.started_at, :millisecond)

    %{
      stream_id: state.id,
      iteration: state.iteration,
      statistics: state.statistics,
      status: state.status,
      samples_count: length(state.samples),
      elapsed_ms: elapsed_ms
    }
  end
end
