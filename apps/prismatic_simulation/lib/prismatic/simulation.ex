defmodule Prismatic.Simulation do
  @moduledoc """
  Deterministic institutional simulation kernel — public API.

  This is the scenario-neutral foundation for deterministic, event-sourced
  simulations. It provides commands, events, an explicit RNG, replay, snapshots
  and branching, with strict validation and full auditability. It contains **no**
  domain concepts (no officers, incidents, factions, LLMs, or UI) — those are
  supplied by scenario modules implementing `Prismatic.Simulation.Scenario`.

  ## Determinism guarantee

  Given the same scenario code version, the same seed, and the same ordered
  command sequence, the kernel produces the same events, in the same order, with
  the same payloads, yielding the same final state hash.

  ## Threading model

  Everything is a plain value. `create_simulation/2` returns an
  `t:Prismatic.Simulation.Instance.t/0` that the caller threads through
  `execute/2`, `pause/1`, `branch/3`, etc. There is no global process and no
  hidden state, so simulations are isolated by construction.

  ## Store adapters

  Persistence is pluggable via the `Prismatic.Simulation.EventStream` and
  `Prismatic.Simulation.SnapshotStore` behaviours. This prompt ships the
  in-memory adapters; an Ecto adapter is a later concern. Pass
  `:event_store`/`:snapshot_store` (`{module, handle}`) to `create_simulation/2`
  to override the defaults.

  ## Example

      defmodule MyScenario do
        @behaviour Prismatic.Simulation.Scenario
        alias Prismatic.Simulation.State

        @impl true
        def initial_state(_config, rng), do: {:ok, State.new("pending", rng, %{counter: 0})}
        @impl true
        def validate_command(_state, _command), do: :ok
        @impl true
        def decide(_state, _command, rng), do: {:ok, [%{type: :ticked, payload: %{}}], rng}
        @impl true
        def apply_event(state, _event),
          do: {:ok, %{state | data: Map.update!(state.data, :counter, &(&1 + 1))}}
      end

      {:ok, sim} = Prismatic.Simulation.create_simulation(MyScenario, seed: 1)
      {:ok, sim, _events} = Prismatic.Simulation.execute(sim, %{id: "c1", type: :tick})
  """

  alias Prismatic.Simulation.Branch
  alias Prismatic.Simulation.Command
  alias Prismatic.Simulation.Engine
  alias Prismatic.Simulation.Error
  alias Prismatic.Simulation.Instance
  alias Prismatic.Simulation.Lifecycle
  alias Prismatic.Simulation.Reducer
  alias Prismatic.Simulation.Replay
  alias Prismatic.Simulation.Simulation, as: Meta
  alias Prismatic.Simulation.Snapshot
  alias Prismatic.Simulation.State
  alias Prismatic.Simulation.StateHash

  @default_event_store Prismatic.Simulation.EventStream.InMemory
  @default_snapshot_store Prismatic.Simulation.SnapshotStore.InMemory

  @doc """
  Create and start a simulation for the given scenario module.

  Options:

    * `:config` — scenario configuration map (default `%{}`)
    * `:seed` — deterministic RNG seed (default `0`)
    * `:id` — explicit simulation id (default: derived from scenario id + seed)
    * `:scenario_id` — logical scenario id for provenance (default: the module)
    * `:snapshot_every` — auto-snapshot every N committed events (default: off)
    * `:event_store` / `:snapshot_store` — `{module, handle}` adapter overrides

  On success the simulation is `:running` (genesis emits `:simulation_initialized`
  then `:simulation_started`).
  """
  @spec create_simulation(module(), keyword()) :: {:ok, Instance.t()} | {:error, Error.t()}
  def create_simulation(scenario, opts \\ []) when is_atom(scenario) and is_list(opts) do
    config = Keyword.get(opts, :config, %{})
    seed = Keyword.get(opts, :seed, 0)
    scenario_id = Keyword.get(opts, :scenario_id, scenario)
    sim_id = Keyword.get(opts, :id) || Prismatic.Simulation.Ids.simulation_id(scenario_id, seed)
    {es_mod, es_handle} = resolve_store(opts, :event_store, @default_event_store)
    {ss_mod, ss_handle} = resolve_store(opts, :snapshot_store, @default_snapshot_store)

    with {:ok, genesis} <- Replay.genesis_state(scenario, config, seed, sim_id) do
      rng = genesis.rng_state
      lt = genesis.logical_time

      events = [
        lifecycle_event(sim_id, 1, :simulation_initialized, lt, rng),
        lifecycle_event(sim_id, 2, :simulation_started, lt, rng)
      ]

      with {:ok, _} <- es_mod.append(es_handle, sim_id, 0, events),
           {:ok, state} <- Reducer.apply_many(genesis, events, scenario) do
        meta = %Meta{
          id: sim_id,
          scenario: scenario,
          scenario_id: scenario_id,
          config: config,
          seed: seed,
          status: state.status,
          current_sequence: state.sequence
        }

        {:ok,
         %Instance{
           simulation: meta,
           state: state,
           event_store: {es_mod, es_handle},
           snapshot_store: {ss_mod, ss_handle},
           snapshot_every: Keyword.get(opts, :snapshot_every)
         }}
      end
    end
  end

  @doc """
  Execute a command against a running simulation.

  Accepts a `t:Prismatic.Simulation.Command.t/0` or a plain attribute map (the
  `:simulation_id` is defaulted to the instance's simulation). On success the
  emitted events are committed to the event stream and the updated instance and
  events are returned. Duplicate command IDs are rejected without mutating state.
  """
  @spec execute(Instance.t(), Command.t() | map()) ::
          {:ok, Instance.t(), [Prismatic.Simulation.Event.t()]} | {:error, Error.t()}
  def execute(%Instance{} = instance, command_or_attrs) do
    scenario = instance.simulation.scenario

    with {:ok, command} <- to_command(instance, command_or_attrs),
         :ok <- reject_duplicate(instance, command),
         {:ok, new_state, events, _meta} <- Engine.execute(instance.state, command, scenario),
         {:ok, _committed} <- append(instance, instance.state.sequence, events) do
      {:ok, maybe_snapshot(put_state(instance, new_state)), events}
    end
  end

  @doc "Return the current in-memory authoritative state of the simulation."
  @spec load_state(Instance.t()) :: {:ok, State.t()}
  def load_state(%Instance{state: state}), do: {:ok, state}

  @doc "Compute the canonical hash of the instance's current state."
  @spec state_hash(Instance.t()) :: StateHash.t()
  def state_hash(%Instance{state: state}), do: StateHash.compute(state)

  @doc """
  Reconstruct state from the latest snapshot (if any) plus the event suffix.

  Never emits new events. Verifies snapshot integrity before use.
  """
  @spec replay(Instance.t()) :: {:ok, State.t()} | {:error, Error.t()}
  def replay(%Instance{} = instance) do
    with {:ok, base, from} <- replay_base(instance, :infinity),
         {:ok, events} <- load_events(instance, from) do
      Replay.from_events(base, events, instance.simulation.scenario)
    end
  end

  @doc """
  Reconstruct state as of a specific sequence (bounded replay).
  """
  @spec replay_to(Instance.t(), non_neg_integer()) :: {:ok, State.t()} | {:error, Error.t()}
  def replay_to(%Instance{} = instance, target_sequence)
      when is_integer(target_sequence) and target_sequence >= 0 do
    with {:ok, base, from} <- replay_base(instance, target_sequence),
         {:ok, events} <- load_events(instance, from) do
      bounded = Enum.filter(events, &(&1.sequence <= target_sequence))
      Replay.from_events(base, bounded, instance.simulation.scenario)
    end
  end

  @doc "Persist a snapshot of the current state and return it."
  @spec create_snapshot(Instance.t()) :: {:ok, Snapshot.t(), Instance.t()} | {:error, Error.t()}
  def create_snapshot(%Instance{} = instance) do
    {mod, handle} = instance.snapshot_store
    snapshot = Snapshot.build(instance.state)

    case mod.save(handle, snapshot) do
      {:ok, saved} -> {:ok, saved, instance}
      {:error, _} = err -> err
    end
  end

  @doc "Pause a running simulation."
  @spec pause(Instance.t()) :: {:ok, Instance.t()} | {:error, Error.t()}
  def pause(%Instance{} = instance), do: transition(instance, :simulation_paused, :paused)

  @doc "Resume a paused simulation."
  @spec resume(Instance.t()) :: {:ok, Instance.t()} | {:error, Error.t()}
  def resume(%Instance{} = instance), do: transition(instance, :simulation_resumed, :running)

  @doc "Complete a running simulation (terminal)."
  @spec complete(Instance.t()) :: {:ok, Instance.t()} | {:error, Error.t()}
  def complete(%Instance{} = instance),
    do: transition(instance, :simulation_completed, :completed)

  @doc "Fail a simulation (terminal)."
  @spec fail(Instance.t()) :: {:ok, Instance.t()} | {:error, Error.t()}
  def fail(%Instance{} = instance), do: transition(instance, :simulation_failed, :failed)

  @doc """
  Create an independently-evolving branch from a historical sequence.

  Options: `:branch_seed` (default: parent seed), `:id`, `:label`,
  and `:event_store`/`:snapshot_store` overrides (default: fresh in-memory).

  See `Prismatic.Simulation.Branch` for the sequence policy. The branch inherits
  the parent history `1..fork_sequence` (re-branded) and continues from
  `fork_sequence + 1`, so it is independently replayable.
  """
  @spec branch(Instance.t(), non_neg_integer(), keyword()) ::
          {:ok, Instance.t()} | {:error, Error.t()}
  def branch(%Instance{} = parent, fork_sequence, opts \\ [])
      when is_integer(fork_sequence) and fork_sequence >= 0 and is_list(opts) do
    parent_meta = parent.simulation
    {es_mod, es_handle} = parent.event_store
    {:ok, latest} = es_mod.latest_sequence(es_handle, parent_meta.id)

    if fork_sequence > latest do
      {:error,
       Error.new(:branch_creation_failed, "fork sequence is beyond the parent history", %{
         fork_sequence: fork_sequence,
         latest: latest
       })}
    else
      do_branch(parent, fork_sequence, latest, opts)
    end
  end

  # --- branch internals --------------------------------------------------

  defp do_branch(parent, fork_sequence, _latest, opts) do
    parent_meta = parent.simulation
    {es_mod, es_handle} = parent.event_store
    scenario = parent_meta.scenario
    branch_seed = Keyword.get(opts, :branch_seed, parent_meta.seed)

    new_id =
      Keyword.get(opts, :id) ||
        Prismatic.Simulation.Ids.branch_id(parent_meta.id, fork_sequence, branch_seed)

    {b_es_mod, b_es_handle} = resolve_store(opts, :event_store, @default_event_store)
    {b_ss_mod, b_ss_handle} = resolve_store(opts, :snapshot_store, @default_snapshot_store)

    {:ok, parent_events} = es_mod.load(es_handle, parent_meta.id, 1)
    to_copy = Enum.filter(parent_events, &(&1.sequence <= fork_sequence))
    rebranded = Branch.rebrand_events(to_copy, new_id)

    with {:ok, _} <- b_es_mod.append(b_es_handle, new_id, 0, rebranded),
         {:ok, genesis} <-
           Replay.genesis_state(scenario, parent_meta.config, parent_meta.seed, new_id),
         {:ok, branch_state} <- Replay.from_events(genesis, rebranded, scenario) do
      meta = %Meta{
        id: new_id,
        scenario: scenario,
        scenario_id: parent_meta.scenario_id,
        config: parent_meta.config,
        seed: parent_meta.seed,
        parent_simulation_id: parent_meta.id,
        forked_at_sequence: fork_sequence,
        status: branch_state.status,
        current_sequence: branch_state.sequence
      }

      {:ok,
       %Instance{
         simulation: meta,
         state: branch_state,
         event_store: {b_es_mod, b_es_handle},
         snapshot_store: {b_ss_mod, b_ss_handle},
         snapshot_every: parent.snapshot_every
       }}
    end
  end

  # --- lifecycle internals ----------------------------------------------

  defp transition(%Instance{} = instance, event_type, target) do
    state = instance.state

    if Lifecycle.allowed?(state.status, target) do
      seq = state.sequence + 1

      event =
        lifecycle_event(state.simulation_id, seq, event_type, state.logical_time, state.rng_state)

      # Apply BEFORE appending, mirroring execute/2.
      #
      # The original order appended first. That is safe only because
      # Lifecycle.allowed?/2 is checked just above with the same state and
      # target, so apply_lifecycle's internal re-check cannot disagree — a
      # fragile invariant rather than a structural guarantee. Should the two
      # ever diverge, the append-only store would hold an event that never
      # reached the returned Instance, and every retry would then fail
      # permanently with :stale_sequence: the retry still passes the old
      # state.sequence as expected_sequence while the store has already moved
      # on, and nothing can remove or supersede the orphaned event.
      #
      # Applying first makes the failure mode harmless: no event is persisted,
      # so a retry starts from an unchanged store.
      with {:ok, new_state} <-
             Reducer.apply_many(state, [event], instance.simulation.scenario),
           {:ok, _} <- append(instance, state.sequence, [event]) do
        {:ok, put_state(instance, new_state)}
      end
    else
      {:error,
       Error.new(:invalid_transition, "illegal lifecycle transition", %{
         from: state.status,
         to: target
       })}
    end
  end

  # --- replay internals --------------------------------------------------

  defp replay_base(%Instance{} = instance, upto) do
    {mod, handle} = instance.snapshot_store
    meta = instance.simulation

    snapshot =
      case upto do
        :infinity ->
          {:ok, snap} = mod.load_latest(handle, meta.id)
          snap

        seq ->
          {:ok, snap} = mod.load_at_or_before(handle, meta.id, seq)
          snap
      end

    case snapshot do
      nil ->
        with {:ok, genesis} <-
               Replay.genesis_state(meta.scenario, meta.config, meta.seed, meta.id) do
          {:ok, genesis, 1}
        end

      %Snapshot{} = snap ->
        with :ok <- Snapshot.verify(snap) do
          {:ok, snap.state, snap.sequence + 1}
        end
    end
  end

  defp load_events(%Instance{} = instance, from) do
    {mod, handle} = instance.event_store
    mod.load(handle, instance.simulation.id, from)
  end

  # --- command / event helpers ------------------------------------------

  defp to_command(_instance, %Command{} = command), do: {:ok, command}

  defp to_command(%Instance{} = instance, attrs) when is_map(attrs) do
    attrs
    |> Map.put_new(:simulation_id, instance.simulation.id)
    |> Command.new()
  end

  defp reject_duplicate(%Instance{event_store: {mod, handle}} = instance, %Command{} = command) do
    if mod.command_seen?(handle, instance.simulation.id, command.id) do
      {:error,
       Error.new(:duplicate_command, "command has already been processed", %{
         command_id: command.id
       })}
    else
      :ok
    end
  end

  defp append(%Instance{event_store: {mod, handle}} = instance, expected_sequence, events) do
    mod.append(handle, instance.simulation.id, expected_sequence, events)
  end

  defp put_state(%Instance{simulation: %Meta{} = meta} = instance, %State{} = state) do
    %Instance{
      instance
      | state: state,
        simulation: %Meta{meta | status: state.status, current_sequence: state.sequence}
    }
  end

  defp maybe_snapshot(%Instance{snapshot_every: nil} = instance), do: instance

  defp maybe_snapshot(%Instance{snapshot_every: n, state: state} = instance)
       when is_integer(n) and n > 0 do
    if state.sequence > 0 and rem(state.sequence, n) == 0 do
      case create_snapshot(instance) do
        {:ok, _snapshot, instance} -> instance
        {:error, _} -> instance
      end
    else
      instance
    end
  end

  defp lifecycle_event(sim_id, sequence, type, logical_time, rng_state) do
    {:ok, event} =
      Prismatic.Simulation.Event.new(%{
        id: Prismatic.Simulation.Ids.event_id(sim_id, sequence),
        simulation_id: sim_id,
        sequence: sequence,
        type: type,
        logical_time: logical_time,
        payload: %{},
        metadata: %{},
        command_id: nil,
        rng_state: rng_state
      })

    event
  end

  defp resolve_store(opts, key, default_module) do
    case Keyword.get(opts, key) do
      {module, handle} ->
        {module, handle}

      nil ->
        {:ok, handle} = default_module.new()
        {default_module, handle}
    end
  end
end
