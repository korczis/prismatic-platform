defmodule Prismatic.Safety.Gen16TrinityGateFailClosedTest do
  @moduledoc """
  Regression coverage for issue #2017.

  `validate_with_trinity_gate/2` is the only control on the autonomous
  evolution path. It converted a gate crash, exit or dead process into
  `{:ok, :passed}` — the same value a real pass returns — so the control
  approved whatever it could not evaluate.

  It was also handed an operation map built from fixed literals
  (`rollback_available: true`, `safety_bounded: true`), so the gate was always
  shown a safe operation regardless of what was actually proposed and could not
  fail on a real condition.

  Every test here executes the engine. The trinity gate is a singleton
  registered under its own module name, so a test can decide what the engine
  finds at that name: nothing at all, or a stub that records the operation map
  it was handed. Guardians are disabled in the test environment
  (`config/test.exs`), so neither the engine nor the real gate is running when
  these tests start — the registered names are free.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Safety.Gen16AutonomousEvolutionEngine
  alias Prismatic.Safety.Gen16OmegaPointTrinityGate

  defmodule StubGate do
    @moduledoc """
    Stands in for `Gen16OmegaPointTrinityGate` under its registered name.

    `validate_omega_operation/1` is a `GenServer.call` to that name, so the
    engine talks to whatever is registered there. This one forwards the
    operation map it receives to the test process and then answers with a
    configurable verdict, which is how the tests observe what the engine
    actually asks the gate to approve.
    """
    use GenServer

    def start_link({test_pid, verdict}) do
      GenServer.start_link(__MODULE__, {test_pid, verdict},
        name: Prismatic.Safety.Gen16OmegaPointTrinityGate
      )
    end

    @impl true
    def init(state), do: {:ok, state}

    @impl true
    def handle_call({:validate_full, operation, _opts}, _from, {test_pid, verdict} = state) do
      send(test_pid, {:gate_saw, operation})

      # :die models a gate that is reachable but dies while validating — the
      # caller sees an exit, not a reply. exit/1 rather than raise/1 because the
      # engine's caller-side failure mode for a wedged peer is an exit.
      case verdict do
        :die -> exit(:gate_died_mid_validation)
        reply -> {:reply, reply, state}
      end
    end
  end

  setup do
    refute Process.whereis(Gen16AutonomousEvolutionEngine),
           "the engine must not already be running: these tests control its state"

    :ok
  end

  describe "a gate that cannot be reached" do
    test "refuses the evolution instead of reporting a pass" do
      refute Process.whereis(Gen16OmegaPointTrinityGate),
             "this test needs the gate absent"

      start_supervised!({Gen16AutonomousEvolutionEngine, []})

      assert {:error, {:trinity_gate_failed, {:trinity_gate_unavailable, {:noproc, _}}}} =
               Gen16AutonomousEvolutionEngine.evolve(),
             "an absent gate must not answer with the value a real pass returns"
    end

    test "refuses when the gate dies while validating" do
      start_supervised!({StubGate, {self(), :die}})
      pid = start_supervised!({Gen16AutonomousEvolutionEngine, []})

      assert {:error,
              {:trinity_gate_failed, {:trinity_gate_unavailable, {:gate_died_mid_validation, _}}}} =
               Gen16AutonomousEvolutionEngine.evolve(),
             "a gate that dies mid-validation has approved nothing"

      assert_received {:gate_saw, _operation},
                      "the gate really was reached — this is the dying case, not the absent one"

      assert Process.alive?(pid),
             "the engine survives the gate's death and reports the refusal"
    end
  end

  describe "a raise while the operation is built" do
    test "becomes a refusal and leaves the engine alive" do
      start_supervised!({StubGate, {self(), {:ok, :all_layers_passed}}})
      pid = start_supervised!({Gen16AutonomousEvolutionEngine, []})

      # The reviewable hazard: the operation map is built inside the same
      # function, so a malformed state raises before the gate is ever called.
      # length/1 on a non-list raises ArgumentError.
      :sys.replace_state(pid, fn state -> %{state | rollback_stack: :corrupted} end)

      assert {:error, {:trinity_gate_failed, {:trinity_gate_error, %ArgumentError{}}}} =
               Gen16AutonomousEvolutionEngine.evolve(),
             "a raise while building the operation must be a refusal, not a crash"

      assert Process.alive?(pid),
             "the refusal must not take the engine down with it"

      refute_received {:gate_saw, _operation},
                      "the gate was never reached, so nothing may claim it approved anything"
    end
  end

  describe "the operation the gate is shown" do
    test "rollback availability and depth follow the engine's rollback stack" do
      start_supervised!({StubGate, {self(), {:ok, :all_layers_passed}}})
      start_supervised!({Gen16AutonomousEvolutionEngine, []})

      # A fresh engine has an empty rollback stack, so there is nothing to roll
      # back to. The pre-fix literals said otherwise.
      assert {:ok, _} = Gen16AutonomousEvolutionEngine.evolve()
      assert_received {:gate_saw, first}
      assert first.autonomous_evolution.rollback_available == false
      assert first.autonomous_evolution.rollback_depth == 0

      # A completed evolution pushes a snapshot onto the stack, so the next
      # proposal really does have a rollback available.
      assert {:ok, _} = Gen16AutonomousEvolutionEngine.evolve()
      assert_received {:gate_saw, second}
      assert second.autonomous_evolution.rollback_available == true
      assert second.autonomous_evolution.rollback_depth == 1
    end

    test "safety bounds and oversight follow the force option" do
      start_supervised!({StubGate, {self(), {:ok, :all_layers_passed}}})
      start_supervised!({Gen16AutonomousEvolutionEngine, []})

      assert {:ok, _} = Gen16AutonomousEvolutionEngine.evolve()
      assert_received {:gate_saw, bounded}
      assert bounded.autonomous_evolution.safety_bounded == true
      assert bounded.autonomous_evolution.human_oversight_enabled == true

      # force_evolve/1 skips the preconditions. The gate has to be told that,
      # or it is validating an operation nobody asked for.
      assert {:ok, _} = Gen16AutonomousEvolutionEngine.force_evolve([])
      assert_received {:gate_saw, forced}
      assert forced.autonomous_evolution.safety_bounded == false
      assert forced.autonomous_evolution.human_oversight_enabled == false
    end
  end

  describe "a gate that refuses" do
    test "stops the evolution and names the gate as the reason" do
      start_supervised!({StubGate, {self(), {:error, {:layer_failed, :L4, :unsafe}}}})
      start_supervised!({Gen16AutonomousEvolutionEngine, []})

      assert {:error, {:trinity_gate_failed, {:layer_failed, :L4, :unsafe}}} =
               Gen16AutonomousEvolutionEngine.evolve()
    end

    test "an emergency halt stops the evolution" do
      start_supervised!({StubGate, {self(), {:halt, :emergency_state_active}}})
      start_supervised!({Gen16AutonomousEvolutionEngine, []})

      assert {:error, {:trinity_gate_failed, {:halt, :emergency_state_active}}} =
               Gen16AutonomousEvolutionEngine.evolve()
    end

    test "a reply the engine does not model is a refusal, not a pass" do
      start_supervised!({StubGate, {self(), :whatever}})
      start_supervised!({Gen16AutonomousEvolutionEngine, []})

      assert {:error, {:trinity_gate_failed, {:trinity_gate_unexpected_reply, :whatever}}} =
               Gen16AutonomousEvolutionEngine.evolve()
    end
  end
end
