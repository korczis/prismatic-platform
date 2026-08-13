defmodule Prismatic.SimulationTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation
  alias Prismatic.Simulation.Command
  alias Prismatic.Simulation.CounterScenario
  alias Prismatic.Simulation.StateHash

  # Event stores that report what they were asked to do, so a test can assert
  # on writes that did or did not happen. Both delegate reads to the real
  # in-memory adapter so an instance stays usable.
  defmodule RecordingStore do
    @moduledoc false
    @behaviour Prismatic.Simulation.EventStream

    alias Prismatic.Simulation.EventStream.InMemory

    defstruct [:inner, :log]

    def new do
      {:ok, inner} = InMemory.new()
      {:ok, %__MODULE__{inner: inner, log: :ets.new(:append_log, [:duplicate_bag, :public])}}
    end

    def appends(%__MODULE__{log: log}), do: :ets.tab2list(log)

    @impl true
    def append(%__MODULE__{inner: inner, log: log}, sim_id, expected, events) do
      :ets.insert(log, {:append, sim_id, expected, length(events)})
      InMemory.append(inner, sim_id, expected, events)
    end

    @impl true
    def load(%__MODULE__{inner: inner}, sim_id, from), do: InMemory.load(inner, sim_id, from)

    @impl true
    def latest_sequence(%__MODULE__{inner: inner}, sim_id),
      do: InMemory.latest_sequence(inner, sim_id)

    @impl true
    def command_seen?(%__MODULE__{inner: inner}, sim_id, cmd_id),
      do: InMemory.command_seen?(inner, sim_id, cmd_id)
  end

  defmodule FailingAppendStore do
    @moduledoc false
    @behaviour Prismatic.Simulation.EventStream

    alias Prismatic.Simulation.Error
    alias Prismatic.Simulation.EventStream.InMemory

    defstruct [:inner, :armed]

    # Starts healthy so create_simulation/2 can append its genesis events, then
    # arm/1 makes every later append fail.
    def new do
      {:ok, inner} = InMemory.new()
      armed = :ets.new(:armed, [:set, :public])
      :ets.insert(armed, {:armed?, false})
      {:ok, %__MODULE__{inner: inner, armed: armed}}
    end

    def arm(%__MODULE__{armed: armed}), do: :ets.insert(armed, {:armed?, true})

    @impl true
    def append(%__MODULE__{inner: inner, armed: armed}, sim_id, expected, events) do
      case :ets.lookup(armed, :armed?) do
        [{:armed?, true}] ->
          {:error, Error.new(:persistence_failure, "store is down", %{})}

        _ ->
          InMemory.append(inner, sim_id, expected, events)
      end
    end

    @impl true
    def load(%__MODULE__{inner: inner}, sim_id, from), do: InMemory.load(inner, sim_id, from)

    @impl true
    def latest_sequence(%__MODULE__{inner: inner}, sim_id),
      do: InMemory.latest_sequence(inner, sim_id)

    @impl true
    def command_seen?(%__MODULE__{inner: inner}, sim_id, cmd_id),
      do: InMemory.command_seen?(inner, sim_id, cmd_id)
  end

  defp new_sim(opts \\ []) do
    {:ok, sim} = Simulation.create_simulation(CounterScenario, Keyword.merge([seed: 1], opts))
    sim
  end

  defp run(sim, commands) do
    commands
    |> Enum.with_index(1)
    |> Enum.reduce(sim, fn {attrs, i}, acc ->
      {:ok, next, _events} = Simulation.execute(acc, Map.put_new(attrs, :id, "c#{i}"))
      next
    end)
  end

  test "create starts a running simulation with genesis events" do
    sim = new_sim()
    assert sim.simulation.status == :running
    assert sim.state.sequence == 2
    assert sim.state.data == %{counter: 0, draws: []}
  end

  test "a valid command emits events and advances state" do
    sim = new_sim()
    {:ok, sim, events} = Simulation.execute(sim, %{id: "c1", type: :increment, payload: %{by: 3}})

    assert [%{type: :counter_incremented, sequence: 3}] = events
    assert sim.state.data.counter == 3
    assert sim.state.sequence == 3
  end

  test "same seed and command sequence produce the same final state hash" do
    commands = [
      %{type: :increment},
      %{type: :draw_random_integer, payload: %{min: 1, max: 100}},
      %{type: :advance_time, payload: %{by: 5}},
      %{type: :decrement}
    ]

    a = run(new_sim(seed: 77), commands)
    b = run(new_sim(seed: 77), commands)
    assert StateHash.equal?(Simulation.state_hash(a), Simulation.state_hash(b))
  end

  test "different seeds diverge on random draws" do
    commands = [%{type: :draw_random_integer, payload: %{min: 1, max: 1_000_000}}]
    a = run(new_sim(seed: 1), commands)
    b = run(new_sim(seed: 2), commands)
    refute a.state.data.draws == b.state.data.draws
  end

  test "an invalid command does not mutate state or the stream" do
    sim = new_sim()
    {mod, handle} = sim.event_store
    {:ok, before_seq} = mod.latest_sequence(handle, sim.simulation.id)

    assert {:error, err} = Simulation.execute(sim, %{id: "c1", type: :nonsense})
    assert err.type == :invalid_command

    assert {:ok, ^before_seq} = mod.latest_sequence(handle, sim.simulation.id)
  end

  test "a duplicate command id is rejected without emitting new events" do
    sim = new_sim()
    {:ok, sim, _} = Simulation.execute(sim, %{id: "dup", type: :increment})

    assert {:error, err} = Simulation.execute(sim, %{id: "dup", type: :increment})
    assert err.type == :duplicate_command
    assert sim.state.data.counter == 1
  end

  test "a stale expected_sequence is rejected" do
    sim = new_sim()

    {:ok, command} =
      Command.new(%{
        id: "c1",
        simulation_id: sim.simulation.id,
        type: :increment,
        expected_sequence: 999
      })

    assert {:error, err} = Simulation.execute(sim, command)
    assert err.type == :stale_sequence
  end

  test "a command for a different simulation is rejected" do
    sim = new_sim()

    {:ok, command} =
      Command.new(%{id: "c1", simulation_id: "some-other-sim", type: :increment})

    assert {:error, err} = Simulation.execute(sim, command)
    assert err.type == :invalid_simulation
  end

  test "full replay reconstructs the current state" do
    sim = run(new_sim(), [%{type: :increment}, %{type: :increment}, %{type: :decrement}])

    {:ok, replayed} = Simulation.replay(sim)
    assert StateHash.equal?(StateHash.compute(replayed), Simulation.state_hash(sim))
    assert replayed.data.counter == 1
  end

  test "bounded replay reconstructs intermediate state" do
    sim = run(new_sim(), [%{type: :increment}, %{type: :increment}, %{type: :increment}])
    # genesis occupies sequences 1..2; first increment is sequence 3.
    {:ok, at_three} = Simulation.replay_to(sim, 3)
    assert at_three.data.counter == 1
    assert at_three.sequence == 3
  end

  test "snapshot plus event suffix equals full replay" do
    sim = run(new_sim(), [%{type: :increment}, %{type: :increment}])
    {:ok, _snap, sim} = Simulation.create_snapshot(sim)
    {:ok, sim, _} = Simulation.execute(sim, %{id: "suffix", type: :increment})

    {:ok, replayed} = Simulation.replay(sim)
    assert replayed.data.counter == 3
    assert StateHash.equal?(StateHash.compute(replayed), Simulation.state_hash(sim))
  end

  test "lifecycle transitions are event-driven and gated" do
    sim = new_sim()

    {:ok, paused} = Simulation.pause(sim)
    assert paused.state.status == :paused
    assert {:error, err} = Simulation.execute(paused, %{id: "c1", type: :increment})
    assert err.type == :invalid_transition

    {:ok, resumed} = Simulation.resume(paused)
    assert resumed.state.status == :running
    {:ok, resumed, _} = Simulation.execute(resumed, %{id: "c1", type: :increment})
    assert resumed.state.data.counter == 1

    {:ok, completed} = Simulation.complete(resumed)
    assert completed.state.status == :completed
    assert {:error, terminal} = Simulation.complete(completed)
    assert terminal.type == :invalid_transition
  end

  test "lifecycle transitions survive replay" do
    sim = new_sim()
    {:ok, sim} = Simulation.pause(sim)
    {:ok, sim} = Simulation.resume(sim)

    {:ok, replayed} = Simulation.replay(sim)
    assert replayed.status == :running
  end

  # transition/3 applies the lifecycle event to state BEFORE appending it, so a
  # refused transition can never leave a persisted event that no Instance
  # reflects. Under the old order the append landed first; the window was
  # unreachable only because Lifecycle.allowed?/2 was checked with identical
  # inputs immediately before both calls — an invariant held by two call sites
  # staying in step, which is what these tests replace with an observable one.
  describe "a failed lifecycle transition persists nothing" do
    # The store must be bound at creation: create_simulation/2 appends the two
    # genesis lifecycle events through it, so swapping a fresh store in
    # afterwards would leave the instance's sequence ahead of the store's.
    defp sim_with_store(store_mod, store_handle) do
      new_sim(event_store: {store_mod, store_handle})
    end

    test "an illegal transition never reaches the event store" do
      {:ok, store} = RecordingStore.new()
      sim = sim_with_store(RecordingStore, store)

      {:ok, completed} = Simulation.complete(sim)
      before = length(RecordingStore.appends(store))

      # :completed is terminal — resuming it is refused.
      assert {:error, %{type: :invalid_transition}} = Simulation.resume(completed)

      assert length(RecordingStore.appends(store)) == before,
             "a refused transition must not append"
    end

    test "an append failure leaves the instance completely unchanged" do
      {:ok, store} = FailingAppendStore.new()
      sim = sim_with_store(FailingAppendStore, store)
      FailingAppendStore.arm(store)

      assert {:error, %{type: :persistence_failure}} = Simulation.pause(sim)

      # The caller keeps its original instance: nothing partially advanced.
      assert sim.state.status == :running
      assert sim.simulation.status == :running
    end

    test "the store's sequence does not advance when a transition is refused" do
      {:ok, store} = RecordingStore.new()
      sim = sim_with_store(RecordingStore, store)

      {:ok, completed} = Simulation.complete(sim)
      {:ok, seq_after_complete} = RecordingStore.latest_sequence(store, completed.simulation.id)

      assert {:error, _} = Simulation.resume(completed)

      assert {:ok, ^seq_after_complete} =
               RecordingStore.latest_sequence(store, completed.simulation.id)
    end

    test "a successful transition does append exactly one event" do
      {:ok, store} = RecordingStore.new()
      sim = sim_with_store(RecordingStore, store)

      before = length(RecordingStore.appends(store))
      assert {:ok, paused} = Simulation.pause(sim)

      assert length(RecordingStore.appends(store)) == before + 1
      assert paused.state.status == :paused
    end
  end
end
