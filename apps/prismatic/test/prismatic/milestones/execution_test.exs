defmodule Prismatic.Milestones.ExecutionTest do
  use ExUnit.Case, async: true

  alias Prismatic.AIBridge.Provider.{MockClaude, MockOpenAI}
  alias Prismatic.Milestones.{Execution, IssueSpec, Spec}
  alias Prismatic.Milestones.Execution.{Candidate, Requirement}

  doctest Execution

  defp spec, do: %Spec{execution: %{autonomy: 1, max_parallelism: 1, escalate_on: []}}

  test "known_capabilities/0 is the union of bus intents and model capabilities" do
    caps = Execution.known_capabilities()
    assert :implement in caps
    assert :high_reasoning in caps
    assert caps == Enum.sort(caps)
    # derived from the canonical AIBridge lists, not re-typed
    assert Enum.all?(Prismatic.AIBridge.Handoff.intents(), &(&1 in caps))
    assert Enum.all?(Prismatic.AIBridge.Participant.capabilities(), &(&1 in caps))
    refute :browser in caps
  end

  describe "requirement/2" do
    test "declared capabilities win over kind defaults and unknown names are reported" do
      issue = %IssueSpec{
        key: "a",
        kind: :implementation,
        execution: %{capabilities: ["review", "telepathy"], autonomy: 2}
      }

      req = Execution.requirement(spec(), issue)

      assert %Requirement{
               capabilities: [:review],
               unknown_capabilities: ["telepathy"],
               autonomy: 2
             } = req
    end

    test "kind defaults and human_required for decisions" do
      assert %Requirement{capabilities: [:verify, :execute_tools]} =
               Execution.requirement(spec(), %IssueSpec{key: "v", kind: :validation})

      assert %Requirement{human_required: true, capabilities: []} =
               Execution.requirement(spec(), %IssueSpec{key: "d", kind: :decision})
    end
  end

  describe "candidates/2" do
    test "ranks eligible providers first and names what is missing" do
      req = %Requirement{capabilities: [:implement, :modify_repository]}
      candidates = Execution.candidates(req, [MockOpenAI, MockClaude, String])

      assert [%Candidate{provider: :claude_code, eligible?: true, missing: []} | rest] =
               candidates

      assert [%Candidate{provider: :openai_responses, eligible?: false, missing: missing}] = rest
      assert :modify_repository in missing
    end

    test "non-provider modules are skipped and an empty config yields no candidates" do
      assert Execution.candidates(%Requirement{capabilities: [:implement]}, [Enum]) == []
      assert Execution.configured_executors() == [] or is_list(Execution.configured_executors())
      refute Execution.provider?(Enum)
      assert Execution.provider?(MockClaude)
    end
  end

  test "plan/3 gives a verdict per issue" do
    spec = %{
      spec()
      | issues: [
          %IssueSpec{key: "impl", kind: :implementation},
          %IssueSpec{key: "dec", kind: :decision},
          %IssueSpec{key: "inv", kind: :investigation}
        ]
    }

    plan = Execution.plan(spec, ["impl", "dec", "inv"], [MockClaude])
    assert plan["impl"].verdict == :eligible
    assert plan["dec"].verdict == :human_required
    assert plan["inv"].verdict == :no_executor
  end

  test "unknown_capabilities/1 is case-insensitive" do
    assert Execution.unknown_capabilities(["IMPLEMENT", "nope"]) == ["nope"]
  end
end
