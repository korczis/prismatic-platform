defmodule Prismatic.Simulation.Engine do
  @moduledoc """
  The pure deterministic execution core.

  `execute/3` runs a single scenario command through the fixed pipeline and, on
  success, returns the new state together with the emitted events. It performs
  **no I/O and no persistence** — duplicate-command detection and event
  appending are the responsibility of the caller (see `Prismatic.Simulation`),
  which owns the event stream.

  Pipeline:

      identity → lifecycle gate → expected-sequence → authorize → validate →
      decide → build events → apply → validate resulting state → hash

  If any stage fails, `execute/3` returns `{:error, Error.t}` and the input state
  is left untouched (there is no partial mutation — the function is pure).

  ## RNG threading

  `decide/3` receives `state.rng_state` and returns the advanced RNG state. Every
  event emitted for the command carries that advanced `rng_state` so that replay,
  which never calls `decide/3`, still reconstructs randomness exactly.
  """

  alias Prismatic.Simulation.Command
  alias Prismatic.Simulation.Error
  alias Prismatic.Simulation.Event
  alias Prismatic.Simulation.Ids
  alias Prismatic.Simulation.Lifecycle
  alias Prismatic.Simulation.Reducer
  alias Prismatic.Simulation.RNG
  alias Prismatic.Simulation.State
  alias Prismatic.Simulation.StateHash

  @type execution_metadata :: %{state_hash: StateHash.t(), event_count: non_neg_integer()}

  @doc """
  Execute a scenario command deterministically.
  """
  @spec execute(State.t(), Command.t(), module()) ::
          {:ok, State.t(), [Event.t()], execution_metadata()} | {:error, Error.t()}
  def execute(%State{} = state, %Command{} = command, scenario) when is_atom(scenario) do
    with :ok <- check_identity(state, command),
         :ok <- check_running(state),
         :ok <- check_reserved_type(command),
         :ok <- check_expected_sequence(state, command),
         :ok <- authorize(state, command, scenario),
         :ok <- validate_command(state, command, scenario),
         {:ok, event_datas, new_rng} <- decide(state, command, scenario),
         {:ok, events} <- build_events(state, command, event_datas, new_rng),
         {:ok, new_state} <- Reducer.apply_many(state, events, scenario),
         :ok <- validate_state(new_state, scenario) do
      meta = %{state_hash: StateHash.compute(new_state), event_count: length(events)}
      {:ok, new_state, events, meta}
    end
  end

  # --- pipeline stages ---------------------------------------------------

  defp check_identity(%State{simulation_id: sid}, %Command{simulation_id: sid}), do: :ok

  defp check_identity(%State{simulation_id: sid}, %Command{simulation_id: cid}) do
    {:error,
     Error.new(:invalid_simulation, "command targets a different simulation", %{
       state_simulation_id: sid,
       command_simulation_id: cid
     })}
  end

  defp check_running(%State{status: :running}), do: :ok

  defp check_running(%State{status: status}) do
    {:error,
     Error.new(:invalid_transition, "commands are only accepted while running", %{status: status})}
  end

  defp check_reserved_type(%Command{type: type}) do
    if Lifecycle.reserved_event_type?(reserved_alias(type)) do
      {:error,
       Error.new(:invalid_command, "command type collides with a reserved lifecycle event", %{
         type: type
       })}
    else
      :ok
    end
  end

  # Command types are compared against reserved lifecycle *event* atoms only when
  # they are atoms; string command types can never collide.
  defp reserved_alias(type) when is_atom(type), do: type
  defp reserved_alias(_type), do: :__non_atom__

  defp check_expected_sequence(_state, %Command{expected_sequence: nil}), do: :ok

  defp check_expected_sequence(%State{sequence: seq}, %Command{expected_sequence: seq}), do: :ok

  defp check_expected_sequence(%State{sequence: seq}, %Command{expected_sequence: expected}) do
    {:error,
     Error.new(:stale_sequence, "expected sequence does not match current state", %{
       expected: expected,
       actual: seq
     })}
  end

  defp authorize(state, command, scenario) do
    if function_exported?(scenario, :authorize_command, 2) do
      normalize(scenario.authorize_command(state, command), :unauthorized_command, "unauthorized")
    else
      :ok
    end
  end

  defp validate_command(state, command, scenario) do
    normalize(scenario.validate_command(state, command), :invalid_command, "invalid command")
  end

  defp decide(state, command, scenario) do
    case scenario.decide(state, command, state.rng_state) do
      {:ok, event_datas, %RNG.State{} = new_rng} when is_list(event_datas) ->
        {:ok, event_datas, new_rng}

      {:error, reason} ->
        {:error,
         Error.new(:decision_failed, "scenario decision failed", %{reason: inspect(reason)})}

      other ->
        {:error,
         Error.new(:decision_failed, "scenario decide/3 returned an invalid value", %{
           returned: inspect(other)
         })}
    end
  end

  defp validate_state(state, scenario) do
    if function_exported?(scenario, :validate_state, 1) do
      normalize(
        scenario.validate_state(state),
        :event_application_failed,
        "invalid resulting state"
      )
    else
      :ok
    end
  end

  # --- event construction ------------------------------------------------

  defp build_events(state, command, event_datas, new_rng) do
    event_datas
    |> Enum.with_index(1)
    |> Enum.reduce_while({:ok, []}, fn {data, offset}, {:ok, acc} ->
      sequence = state.sequence + offset

      attrs = %{
        id: Ids.event_id(state.simulation_id, sequence),
        simulation_id: state.simulation_id,
        sequence: sequence,
        type: Map.fetch!(data, :type),
        # Events stay at the current logical time unless the scenario explicitly
        # advances it; this keeps logical time monotonic regardless of the
        # command's own `logical_time` (which is intent metadata only).
        logical_time: Map.get(data, :logical_time, state.logical_time),
        actor_id: Map.get(data, :actor_id, command.actor_id),
        payload: Map.get(data, :payload, %{}),
        metadata: Map.get(data, :metadata, %{}),
        command_id: command.id,
        causation_id: command.id,
        correlation_id: Map.get(command.metadata, :correlation_id),
        rng_state: new_rng
      }

      case Event.new(attrs) do
        {:ok, event} -> {:cont, {:ok, [event | acc]}}
        {:error, _} = err -> {:halt, err}
      end
    end)
    |> case do
      {:ok, reversed} -> {:ok, Enum.reverse(reversed)}
      {:error, _} = err -> err
    end
  rescue
    e in KeyError ->
      {:error,
       Error.new(:decision_failed, "event description missing required :type key", %{
         reason: Exception.message(e)
       })}
  end

  # --- helpers -----------------------------------------------------------

  defp normalize(:ok, _type, _default), do: :ok

  defp normalize({:error, %Error{} = err}, _type, _default), do: {:error, err}

  defp normalize({:error, reason}, type, default) do
    {:error, Error.new(type, default, %{reason: inspect(reason)})}
  end

  defp normalize(other, type, default) do
    {:error, Error.new(type, default, %{returned: inspect(other)})}
  end
end
