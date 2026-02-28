defmodule AppAiTransparency.AxiomEnforcerTest do
  use ExUnit.Case, async: true

  alias AppAiTransparency.AxiomEnforcer

  @compliant_operation %{
    signals: [:signal_a, :signal_b],
    provenance: %{source: :db},
    timestamp: DateTime.utc_now(),
    source: :primary
  }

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

  describe "enforce/2" do
    test "passes compliant operation" do
      assert {:ok, result} = AxiomEnforcer.enforce(@compliant_operation)
      assert result.axioms_checked == 7
      assert result.violations == []
      assert result.compliant == true
    end

    test "detects signal plurality violation" do
      operation = %{@compliant_operation | signals: [:only_one]}
      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :signal_plurality end)
    end

    test "detects missing signals as violation" do
      operation = Map.delete(@compliant_operation, :signals)
      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :signal_plurality end)
    end

    test "detects provenance violation" do
      operation =
        @compliant_operation
        |> Map.delete(:provenance)
        |> Map.delete(:source)

      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :provenance_mandatory end)
    end

    test "detects time decay violation" do
      operation = Map.delete(@compliant_operation, :timestamp)
      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :time_decay end)
    end

    test "passes with source instead of provenance" do
      operation = Map.delete(@compliant_operation, :provenance)
      assert {:ok, result} = AxiomEnforcer.enforce(operation)
      assert result.compliant == true
    end

    test "detects multiple violations simultaneously" do
      operation = %{}
      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      violation_axioms = Enum.map(violations, fn {axiom, _} -> axiom end)
      assert :signal_plurality in violation_axioms
      assert :provenance_mandatory in violation_axioms
      assert :time_decay in violation_axioms
    end

    test "violation reasons are descriptive strings" do
      assert {:error, violations} = AxiomEnforcer.enforce(%{})

      Enum.each(violations, fn {_axiom, reason} ->
        assert is_binary(reason)
        assert String.length(reason) > 0
      end)
    end

    test "accepts exactly 2 signals" do
      operation = %{@compliant_operation | signals: [:a, :b]}
      assert {:ok, _} = AxiomEnforcer.enforce(operation)
    end

    test "accepts more than 2 signals" do
      operation = %{@compliant_operation | signals: [:a, :b, :c, :d]}
      assert {:ok, _} = AxiomEnforcer.enforce(operation)
    end
  end
end
