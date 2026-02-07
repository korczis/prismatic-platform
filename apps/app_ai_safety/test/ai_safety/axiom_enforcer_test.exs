defmodule AppAiSafety.AxiomEnforcerTest do
  use ExUnit.Case, async: true

  alias AppAiSafety.AxiomEnforcer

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
    test "passes when all axioms are satisfied" do
      operation = %{
        signals: [:signal_a, :signal_b],
        provenance: %{source: "test"},
        timestamp: DateTime.utc_now()
      }

      assert {:ok, result} = AxiomEnforcer.enforce(operation)
      assert result.axioms_checked == 7
      assert result.violations == []
      assert result.compliant == true
    end

    test "fails signal_plurality with fewer than 2 signals" do
      operation = %{
        signals: [:only_one],
        provenance: %{source: "test"},
        timestamp: DateTime.utc_now()
      }

      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :signal_plurality end)
    end

    test "fails signal_plurality with no signals" do
      operation = %{
        provenance: %{source: "test"},
        timestamp: DateTime.utc_now()
      }

      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :signal_plurality end)
    end

    test "fails provenance_mandatory without provenance or source" do
      operation = %{
        signals: [:a, :b],
        timestamp: DateTime.utc_now()
      }

      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :provenance_mandatory end)
    end

    test "passes provenance_mandatory with source key" do
      operation = %{
        signals: [:a, :b],
        source: "test_source",
        timestamp: DateTime.utc_now()
      }

      assert {:ok, _} = AxiomEnforcer.enforce(operation)
    end

    test "fails time_decay without timestamp" do
      operation = %{
        signals: [:a, :b],
        provenance: %{source: "test"}
      }

      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      assert Enum.any?(violations, fn {axiom, _} -> axiom == :time_decay end)
    end

    test "multiple violations are reported" do
      operation = %{}

      assert {:error, violations} = AxiomEnforcer.enforce(operation)
      axiom_names = Enum.map(violations, fn {axiom, _} -> axiom end)
      assert :signal_plurality in axiom_names
      assert :provenance_mandatory in axiom_names
      assert :time_decay in axiom_names
    end

    test "violation messages are descriptive strings" do
      operation = %{}
      {:error, violations} = AxiomEnforcer.enforce(operation)

      Enum.each(violations, fn {_axiom, reason} ->
        assert is_binary(reason)
        assert String.length(reason) > 0
      end)
    end
  end
end
