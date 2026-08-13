defmodule Prismatic.Simulation.EventStream.InMemory do
  @moduledoc """
  ETS-backed in-memory `Prismatic.Simulation.EventStream` adapter for tests and
  local domain experimentation.

  Each call to `new/0` allocates a **fresh, private** ETS table, so instances are
  isolated per test and there is no process-global shared state that could make
  tests race. The handle is a `%__MODULE__{}` wrapping the table id.

  Key layout (single `:set` table):

    * `{:event, sim_id, seq}` → `%Event{}`
    * `{:cmd, sim_id, command_id}` → `true`
    * `{:latest, sim_id}` → last committed sequence

  ## Single writer per store

  This adapter is **single-writer**. `append/4` reads `latest_sequence`, runs the
  expected-sequence, contiguity and duplicate-command checks, and only then
  performs its `:ets.insert` calls. Those steps are not one atomic operation and
  there is no lock or compare-and-swap around them, so two concurrent appends
  carrying the same `expected_sequence` can both pass every check before either
  commits — and the second write then overwrites the first writer's events
  instead of being rejected with `:stale_sequence`. That is silent event loss.

  This is a deliberate limitation, not an oversight. The kernel's usage model is
  a caller-threaded `Instance` with no shared process, so a store has one writer
  by construction, and paying for serialization here would buy nothing. A
  concurrent wrapper (a GenServer owning the store, or a database-backed adapter
  with a real transaction) must supply that serialization itself; it must not
  assume this adapter provides it.

  `EventStreamContract` will not catch a violation of this: it is sequential, as
  a shared contract must be when adapters differ in exactly this property.
  """

  @behaviour Prismatic.Simulation.EventStream

  alias Prismatic.Simulation.Error
  alias Prismatic.Simulation.Event

  @type t :: %__MODULE__{tid: :ets.tid()}
  defstruct [:tid]

  @doc "Allocate a fresh, isolated in-memory event stream."
  @spec new() :: {:ok, t()}
  def new do
    tid = :ets.new(:simulation_events, [:set, :public, read_concurrency: false])
    {:ok, %__MODULE__{tid: tid}}
  end

  @impl true
  def latest_sequence(%__MODULE__{tid: tid}, sim_id) do
    case :ets.lookup(tid, {:latest, sim_id}) do
      [{_key, seq}] -> {:ok, seq}
      [] -> {:ok, 0}
    end
  end

  @impl true
  def command_seen?(%__MODULE__{tid: tid}, sim_id, command_id) do
    command_id != nil and :ets.member(tid, {:cmd, sim_id, command_id})
  end

  @impl true
  def append(%__MODULE__{} = store, sim_id, expected_sequence, events)
      when is_list(events) do
    {:ok, current} = latest_sequence(store, sim_id)

    with :ok <- check_expected(current, expected_sequence),
         :ok <- check_contiguous(current, sim_id, events),
         :ok <- check_no_duplicate_command(store, sim_id, events) do
      commit(store, sim_id, events)
    end
  end

  @impl true
  def load(%__MODULE__{tid: tid}, sim_id, from_sequence) do
    match = [
      {{{:event, sim_id, :"$1"}, :"$2"}, [{:>=, :"$1", from_sequence}], [:"$2"]}
    ]

    events =
      tid
      |> :ets.select(match)
      |> Enum.sort_by(& &1.sequence)

    {:ok, events}
  end

  # --- internals ---------------------------------------------------------

  defp check_expected(current, current), do: :ok

  defp check_expected(current, expected) do
    {:error,
     Error.new(:stale_sequence, "append expected_sequence does not match stream head", %{
       expected: expected,
       actual: current
     })}
  end

  defp check_contiguous(current, sim_id, events) do
    events
    |> Enum.with_index(1)
    |> Enum.reduce_while(:ok, fn {%Event{} = ev, offset}, :ok ->
      cond do
        ev.simulation_id != sim_id ->
          {:halt,
           {:error,
            Error.new(:invalid_simulation, "event belongs to a different simulation", %{
              expected: sim_id,
              actual: ev.simulation_id
            })}}

        ev.sequence != current + offset ->
          {:halt,
           {:error,
            Error.new(:event_sequence_gap, "appended events are not contiguous", %{
              expected: current + offset,
              actual: ev.sequence
            })}}

        true ->
          {:cont, :ok}
      end
    end)
  end

  defp check_no_duplicate_command(store, sim_id, events) do
    duplicate =
      events
      |> Enum.map(& &1.command_id)
      |> Enum.reject(&is_nil/1)
      |> Enum.uniq()
      |> Enum.find(&command_seen?(store, sim_id, &1))

    case duplicate do
      nil ->
        :ok

      command_id ->
        {:error,
         Error.new(:duplicate_command, "command already committed to the stream", %{
           command_id: command_id
         })}
    end
  end

  defp commit(%__MODULE__{tid: tid} = store, sim_id, []) do
    _ = store
    _ = sim_id
    _ = tid
    {:ok, []}
  end

  defp commit(%__MODULE__{tid: tid}, sim_id, events) do
    Enum.each(events, fn %Event{} = ev ->
      :ets.insert(tid, {{:event, sim_id, ev.sequence}, ev})

      if ev.command_id != nil do
        :ets.insert(tid, {{:cmd, sim_id, ev.command_id}, true})
      end
    end)

    last = List.last(events)
    :ets.insert(tid, {{:latest, sim_id}, last.sequence})
    {:ok, events}
  end
end
