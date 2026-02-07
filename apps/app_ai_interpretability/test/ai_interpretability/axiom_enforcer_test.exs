defmodule AppAiInterpretability.AxiomEnforcerTest do
  use ExUnit.Case, async: true

  alias AppAiInterpretability.AxiomEnforcer

  @compliant_operation %{
    signals: [:signal_1, :signal_2],
    provenance: "test_source",
    timestamp: DateTime.utc_now()
  }

  describe "enforce/2" do
    test "passes for compliant operation" do
      assert {:ok, result} = AxiomEnforcer.enforce(@compliant_operation)
      assert result.axioms_checked == 7
      assert result.violations == []
      assert result.compliant == true
    end

    test "fails for missing signals" do
      operation = Map.delete(@compliant_operation, :signals)
      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :signal_plurality end)
    end

    test "fails for insufficient signals" do
      operation = %{@compliant_operation | signals: [:only_one]}
      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :signal_plurality end)
    end

    test "fails for missing provenance" do
      operation = Map.delete(@compliant_operation, :provenance)
      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :provenance_mandatory end)
    end

    test "accepts source as alternative to provenance" do
      operation =
        @compliant_operation
        |> Map.delete(:provenance)
        |> Map.put(:source, "test")

      assert {:ok, _} = AxiomEnforcer.enforce(operation)
    end

    test "fails for missing timestamp" do
      operation = Map.delete(@compliant_operation, :timestamp)
      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :time_decay end)
    end

    test "reports multiple violations" do
      operation = %{}
      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert length(violations) >= 3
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
