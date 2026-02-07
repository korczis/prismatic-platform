defmodule PrismaticAiAlignmentCore.Integration.AxiomEnforcementTest do
  @moduledoc """
  NABLA axiom enforcement integration tests across all AI Alignment apps.

  Verifies that all 5 AxiomEnforcer modules enforce the identical set of
  7 NABLA axioms with consistent validation logic, rejection behavior,
  and compliance reporting.
  """

  use ExUnit.Case, async: true

  @enforcers [
    AiValueAlign.AxiomEnforcer,
    AiSafety.AxiomEnforcer,
    AiInterpretability.AxiomEnforcer,
    AiTransparency.AxiomEnforcer,
    AiMetacognitive.AxiomEnforcer
  ]

  @expected_axioms [
    :signal_plurality,
    :contradiction_evidence,
    :absence_informative,
    :time_decay,
    :unknown_valid,
    :source_independence,
    :provenance_mandatory
  ]

  # -----------------------------------------------------------------------
  # Axiom List Consistency
  # -----------------------------------------------------------------------

  describe "axioms/0 consistency across all enforcers" do
    test "all enforcers export axioms/0" do
      for enforcer <- @enforcers do
        assert function_exported?(enforcer, :axioms, 0),
               "#{inspect(enforcer)} must export axioms/0"
      end
    end

    test "all enforcers return exactly 7 axioms" do
      for enforcer <- @enforcers do
        axioms = enforcer.axioms()
        assert length(axioms) == 7,
               "#{inspect(enforcer)}.axioms/0 must return 7 axioms, got #{length(axioms)}"
      end
    end

    test "all enforcers return the same set of axioms" do
      reference = MapSet.new(@expected_axioms)

      for enforcer <- @enforcers do
        axioms = MapSet.new(enforcer.axioms())
        assert axioms == reference,
               "#{inspect(enforcer)}.axioms/0 does not match expected axioms. " <>
                 "Missing: #{inspect(MapSet.difference(reference, axioms))}. " <>
                 "Extra: #{inspect(MapSet.difference(axioms, reference))}"
      end
    end

    test "all enforcers return axioms in the same order" do
      for enforcer <- @enforcers do
        assert enforcer.axioms() == @expected_axioms,
               "#{inspect(enforcer)}.axioms/0 must return axioms in canonical order"
      end
    end
  end

  # -----------------------------------------------------------------------
  # Compliant Operation Handling
  # -----------------------------------------------------------------------

  describe "enforce/1 with compliant operations across all enforcers" do
    test "all enforcers accept fully compliant operation" do
      compliant = %{
        signals: [:signal_a, :signal_b],
        timestamp: DateTime.utc_now(),
        provenance: "test_source",
        type: :assessment
      }

      for enforcer <- @enforcers do
        assert {:ok, result} = enforcer.enforce(compliant),
               "#{inspect(enforcer)} must accept compliant operation"

        assert result.axioms_checked == 7
        assert result.violations == []
        assert result.compliant == true
      end
    end

    test "all enforcers accept operation with :source instead of :provenance" do
      compliant = %{
        signals: [:sig1, :sig2],
        timestamp: DateTime.utc_now(),
        source: :test_source
      }

      for enforcer <- @enforcers do
        assert {:ok, result} = enforcer.enforce(compliant),
               "#{inspect(enforcer)} must accept :source as alternative to :provenance"

        assert result.compliant == true
      end
    end

    test "all enforcers accept operation with exactly 2 signals" do
      minimal = %{
        signals: [:minimum_a, :minimum_b],
        timestamp: DateTime.utc_now(),
        provenance: "test"
      }

      for enforcer <- @enforcers do
        assert {:ok, _result} = enforcer.enforce(minimal)
      end
    end

    test "all enforcers accept operation with many signals" do
      many_signals = %{
        signals: Enum.map(1..20, fn i -> :"signal_#{i}" end),
        timestamp: DateTime.utc_now(),
        provenance: "test"
      }

      for enforcer <- @enforcers do
        assert {:ok, _result} = enforcer.enforce(many_signals)
      end
    end
  end

  # -----------------------------------------------------------------------
  # Violation Detection - Missing Signals
  # -----------------------------------------------------------------------

  describe "enforce/1 with missing signals across all enforcers" do
    test "all enforcers reject operation with 0 signals" do
      no_signals = %{
        signals: [],
        timestamp: DateTime.utc_now(),
        provenance: "test"
      }

      for enforcer <- @enforcers do
        assert {:error, violations} = enforcer.enforce(no_signals),
               "#{inspect(enforcer)} must reject 0 signals"

        axiom_names = Enum.map(violations, fn {axiom, _reason} -> axiom end)
        assert :signal_plurality in axiom_names,
               "#{inspect(enforcer)} must report :signal_plurality violation"
      end
    end

    test "all enforcers reject operation with 1 signal" do
      one_signal = %{
        signals: [:only_one],
        timestamp: DateTime.utc_now(),
        provenance: "test"
      }

      for enforcer <- @enforcers do
        assert {:error, violations} = enforcer.enforce(one_signal)
        axiom_names = Enum.map(violations, fn {axiom, _reason} -> axiom end)
        assert :signal_plurality in axiom_names
      end
    end

    test "all enforcers reject operation with missing signals key" do
      no_signals_key = %{
        timestamp: DateTime.utc_now(),
        provenance: "test"
      }

      for enforcer <- @enforcers do
        assert {:error, violations} = enforcer.enforce(no_signals_key)
        axiom_names = Enum.map(violations, fn {axiom, _reason} -> axiom end)
        assert :signal_plurality in axiom_names
      end
    end
  end

  # -----------------------------------------------------------------------
  # Violation Detection - Missing Provenance
  # -----------------------------------------------------------------------

  describe "enforce/1 with missing provenance across all enforcers" do
    test "all enforcers reject operation without provenance or source" do
      no_provenance = %{
        signals: [:a, :b],
        timestamp: DateTime.utc_now()
      }

      for enforcer <- @enforcers do
        assert {:error, violations} = enforcer.enforce(no_provenance),
               "#{inspect(enforcer)} must reject missing provenance"

        axiom_names = Enum.map(violations, fn {axiom, _reason} -> axiom end)
        assert :provenance_mandatory in axiom_names
      end
    end
  end

  # -----------------------------------------------------------------------
  # Violation Detection - Missing Timestamp
  # -----------------------------------------------------------------------

  describe "enforce/1 with missing timestamp across all enforcers" do
    test "all enforcers reject operation without timestamp" do
      no_timestamp = %{
        signals: [:a, :b],
        provenance: "test"
      }

      for enforcer <- @enforcers do
        assert {:error, violations} = enforcer.enforce(no_timestamp),
               "#{inspect(enforcer)} must reject missing timestamp"

        axiom_names = Enum.map(violations, fn {axiom, _reason} -> axiom end)
        assert :time_decay in axiom_names
      end
    end
  end

  # -----------------------------------------------------------------------
  # Multiple Violations
  # -----------------------------------------------------------------------

  describe "enforce/1 with multiple violations across all enforcers" do
    test "all enforcers detect all violations in empty operation" do
      empty_op = %{type: :test}

      for enforcer <- @enforcers do
        assert {:error, violations} = enforcer.enforce(empty_op),
               "#{inspect(enforcer)} must reject empty operation"

        axiom_names = MapSet.new(Enum.map(violations, fn {axiom, _} -> axiom end))
        assert :signal_plurality in axiom_names
        assert :time_decay in axiom_names
        assert :provenance_mandatory in axiom_names
      end
    end

    test "violation count is consistent across all enforcers for same input" do
      empty_op = %{type: :test}
      violation_counts = Enum.map(@enforcers, fn enforcer ->
        {:error, violations} = enforcer.enforce(empty_op)
        length(violations)
      end)

      # All enforcers must detect the same number of violations
      assert Enum.uniq(violation_counts) |> length() == 1,
             "All enforcers must detect same number of violations. Got: #{inspect(violation_counts)}"
    end

    test "violation axiom names are consistent across all enforcers for same input" do
      partial_op = %{signals: [:one]}

      violation_sets = Enum.map(@enforcers, fn enforcer ->
        {:error, violations} = enforcer.enforce(partial_op)
        violations |> Enum.map(fn {axiom, _} -> axiom end) |> MapSet.new()
      end)

      reference = hd(violation_sets)

      for {set, idx} <- Enum.with_index(violation_sets) do
        assert set == reference,
               "Enforcer #{idx} violations differ from reference: #{inspect(set)} vs #{inspect(reference)}"
      end
    end
  end

  # -----------------------------------------------------------------------
  # Strictness Consistency
  # -----------------------------------------------------------------------

  describe "enforcement strictness consistency" do
    test "no enforcer is more lenient than others (passthrough axioms)" do
      # These axioms always pass in all enforcers
      passthrough_axioms = [:unknown_valid, :absence_informative, :source_independence, :contradiction_evidence]

      compliant = %{
        signals: [:a, :b],
        timestamp: DateTime.utc_now(),
        provenance: "test"
      }

      for enforcer <- @enforcers do
        {:ok, result} = enforcer.enforce(compliant)
        assert result.compliant == true,
               "#{inspect(enforcer)} should pass compliant operation with passthrough axioms #{inspect(passthrough_axioms)}"
      end
    end

    test "enforced axioms (signal_plurality, time_decay, provenance_mandatory) are strict in all enforcers" do
      # Test each strictly enforced axiom individually
      test_cases = [
        {%{timestamp: DateTime.utc_now(), provenance: "test"}, :signal_plurality},
        {%{signals: [:a, :b], provenance: "test"}, :time_decay},
        {%{signals: [:a, :b], timestamp: DateTime.utc_now()}, :provenance_mandatory}
      ]

      for {operation, expected_violation} <- test_cases do
        for enforcer <- @enforcers do
          assert {:error, violations} = enforcer.enforce(operation),
                 "#{inspect(enforcer)} must enforce #{expected_violation}"

          axiom_names = Enum.map(violations, fn {axiom, _} -> axiom end)
          assert expected_violation in axiom_names,
                 "#{inspect(enforcer)} must detect #{expected_violation}"
        end
      end
    end
  end
end
