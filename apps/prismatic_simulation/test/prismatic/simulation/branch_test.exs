defmodule Prismatic.Simulation.BranchTest do
  use ExUnit.Case, async: true

  alias Prismatic.Simulation
  alias Prismatic.Simulation.CounterScenario
  alias Prismatic.Simulation.StateHash

  defp new_sim(opts \\ []) do
    {:ok, sim} = Simulation.create_simulation(CounterScenario, Keyword.merge([seed: 1], opts))
    sim
  end

  defp exec(sim, id, attrs) do
    {:ok, next, _} = Simulation.execute(sim, Map.put(attrs, :id, id))
    next
  end

  test "branch state at creation equals parent state at the fork" do
    sim = new_sim()
    sim = exec(sim, "a", %{type: :increment})
    fork_seq = sim.state.sequence
    {:ok, parent_at_fork} = Simulation.replay_to(sim, fork_seq)

    sim = exec(sim, "b", %{type: :increment})

    {:ok, branch} = Simulation.branch(sim, fork_seq, branch_seed: 42)

    # Data, sequence and status match exactly; only the simulation id differs.
    assert branch.state.data == parent_at_fork.data
    assert branch.state.sequence == parent_at_fork.sequence
    assert branch.state.status == parent_at_fork.status
    assert branch.simulation.parent_simulation_id == sim.simulation.id
    assert branch.simulation.forked_at_sequence == fork_seq
  end

  test "parent and branch diverge independently" do
    sim = new_sim()
    sim = exec(sim, "a", %{type: :increment})
    fork_seq = sim.state.sequence

    {:ok, branch} = Simulation.branch(sim, fork_seq, branch_seed: 7)

    sim = exec(sim, "p", %{type: :increment})
    branch = exec(branch, "q", %{type: :decrement})

    assert sim.state.data.counter == 2
    assert branch.state.data.counter == 0

    # Later parent events do not appear in the branch history and vice versa.
    {:ok, replayed_branch} = Simulation.replay(branch)
    assert replayed_branch.data.counter == 0
    {:ok, replayed_parent} = Simulation.replay(sim)
    assert replayed_parent.data.counter == 2
  end

  test "a branch is independently replayable from its own genesis" do
    sim = new_sim()
    sim = exec(sim, "a", %{type: :increment})
    sim = exec(sim, "b", %{type: :draw_random_integer, payload: %{min: 1, max: 100}})
    fork_seq = sim.state.sequence

    {:ok, branch} = Simulation.branch(sim, fork_seq, branch_seed: 99)
    {:ok, replayed} = Simulation.replay(branch)

    assert StateHash.equal?(StateHash.compute(replayed), Simulation.state_hash(branch))
  end

  test "identical branch seed and commands produce identical branch history" do
    sim = new_sim()
    sim = exec(sim, "a", %{type: :increment})
    fork_seq = sim.state.sequence

    {:ok, b1} = Simulation.branch(sim, fork_seq, branch_seed: 5, id: "branch-x")
    {:ok, b2} = Simulation.branch(sim, fork_seq, branch_seed: 5, id: "branch-x")

    b1 = exec(b1, "z", %{type: :draw_random_integer, payload: %{min: 1, max: 1000}})
    b2 = exec(b2, "z", %{type: :draw_random_integer, payload: %{min: 1, max: 1000}})

    assert StateHash.equal?(Simulation.state_hash(b1), Simulation.state_hash(b2))
  end

  test "branching from sequence zero is supported" do
    sim = new_sim()
    sim = exec(sim, "a", %{type: :increment})

    {:ok, branch} = Simulation.branch(sim, 0, branch_seed: 1)
    assert branch.state.sequence == 0
    assert branch.state.status == :initialized
  end

  test "branching from the latest sequence is supported" do
    sim = new_sim()
    sim = exec(sim, "a", %{type: :increment})
    latest = sim.state.sequence

    {:ok, branch} = Simulation.branch(sim, latest, branch_seed: 1)
    assert branch.state.sequence == latest
    assert branch.state.data.counter == 1
  end

  test "an invalid fork sequence is rejected" do
    sim = new_sim()
    assert {:error, err} = Simulation.branch(sim, 9999, branch_seed: 1)
    assert err.type == :branch_creation_failed
  end

  test "branch ids are deterministic in their derivation inputs" do
    sim = new_sim()
    sim = exec(sim, "a", %{type: :increment})
    fork_seq = sim.state.sequence

    {:ok, b1} = Simulation.branch(sim, fork_seq, branch_seed: 100)
    {:ok, b2} = Simulation.branch(sim, fork_seq, branch_seed: 100)
    assert b1.simulation.id == b2.simulation.id

    {:ok, b3} = Simulation.branch(sim, fork_seq, branch_seed: 200)
    refute b3.simulation.id == b1.simulation.id
  end
end
