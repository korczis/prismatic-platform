defmodule PrismaticOsintCore.Trinity.GateTest do
  use ExUnit.Case, async: true

  alias PrismaticOsintCore.Hypothesis
  alias PrismaticOsintCore.Hypothesis.{Conflict, Evidence}
  alias PrismaticOsintCore.Trinity.Gate

  describe "evaluate/1" do
    test "returns results from all three layers" do
      hypothesis =
        Hypothesis.new(:existence, "domain#example.com",
          tenant_id: "t1",
          case_id: "c42"
        )

      evidence = [
        Evidence.new(hypothesis.id, "httpx", "raw", parsed_data: %{status: 200})
      ]

      result =
        Gate.evaluate(%{
          hypothesis: hypothesis,
          evidence: evidence,
          conflicts: []
        })

      assert Map.has_key?(result, :kuzu)
      assert Map.has_key?(result, :prolog)
      assert Map.has_key?(result, :lean)
      assert Map.has_key?(result, :aggregate)
      assert result.aggregate in [:hold, :drop, :escalate]
    end
  end

  describe "evaluate_kuzu/3" do
    test "holds when no evidence" do
      hypothesis =
        Hypothesis.new(:existence, "test",
          tenant_id: "t1",
          case_id: "c42"
        )

      result = Gate.evaluate_kuzu(hypothesis, [], [])

      assert result.decision == :hold
      assert result.layer == :kuzu
      assert String.contains?(result.reason, "No evidence")
    end

    test "holds when all tools unavailable" do
      hypothesis =
        Hypothesis.new(:existence, "test",
          tenant_id: "t1",
          case_id: "c42"
        )

      evidence = [
        Evidence.tool_unavailable(hypothesis.id, "httpx", "1.0.0", "run bootstrap")
      ]

      result = Gate.evaluate_kuzu(hypothesis, evidence, [])

      assert result.decision == :hold
      assert String.contains?(result.reason, "unavailable")
    end

    test "holds when active conflicts exist" do
      hypothesis =
        Hypothesis.new(:existence, "test",
          tenant_id: "t1",
          case_id: "c42"
        )

      evidence = [
        Evidence.new(hypothesis.id, "httpx", "raw")
      ]

      conflict = Conflict.new(hypothesis.id, ["E-1", "E-2"], :direct)

      result = Gate.evaluate_kuzu(hypothesis, evidence, [conflict])

      assert result.decision == :hold
      assert String.contains?(result.reason, "conflict")
    end
  end

  describe "evaluate_prolog/3" do
    test "drops when only refuting evidence" do
      hypothesis =
        Hypothesis.new(:existence, "test",
          tenant_id: "t1",
          case_id: "c42"
        )

      evidence = [
        Evidence.new(hypothesis.id, "httpx", "raw",
          parsed_data: %{},
          supports: false
        )
      ]

      result = Gate.evaluate_prolog(hypothesis, evidence, [])

      assert result.decision == :drop
      assert result.layer == :prolog
    end

    test "escalates when contradictory evidence" do
      hypothesis =
        Hypothesis.new(:existence, "test",
          tenant_id: "t1",
          case_id: "c42"
        )

      evidence = [
        Evidence.new(hypothesis.id, "httpx", "raw",
          parsed_data: %{},
          supports: true
        ),
        Evidence.new(hypothesis.id, "nuclei", "raw",
          parsed_data: %{},
          supports: false
        )
      ]

      result = Gate.evaluate_prolog(hypothesis, evidence, [])

      assert result.decision == :escalate
      assert String.contains?(result.reason, "Contradictory")
    end

    test "drops when hypothesis expired" do
      hypothesis = %Hypothesis{
        Hypothesis.new(:existence, "test", tenant_id: "t1", case_id: "c42")
        | expires_at: DateTime.add(DateTime.utc_now(), -1, :hour)
      }

      evidence = [
        Evidence.new(hypothesis.id, "httpx", "raw", parsed_data: %{})
      ]

      result = Gate.evaluate_prolog(hypothesis, evidence, [])

      assert result.decision == :drop
      assert String.contains?(result.reason, "expired")
    end
  end

  describe "evaluate_lean/3" do
    test "holds by default (conservative)" do
      hypothesis =
        Hypothesis.new(:existence, "test",
          tenant_id: "t1",
          case_id: "c42"
        )

      evidence = [
        Evidence.new(hypothesis.id, "httpx", "raw")
      ]

      result = Gate.evaluate_lean(hypothesis, evidence, [])

      # Lean is maximally conservative
      assert result.decision == :hold
      assert result.layer == :lean
    end
  end

  describe "gate decisions" do
    test "NEVER outputs 'approved' or 'true'" do
      hypothesis =
        Hypothesis.new(:existence, "test",
          tenant_id: "t1",
          case_id: "c42"
        )

      evidence = [
        Evidence.new(hypothesis.id, "httpx", "raw",
          parsed_data: %{status: 200},
          supports: true,
          trust: 0.9
        )
      ]

      result =
        Gate.evaluate(%{
          hypothesis: hypothesis,
          evidence: evidence,
          conflicts: []
        })

      # Philosophy: Gate NEVER approves
      refute result.aggregate == :approved
      refute result.aggregate == true
      refute result.aggregate == :validated
      refute result.aggregate == :confirmed

      assert result.aggregate in [:hold, :drop, :escalate]
    end
  end
end
