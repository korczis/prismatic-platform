defmodule Prismatic.Safety.MycelialSafetyBrakeFailClosedTest do
  @moduledoc """
  Regression coverage for ADR-0111 decision 2: a safety check that cannot complete
  denies the operation instead of permitting it.

  Before this change, `check_immutable_core_compliance/1`,
  `check_weaponization_prevention/1` and `check_epistemological_guardrails/1` each
  converted a crash or exit into `{:ok, :check_failed_but_continue}`, and
  `calculate_safety_score/1` scored that marker as equivalent to `:safe`. An
  unreachable collaborator therefore read as a passing safety check.

  The fault is injected by registering a process under the collaborator's name that
  exits on call — the same shape as a collaborator that is wedged, overloaded, or
  crashing in production.
  """
  use ExUnit.Case, async: false

  alias Prismatic.Safety.MycelialSafetyBrake

  defmodule CrashingCollaborator do
    @moduledoc false
    use GenServer

    def start_link(name), do: GenServer.start_link(__MODULE__, :ok, name: name)

    @impl GenServer
    def init(:ok), do: {:ok, %{}}

    @impl GenServer
    def handle_call(_request, _from, state) do
      # Mirrors a collaborator that is alive but cannot answer.
      raise "collaborator unavailable"
      {:reply, :never, state}
    end
  end

  # A plainly benign operation: whatever blocks it is the injected fault, not its content.
  @benign_operation %{
    type: :osint_collection,
    targets: ["example.com"],
    description: "Public information collection",
    personal_data: false,
    automated: false
  }

  setup do
    # The brake guards its real check with function_exported?/3, which is false for a
    # module the test VM has not loaded yet — without this the check silently takes its
    # heuristic branch and the injected fault is never reached.
    Code.ensure_loaded!(Prismatic.Safety.EpistemologicalGuardrails)

    Application.put_env(:prismatic_safety, :test_mode, true)
    on_exit(fn -> Application.delete_env(:prismatic_safety, :test_mode) end)
    start_supervised!(MycelialSafetyBrake)
    :ok
  end

  describe "a safety check that cannot complete" do
    test "blocks the operation instead of scoring it safe" do
      # Registering under the collaborator's own name is what makes the brake take its
      # real check branch (GenServer.whereis/1 is no longer nil) — and then fail.
      start_supervised!(
        {CrashingCollaborator, Prismatic.Safety.EpistemologicalGuardrails},
        id: :crashing_epistemological_guardrails
      )

      assert {:blocked, {:safety_check_unavailable, :epistemological_guardrails}} =
               MycelialSafetyBrake.pre_execution_check(@benign_operation),
             "an unavailable safety check must deny; permitting it is the fail-open defect"
    end
  end

  describe "control: the same operation without an injected fault" do
    test "is permitted, so the assertion above distinguishes two real states" do
      # Without this, a brake that blocked everything would satisfy the test above and
      # the coverage would be vacuous.
      refute match?(
               {:blocked, {:safety_check_unavailable, _}},
               MycelialSafetyBrake.pre_execution_check(@benign_operation)
             )
    end
  end
end
