defmodule Prismatic.Simulation.Reducer do
  @moduledoc """
  Applies events to state, one at a time, in strict sequence order.

  The reducer is the single place where an event mutates state. It enforces the
  structural invariants of the event stream before delegating domain application
  to the scenario:

    * the event must belong to the target simulation,
    * the event sequence must be exactly `state.sequence + 1` (no gaps, no
      duplicates, no out-of-order application),
    * the event `schema_version` must be supported (unknown versions fail loudly),
    * `logical_time` must not move backwards.

  Kernel-reserved lifecycle events (see `Prismatic.Simulation.Lifecycle`) are
  applied by the reducer itself; every other event type is delegated to
  `scenario.apply_event/2`. After successful application the reducer stamps the
  new `sequence`, `logical_time` and — when the event carries one — `rng_state`.

  Corrupt or malformed history fails explicitly; events are never silently
  skipped.
  """

  alias Prismatic.Simulation.Error
  alias Prismatic.Simulation.Event
  alias Prismatic.Simulation.Lifecycle
  alias Prismatic.Simulation.State

  @doc """
  Apply a single event to the state under the given scenario.
  """
  @spec apply(State.t(), Event.t(), module()) ::
          {:ok, State.t()} | {:error, Error.t()}
  def apply(%State{} = state, %Event{} = event, scenario) when is_atom(scenario) do
    with :ok <- check_simulation(state, event),
         :ok <- check_sequence(state, event),
         :ok <- check_version(event),
         :ok <- check_logical_time(state, event),
         {:ok, applied} <- do_apply(state, event, scenario) do
      {:ok, stamp(applied, event)}
    end
  end

  @doc """
  Apply a list of events in order, stopping at the first failure.
  """
  @spec apply_many(State.t(), [Event.t()], module()) ::
          {:ok, State.t()} | {:error, Error.t()}
  def apply_many(%State{} = state, events, scenario) when is_list(events) do
    Enum.reduce_while(events, {:ok, state}, fn event, {:ok, acc} ->
      case __MODULE__.apply(acc, event, scenario) do
        {:ok, next} -> {:cont, {:ok, next}}
        {:error, _} = err -> {:halt, err}
      end
    end)
  end

  # --- checks ------------------------------------------------------------

  defp check_simulation(%State{simulation_id: sid}, %Event{simulation_id: sid}), do: :ok

  defp check_simulation(%State{simulation_id: sid}, %Event{simulation_id: eid}) do
    {:error,
     Error.new(:invalid_simulation, "event belongs to a different simulation", %{
       state_simulation_id: sid,
       event_simulation_id: eid
     })}
  end

  defp check_sequence(%State{sequence: seq}, %Event{sequence: next}) when next == seq + 1, do: :ok

  defp check_sequence(%State{sequence: seq}, %Event{sequence: next}) do
    {:error,
     Error.new(:event_sequence_gap, "event sequence is not contiguous with state", %{
       expected: seq + 1,
       actual: next
     })}
  end

  defp check_version(%Event{schema_version: v}) do
    if v == Event.schema_version() do
      :ok
    else
      {:error,
       Error.new(:unsupported_event_version, "unsupported event schema version", %{
         version: v,
         supported: Event.schema_version()
       })}
    end
  end

  defp check_logical_time(%State{logical_time: current}, %Event{logical_time: t}) do
    if t >= current do
      :ok
    else
      {:error,
       Error.new(:event_application_failed, "logical time must not move backwards", %{
         current: current,
         event: t
       })}
    end
  end

  # --- application -------------------------------------------------------

  defp do_apply(state, %Event{type: type} = event, scenario) do
    if Lifecycle.reserved_event_type?(type) do
      apply_lifecycle(state, event)
    else
      apply_domain(state, event, scenario)
    end
  end

  defp apply_lifecycle(%State{} = state, %Event{type: type}) do
    target = Lifecycle.status_for_event(type)

    cond do
      # The very first genesis event may set the initial status directly.
      state.status == target ->
        {:ok, state}

      Lifecycle.allowed?(state.status, target) ->
        {:ok, %State{state | status: target}}

      true ->
        {:error,
         Error.new(:invalid_transition, "illegal lifecycle transition", %{
           from: state.status,
           to: target
         })}
    end
  end

  defp apply_domain(state, event, scenario) do
    case scenario.apply_event(state, event) do
      {:ok, %State{} = next} ->
        {:ok, next}

      {:error, reason} ->
        {:error,
         Error.new(:event_application_failed, "scenario failed to apply event", %{
           event_type: event.type,
           reason: inspect(reason)
         })}

      other ->
        {:error,
         Error.new(:event_application_failed, "scenario apply_event returned an invalid value", %{
           returned: inspect(other)
         })}
    end
  rescue
    # A scenario with no apply_event/2 clause for this event type raised instead
    # of returning, and the `other ->` branch above only catches returned values.
    #
    # That case is not hypothetical: event streams outlive the code that wrote
    # them, so replaying history containing a type the scenario has since
    # renamed or dropped would crash the caller — while the moduledoc promises
    # corrupt history "fails explicitly" and apply_many/3 is specced to return
    # {:error, Error.t()}.
    #
    # The rescue is pinned to the boundary call itself: a FunctionClauseError
    # raised anywhere INSIDE the scenario's own logic still propagates, because
    # swallowing it would hide a real scenario bug behind a kernel error.
    e in FunctionClauseError ->
      if e.module == scenario and e.function == :apply_event and e.arity == 2 do
        {:error,
         Error.new(:event_application_failed, "scenario has no clause for this event type", %{
           event_type: event.type,
           scenario: inspect(scenario)
         })}
      else
        reraise e, __STACKTRACE__
      end
  end

  defp stamp(%State{} = state, %Event{} = event) do
    %State{
      state
      | sequence: event.sequence,
        logical_time: max(state.logical_time, event.logical_time),
        rng_state: event.rng_state || state.rng_state
    }
  end
end
