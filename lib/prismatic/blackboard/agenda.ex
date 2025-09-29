defmodule Prismatic.Blackboard.Agenda do
  @moduledoc """
  Opportunistic control system for Knowledge Source activation scheduling.

  The Agenda implements fair scheduling of Knowledge Source activations based on
  salience (priority), with built-in fairness guarantees to prevent starvation,
  budget enforcement, deadline management, and backpressure control.

  ## Scheduling Algorithm

  The agenda uses a multi-level priority queue with fairness controls:

  1. **Salience-based prioritization** - Higher salience activations scheduled first
  2. **Fairness rotation** - Round-robin within same salience level
  3. **Starvation prevention** - Salience boost for waiting activations
  4. **Budget enforcement** - Time, token, and cost budget tracking
  5. **Backpressure** - Queue depth limits with overflow handling

  ## Configuration

      config :prismatic, Prismatic.Blackboard.Agenda,
        max_queue_depth: 10_000,
        fairness_window: 100,
        salience_decay_factor: 0.95,
        starvation_threshold_ms: 30_000,
        salience_boost: 10

  ## Usage

      # Create agenda
      {:ok, agenda} = Prismatic.Blackboard.Agenda.start_link()

      # Enqueue activation
      activation = Prismatic.Blackboard.Types.Activation.new("act-1", :test_ks, [], 100)
      :ok = Prismatic.Blackboard.Agenda.enqueue(agenda, activation)

      # Take next activation
      {:ok, activation} = Prismatic.Blackboard.Agenda.take_next(agenda)

      # Mark completion
      :ok = Prismatic.Blackboard.Agenda.mark_completed(agenda, activation.id)

  """

  use GenServer

  alias Prismatic.Blackboard.Types.{Activation, Event}

  require Logger

  @type agenda :: pid()
  @type activation_id :: String.t()
  @type agenda_state :: %{
          queues: %{non_neg_integer() => :queue.queue()},
          active: %{activation_id() => Activation.t()},
          fairness_counters: %{atom() => non_neg_integer()},
          stats: %{
            enqueued: non_neg_integer(),
            completed: non_neg_integer(),
            failed: non_neg_integer(),
            dropped: non_neg_integer()
          },
          config: map()
        }

  @default_config %{
    max_queue_depth: 10_000,
    fairness_window: 100,
    salience_decay_factor: 0.95,
    starvation_threshold_ms: 30_000,
    salience_boost: 10,
    max_active: 10,
    backpressure_threshold: 0.8
  }

  # GenServer API

  @doc """
  Starts the agenda process.

  ## Options

  - `:max_queue_depth` - Maximum total activations in queue (default: 10,000)
  - `:fairness_window` - Activations before fairness rotation (default: 100)
  - `:salience_decay_factor` - Decay factor for dynamic salience (default: 0.95)
  - `:starvation_threshold_ms` - Time before salience boost (default: 30 seconds)
  - `:salience_boost` - Boost amount for starved activations (default: 10)
  - `:max_active` - Maximum concurrent active activations (default: 10)

  ## Examples

      iex> {:ok, agenda} = Prismatic.Blackboard.Agenda.start_link()
      iex> is_pid(agenda)
      true

  """
  @spec start_link(keyword()) :: GenServer.on_start()
  def start_link(opts \\ []) do
    GenServer.start_link(__MODULE__, opts, name: __MODULE__)
  end

  @doc """
  Enqueues an activation for execution.

  The activation is placed in the appropriate priority queue based on its salience.
  If the queue is at capacity, the activation may be dropped based on backpressure
  configuration.

  ## Examples

      iex> {:ok, agenda} = Prismatic.Blackboard.Agenda.start_link()
      iex> activation = Prismatic.Blackboard.Types.Activation.new("act-1", :test_ks, [], 100)
      iex> Prismatic.Blackboard.Agenda.enqueue(agenda, activation)
      :ok

  """
  @spec enqueue(agenda(), Activation.t()) :: :ok | {:error, :queue_full}
  def enqueue(agenda \\ __MODULE__, %Activation{} = activation) do
    GenServer.call(agenda, {:enqueue, activation})
  end

  @doc """
  Reprioritizes an activation with new salience.

  Updates the salience of a queued activation and moves it to the appropriate
  priority queue. If the activation is not found in the queue, returns an error.

  ## Examples

      iex> {:ok, agenda} = Prismatic.Blackboard.Agenda.start_link()
      iex> activation = Prismatic.Blackboard.Types.Activation.new("act-1", :test_ks, [], 100)
      iex> :ok = Prismatic.Blackboard.Agenda.enqueue(agenda, activation)
      iex> Prismatic.Blackboard.Agenda.reprioritize(agenda, "act-1", 200)
      :ok

  """
  @spec reprioritize(agenda(), activation_id(), non_neg_integer()) :: :ok | {:error, :not_found}
  def reprioritize(agenda \\ __MODULE__, activation_id, new_salience) do
    GenServer.call(agenda, {:reprioritize, activation_id, new_salience})
  end

  @doc """
  Takes the next activation from the queue for execution.

  Returns the highest priority activation, considering fairness constraints.
  If no activations are available, returns `{:error, :empty}`.

  ## Examples

      iex> {:ok, agenda} = Prismatic.Blackboard.Agenda.start_link()
      iex> activation = Prismatic.Blackboard.Types.Activation.new("act-1", :test_ks, [], 100)
      iex> :ok = Prismatic.Blackboard.Agenda.enqueue(agenda, activation)
      iex> {:ok, taken} = Prismatic.Blackboard.Agenda.take_next(agenda)
      iex> taken.id
      "act-1"

  """
  @spec take_next(agenda()) :: {:ok, Activation.t()} | {:error, :empty}
  def take_next(agenda \\ __MODULE__) do
    GenServer.call(agenda, :take_next)
  end

  @doc """
  Marks an activation as completed.

  Removes the activation from the active set and updates statistics.
  Optionally records results and performance metrics.

  ## Examples

      iex> {:ok, agenda} = Prismatic.Blackboard.Agenda.start_link()
      iex> activation = Prismatic.Blackboard.Types.Activation.new("act-1", :test_ks, [], 100)
      iex> :ok = Prismatic.Blackboard.Agenda.enqueue(agenda, activation)
      iex> {:ok, taken} = Prismatic.Blackboard.Agenda.take_next(agenda)
      iex> Prismatic.Blackboard.Agenda.mark_completed(agenda, taken.id)
      :ok

  """
  @spec mark_completed(agenda(), activation_id(), keyword()) :: :ok
  def mark_completed(agenda \\ __MODULE__, activation_id, opts \\ []) do
    GenServer.call(agenda, {:mark_completed, activation_id, opts})
  end

  @doc """
  Marks an activation as failed.

  Removes the activation from the active set and updates failure statistics.
  May trigger retry logic based on configuration.

  ## Examples

      iex> {:ok, agenda} = Prismatic.Blackboard.Agenda.start_link()
      iex> activation = Prismatic.Blackboard.Types.Activation.new("act-1", :test_ks, [], 100)
      iex> :ok = Prismatic.Blackboard.Agenda.enqueue(agenda, activation)
      iex> {:ok, taken} = Prismatic.Blackboard.Agenda.take_next(agenda)
      iex> Prismatic.Blackboard.Agenda.mark_failed(agenda, taken.id, :timeout)
      :ok

  """
  @spec mark_failed(agenda(), activation_id(), term()) :: :ok
  def mark_failed(agenda \\ __MODULE__, activation_id, reason) do
    GenServer.call(agenda, {:mark_failed, activation_id, reason})
  end

  @doc """
  Gets current agenda status and statistics.

  Returns information about queue depths, active activations, and performance
  metrics for monitoring and debugging.

  ## Examples

      iex> {:ok, agenda} = Prismatic.Blackboard.Agenda.start_link()
      iex> status = Prismatic.Blackboard.Agenda.get_status(agenda)
      iex> Map.has_key?(status, :queue_depth)
      true
      iex> Map.has_key?(status, :active_count)
      true

  """
  @spec get_status(agenda()) :: map()
  def get_status(agenda \\ __MODULE__) do
    GenServer.call(agenda, :get_status)
  end

  @doc """
  Pauses the agenda, preventing new activations from being taken.

  Useful for maintenance or debugging. Already active activations continue
  to completion.

  ## Examples

      iex> {:ok, agenda} = Prismatic.Blackboard.Agenda.start_link()
      iex> Prismatic.Blackboard.Agenda.pause(agenda)
      :ok

  """
  @spec pause(agenda()) :: :ok
  def pause(agenda \\ __MODULE__) do
    GenServer.call(agenda, :pause)
  end

  @doc """
  Resumes a paused agenda.

  ## Examples

      iex> {:ok, agenda} = Prismatic.Blackboard.Agenda.start_link()
      iex> :ok = Prismatic.Blackboard.Agenda.pause(agenda)
      iex> Prismatic.Blackboard.Agenda.resume(agenda)
      :ok

  """
  @spec resume(agenda()) :: :ok
  def resume(agenda \\ __MODULE__) do
    GenServer.call(agenda, :resume)
  end

  # GenServer Callbacks

  @impl GenServer
  def init(opts) do
    config = Map.merge(@default_config, Map.new(opts))

    # Schedule periodic maintenance
    Process.send_after(self(), :starvation_check, 5_000)
    Process.send_after(self(), :fairness_reset, config.fairness_window * 100)

    state = %{
      queues: %{},
      active: %{},
      fairness_counters: %{},
      stats: %{
        enqueued: 0,
        completed: 0,
        failed: 0,
        dropped: 0
      },
      config: config,
      paused: false
    }

    Logger.info("Blackboard Agenda started", config: config)
    {:ok, state}
  end

  @impl GenServer
  def handle_call({:enqueue, activation}, _from, state) do
    case enqueue_activation(state, activation) do
      {:ok, new_state} ->
        emit_event(:activation_queued, activation.id, %{salience: activation.salience})
        {:reply, :ok, new_state}

      {:error, reason} = error ->
        emit_event(:activation_dropped, activation.id, %{reason: reason})
        {:reply, error, update_stats(state, :dropped)}
    end
  end

  @impl GenServer
  def handle_call({:reprioritize, activation_id, new_salience}, _from, state) do
    case reprioritize_activation(state, activation_id, new_salience) do
      {:ok, new_state} ->
        emit_event(:activation_reprioritized, activation_id, %{new_salience: new_salience})
        {:reply, :ok, new_state}

      {:error, _reason} = error ->
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call(:take_next, _from, %{paused: true} = state) do
    {:reply, {:error, :paused}, state}
  end

  @impl GenServer
  def handle_call(:take_next, _from, state) do
    case take_next_activation(state) do
      {:ok, activation, new_state} ->
        emit_event(:activation_started, activation.id, %{
          ks_id: activation.ks_id,
          salience: activation.salience
        })

        {:reply, {:ok, activation}, new_state}

      {:error, :empty} = error ->
        {:reply, error, state}
    end
  end

  @impl GenServer
  def handle_call({:mark_completed, activation_id, opts}, _from, state) do
    case Map.pop(state.active, activation_id) do
      {nil, _} ->
        {:reply, {:error, :not_found}, state}

      {activation, new_active} ->
        duration_ms = Keyword.get(opts, :duration_ms, 0)
        tokens = Keyword.get(opts, :tokens, 0)
        cost_cents = Keyword.get(opts, :cost_cents, 0)

        emit_event(:activation_completed, activation_id, %{
          ks_id: activation.ks_id,
          duration_ms: duration_ms,
          tokens: tokens,
          cost_cents: cost_cents
        })

        new_state = %{state | active: new_active}
        |> update_stats(:completed)
        |> update_fairness_counter(activation.ks_id, 1)

        {:reply, :ok, new_state}
    end
  end

  @impl GenServer
  def handle_call({:mark_failed, activation_id, reason}, _from, state) do
    case Map.pop(state.active, activation_id) do
      {nil, _} ->
        {:reply, {:error, :not_found}, state}

      {activation, new_active} ->
        emit_event(:activation_failed, activation_id, %{
          ks_id: activation.ks_id,
          reason: reason
        })

        new_state = %{state | active: new_active}
        |> update_stats(:failed)

        # Consider retry logic here
        retry_state = maybe_retry_activation(new_state, activation, reason)

        {:reply, :ok, retry_state}
    end
  end

  @impl GenServer
  def handle_call(:get_status, _from, state) do
    queue_depth = state.queues
    |> Map.values()
    |> Enum.map(&:queue.len/1)
    |> Enum.sum()

    status = %{
      queue_depth: queue_depth,
      active_count: map_size(state.active),
      paused: state.paused,
      stats: state.stats,
      fairness_counters: state.fairness_counters,
      queue_breakdown: Map.new(state.queues, fn {salience, queue} ->
        {salience, :queue.len(queue)}
      end)
    }

    {:reply, status, state}
  end

  @impl GenServer
  def handle_call(:pause, _from, state) do
    Logger.info("Blackboard Agenda paused")
    {:reply, :ok, %{state | paused: true}}
  end

  @impl GenServer
  def handle_call(:resume, _from, state) do
    Logger.info("Blackboard Agenda resumed")
    {:reply, :ok, %{state | paused: false}}
  end

  @impl GenServer
  def handle_info(:starvation_check, state) do
    new_state = check_starvation(state)
    Process.send_after(self(), :starvation_check, 5_000)
    {:noreply, new_state}
  end

  @impl GenServer
  def handle_info(:fairness_reset, state) do
    new_state = %{state | fairness_counters: %{}}
    interval = state.config.fairness_window * 100
    Process.send_after(self(), :fairness_reset, interval)
    {:noreply, new_state}
  end

  # Private implementation

  defp enqueue_activation(state, activation) do
    total_queued = state.queues
    |> Map.values()
    |> Enum.map(&:queue.len/1)
    |> Enum.sum()

    if total_queued >= state.config.max_queue_depth do
      {:error, :queue_full}
    else
      salience = calculate_effective_salience(activation, state)
      queue = Map.get(state.queues, salience, :queue.new())
      new_queue = :queue.in(activation, queue)
      new_queues = Map.put(state.queues, salience, new_queue)

      new_state = %{state | queues: new_queues}
      |> update_stats(:enqueued)

      {:ok, new_state}
    end
  end

  defp reprioritize_activation(state, activation_id, new_salience) do
    # Find and remove activation from current queue
    case find_and_remove_activation(state.queues, activation_id) do
      {:ok, activation, new_queues} ->
        # Update salience and re-enqueue
        updated_activation = %{activation | salience: new_salience}
        queue = Map.get(new_queues, new_salience, :queue.new())
        final_queue = :queue.in(updated_activation, queue)
        final_queues = Map.put(new_queues, new_salience, final_queue)

        {:ok, %{state | queues: final_queues}}

      {:error, :not_found} = error ->
        error
    end
  end

  defp take_next_activation(state) do
    if map_size(state.active) >= state.config.max_active do
      {:error, :empty}
    else
      case find_next_activation(state) do
        {:ok, activation, new_queues} ->
          started_activation = Activation.mark_started(activation)
          new_active = Map.put(state.active, activation.id, started_activation)
          new_state = %{state | queues: new_queues, active: new_active}

          {:ok, started_activation, new_state}

        {:error, :empty} = error ->
          error
      end
    end
  end

  defp find_next_activation(state) do
    salience_levels = state.queues
    |> Map.keys()
    |> Enum.sort(:desc)

    find_next_with_fairness(state, salience_levels)
  end

  defp find_next_with_fairness(state, [salience | rest]) do
    queue = Map.get(state.queues, salience)

    case :queue.out(queue) do
      {{:value, activation}, new_queue} ->
        # Check fairness constraints
        if should_skip_for_fairness?(state, activation) do
          # Re-enqueue and try next
          requeued = :queue.in(activation, new_queue)
          new_queues = Map.put(state.queues, salience, requeued)
          new_state = %{state | queues: new_queues}
          find_next_with_fairness(new_state, rest ++ [salience])
        else
          # Take this activation
          final_queues = if :queue.is_empty(new_queue) do
            Map.delete(state.queues, salience)
          else
            Map.put(state.queues, salience, new_queue)
          end

          {:ok, activation, final_queues}
        end

      {:empty, _} ->
        find_next_with_fairness(state, rest)
    end
  end

  defp find_next_with_fairness(_state, []) do
    {:error, :empty}
  end

  defp should_skip_for_fairness?(state, activation) do
    ks_count = Map.get(state.fairness_counters, activation.ks_id, 0)
    fairness_window = state.config.fairness_window

    # Skip if this KS has had more than its fair share recently
    ks_count > fairness_window / max(map_size(state.fairness_counters), 1)
  end

  defp calculate_effective_salience(activation, state) do
    base_salience = activation.salience

    # Apply staleness boost
    queue_time_ms = System.system_time(:millisecond) - DateTime.to_unix(activation.started_at || DateTime.utc_now(), :millisecond)

    staleness_boost = if queue_time_ms > state.config.starvation_threshold_ms do
      state.config.salience_boost
    else
      0
    end

    # Apply fairness penalty
    ks_count = Map.get(state.fairness_counters, activation.ks_id, 0)
    fairness_penalty = min(ks_count, state.config.salience_boost)

    max(0, base_salience + staleness_boost - fairness_penalty)
  end

  defp find_and_remove_activation(queues, activation_id) do
    Enum.reduce_while(queues, {:error, :not_found}, fn {salience, queue}, acc ->
      case find_and_remove_from_queue(queue, activation_id) do
        {:ok, activation, new_queue} ->
          new_queues = if :queue.is_empty(new_queue) do
            Map.delete(queues, salience)
          else
            Map.put(queues, salience, new_queue)
          end

          {:halt, {:ok, activation, new_queues}}

        {:error, :not_found} ->
          {:cont, acc}
      end
    end)
  end

  defp find_and_remove_from_queue(queue, activation_id) do
    queue_list = :queue.to_list(queue)

    case Enum.find_index(queue_list, &(&1.id == activation_id)) do
      nil ->
        {:error, :not_found}

      index ->
        {activation, remaining} = List.pop_at(queue_list, index)
        new_queue = :queue.from_list(remaining)
        {:ok, activation, new_queue}
    end
  end

  defp check_starvation(state) do
    now = System.system_time(:millisecond)
    threshold = state.config.starvation_threshold_ms

    # Check all queued activations for starvation
    new_queues = Map.new(state.queues, fn {salience, queue} ->
      new_queue = :queue.map(fn activation ->
        queue_time = now - DateTime.to_unix(activation.started_at || DateTime.utc_now(), :millisecond)

        if queue_time > threshold do
          # Boost salience for starved activation
          %{activation | salience: activation.salience + state.config.salience_boost}
        else
          activation
        end
      end, queue)

      {salience, new_queue}
    end)

    %{state | queues: new_queues}
  end

  defp maybe_retry_activation(state, activation, reason) do
    # Simple retry logic - could be more sophisticated
    max_retries = 3

    if activation.attempt < max_retries and reason in [:timeout, :temporary_failure] do
      retried_activation = Activation.retry(activation)
      enqueue_activation(state, retried_activation)
      |> case do
        {:ok, new_state} -> new_state
        {:error, _} -> state
      end
    else
      state
    end
  end

  defp update_stats(state, metric) do
    new_stats = Map.update(state.stats, metric, 1, &(&1 + 1))
    %{state | stats: new_stats}
  end

  defp update_fairness_counter(state, ks_id, increment) do
    new_counters = Map.update(state.fairness_counters, ks_id, increment, &(&1 + increment))
    %{state | fairness_counters: new_counters}
  end

  defp emit_event(type, activation_id, metadata) do
    event = Event.new(type, Map.put(metadata, :activation_id, activation_id))

    # Emit to PubSub
    Phoenix.PubSub.broadcast(
      PrismaticWeb.PubSub,
      "prismatic:blackboard:agenda",
      {:agenda_event, event}
    )

    # Emit telemetry
    :telemetry.execute(
      [:prismatic, :blackboard, :agenda],
      %{count: 1},
      Map.put(metadata, :event_type, type)
    )
  end
end