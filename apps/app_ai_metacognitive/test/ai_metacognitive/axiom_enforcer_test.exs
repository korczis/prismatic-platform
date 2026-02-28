defmodule AppAiMetacognitive.AxiomEnforcerTest do
  use ExUnit.Case, async: true

  alias AppAiMetacognitive.AxiomEnforcer

  @valid_operation %{
    signals: [:signal_a, :signal_b],
    timestamp: DateTime.utc_now(),
    provenance: "reasoning_trace_v1"
  }

  describe "enforce/1" do
    test "passes for compliant operation" do
      assert {:ok, report} = AxiomEnforcer.enforce(@valid_operation)
      assert report.compliant == true
      assert report.axioms_checked == 7
      assert report.violations == []
    end

    test "fails for operation with single signal" do
      operation = %{@valid_operation | signals: [:only_one]}

      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :signal_plurality end)
    end

    test "fails for operation without signals" do
      operation = Map.delete(@valid_operation, :signals)

      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :signal_plurality end)
    end

    test "fails for operation without timestamp" do
      operation = Map.delete(@valid_operation, :timestamp)

      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :time_decay end)
    end

    test "fails for operation without provenance" do
      operation = Map.delete(@valid_operation, :provenance)

      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :provenance_mandatory end)
    end

    test "accepts source instead of provenance" do
      operation = %{
        signals: [:a, :b],
        timestamp: DateTime.utc_now(),
        source: "alternative_source"
      }

      assert {:ok, report} = AxiomEnforcer.enforce(operation)
      assert report.compliant == true
    end

    test "returns multiple violations" do
      operation = %{}

      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert length(violations) >= 3
    end

    test "violation tuples have axiom and reason" do
      operation = %{signals: [:one]}

      assert {:error, violations} = AxiomEnforcer.enforce(operation)

      for {axiom, reason} <- violations do
        assert is_atom(axiom)
        assert is_binary(reason)
      end
    end
  end

  describe "axioms/0" do
    test "returns all 7 NABLA axioms" do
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
