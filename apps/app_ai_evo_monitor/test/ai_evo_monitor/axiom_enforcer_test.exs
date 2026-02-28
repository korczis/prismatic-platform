defmodule AppAiEvoMonitor.AxiomEnforcerTest do
  use ExUnit.Case, async: true

  alias AppAiEvoMonitor.AxiomEnforcer

  @valid_operation %{
    signals: ["signal_1", "signal_2"],
    timestamp: DateTime.utc_now(),
    provenance: "ai_evo_monitor"
  }

  describe "enforce/1" do
    test "passes for valid operation" do
      assert {:ok, result} = AxiomEnforcer.enforce(@valid_operation)
      assert result.compliant == true
      assert result.axioms_checked == 7
      assert result.violations == []
    end

    test "fails for missing signals" do
      operation = Map.delete(@valid_operation, :signals)
      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :signal_plurality end)
    end

    test "fails for insufficient signals" do
      operation = %{@valid_operation | signals: ["only_one"]}
      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :signal_plurality end)
    end

    test "fails for missing timestamp" do
      operation = Map.delete(@valid_operation, :timestamp)
      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :time_decay end)
    end

    test "fails for missing provenance" do
      operation = Map.delete(@valid_operation, :provenance)
      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :provenance_mandatory end)
    end

    test "accepts source as alternative to provenance" do
      operation = @valid_operation |> Map.delete(:provenance) |> Map.put(:source, "system")
      assert {:ok, result} = AxiomEnforcer.enforce(operation)
      assert result.compliant == true
    end

    test "reports multiple violations" do
      operation = %{}
      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert length(violations) >= 3
    end

    test "unknown_valid always passes" do
      # This axiom always passes - just verify it's in the axiom list
      assert :unknown_valid in AxiomEnforcer.axioms()
    end

    test "absence_informative always passes" do
      assert :absence_informative in AxiomEnforcer.axioms()
    end

    test "source_independence always passes" do
      assert :source_independence in AxiomEnforcer.axioms()
    end
  end

  describe "axioms/0" do
    test "returns all 7 axioms" do
      axioms = AxiomEnforcer.axioms()
      assert length(axioms) == 7
      assert :signal_plurality in axioms
      assert :contradiction_evidence in axioms
      assert :absence_informative in axioms
      assert :time_decay in axioms
      assert :unknown_valid in axioms
      assert :source_independence in axioms
      assert :provenance_mandatory in axioms
    end
  end
end
