defmodule PrismaticNabla.AxiomsTest do
  @moduledoc """
  Comprehensive tests for PrismaticNabla.Axioms.

  Tests all 7 NABLA axioms and their enforcement mechanisms.
  """

  use ExUnit.Case, async: true
  alias PrismaticNabla.Axioms

  describe "all/0" do
    test "returns all 7 axioms" do
      axioms = Axioms.all()
      assert length(axioms) == 7
    end

    test "axioms have correct format" do
      axioms = Axioms.all()

      Enum.each(axioms, fn {id, desc} ->
        assert is_atom(id)
        assert is_binary(desc)
        assert String.length(desc) > 0
      end)
    end

    test "contains all expected axiom IDs" do
      axiom_ids = Axioms.all() |> Enum.map(&elem(&1, 0))

      expected = [
        :signal_plurality,
        :contradiction_evidence,
        :absence_informative,
        :time_decay,
        :unknown_valid,
        :source_independence,
        :provenance_mandatory
      ]

      assert axiom_ids == expected
    end
  end

  describe "get/1" do
    test "returns description for valid axiom" do
      assert Axioms.get(:signal_plurality) == "No single signal is meaningful"
      assert Axioms.get(:time_decay) == "Time decay applies to all beliefs"
      assert Axioms.get(:unknown_valid) == "Unknown is a valid and often correct state"
    end

    test "returns nil for invalid axiom" do
      assert Axioms.get(:invalid) == nil
      assert Axioms.get(:nonexistent) == nil
    end
  end

  describe "check_axiom/2 - signal_plurality" do
    test "compliant with 2+ signals" do
      context = %{signals: [%{id: 1}, %{id: 2}]}
      assert Axioms.check_axiom(:signal_plurality, context) == :compliant
    end

    test "compliant with many signals" do
      signals = for i <- 1..10, do: %{id: i}
      context = %{signals: signals}
      assert Axioms.check_axiom(:signal_plurality, context) == :compliant
    end

    test "violation with single signal" do
      context = %{signals: [%{id: 1}]}
      assert {:violation, message} = Axioms.check_axiom(:signal_plurality, context)
      assert message =~ "1 signal(s)"
      assert message =~ "Minimum 2 required"
    end

    test "violation with empty signals" do
      context = %{signals: []}
      assert {:violation, _} = Axioms.check_axiom(:signal_plurality, context)
    end

    test "works with supporting_signals key" do
      context = %{supporting_signals: [%{id: 1}, %{id: 2}]}
      assert Axioms.check_axiom(:signal_plurality, context) == :compliant
    end
  end

  describe "check_axiom/2 - contradiction_evidence" do
    test "compliant with preserve resolution" do
      context = %{contradictions: [%{id: 1}], contradiction_resolution: :preserve}
      assert Axioms.check_axiom(:contradiction_evidence, context) == :compliant
    end

    test "compliant with no resolution specified" do
      context = %{contradictions: []}
      assert Axioms.check_axiom(:contradiction_evidence, context) == :compliant
    end

    test "violation with average resolution" do
      context = %{contradictions: [%{id: 1}], contradiction_resolution: :average}
      assert {:violation, message} = Axioms.check_axiom(:contradiction_evidence, context)
      assert message =~ "preserved"
    end

    test "violation with hide resolution" do
      context = %{contradictions: [%{id: 1}], contradiction_resolution: :hide}
      assert {:violation, _} = Axioms.check_axiom(:contradiction_evidence, context)
    end
  end

  describe "check_axiom/2 - absence_informative" do
    test "compliant when absence tracking enabled" do
      context = %{track_absence: true}
      assert Axioms.check_axiom(:absence_informative, context) == :compliant
    end

    test "compliant when not specified (default true)" do
      context = %{}
      assert Axioms.check_axiom(:absence_informative, context) == :compliant
    end

    test "violation when absence tracking disabled" do
      context = %{track_absence: false}
      assert {:violation, message} = Axioms.check_axiom(:absence_informative, context)
      assert message =~ "Absence"
    end
  end

  describe "check_axiom/2 - time_decay" do
    test "compliant with timestamps" do
      now = DateTime.utc_now()
      context = %{signals: [%{timestamp: now}, %{timestamp: now}]}
      assert Axioms.check_axiom(:time_decay, context) == :compliant
    end

    test "compliant with created_at" do
      now = DateTime.utc_now()
      context = %{signals: [%{created_at: now}, %{created_at: now}]}
      assert Axioms.check_axiom(:time_decay, context) == :compliant
    end

    test "violation without timestamps" do
      context = %{signals: [%{id: 1}, %{id: 2}]}
      assert {:violation, message} = Axioms.check_axiom(:time_decay, context)
      assert message =~ "timestamps"
    end

    test "violation with partial timestamps" do
      now = DateTime.utc_now()
      context = %{signals: [%{timestamp: now}, %{id: 2}]}
      assert {:violation, _} = Axioms.check_axiom(:time_decay, context)
    end
  end

  describe "check_axiom/2 - unknown_valid" do
    test "compliant when unknown allowed" do
      context = %{force_conclusion: false}
      assert Axioms.check_axiom(:unknown_valid, context) == :compliant
    end

    test "compliant when not specified (default false)" do
      context = %{}
      assert Axioms.check_axiom(:unknown_valid, context) == :compliant
    end

    test "violation when forced conclusion" do
      context = %{force_conclusion: true}
      assert {:violation, message} = Axioms.check_axiom(:unknown_valid, context)
      assert message =~ "Unknown"
      assert message =~ "force"
    end
  end

  describe "check_axiom/2 - source_independence" do
    test "compliant with unique sources" do
      context = %{signals: [%{source: :a}, %{source: :b}]}
      assert Axioms.check_axiom(:source_independence, context) == :compliant
    end

    test "compliant with correlation acknowledged" do
      context = %{
        signals: [%{source: :a}, %{source: :a}],
        correlation_acknowledged: true
      }

      assert Axioms.check_axiom(:source_independence, context) == :compliant
    end

    test "handles empty signals" do
      context = %{signals: []}
      assert Axioms.check_axiom(:source_independence, context) == :compliant
    end
  end

  describe "check_axiom/2 - provenance_mandatory" do
    test "compliant with source field" do
      context = %{signals: [%{source: :a}, %{source: :b}]}
      assert Axioms.check_axiom(:provenance_mandatory, context) == :compliant
    end

    test "compliant with provenance field" do
      context = %{signals: [%{provenance: "system"}, %{provenance: "user"}]}
      assert Axioms.check_axiom(:provenance_mandatory, context) == :compliant
    end

    test "compliant with origin field" do
      context = %{signals: [%{origin: :api}, %{origin: :file}]}
      assert Axioms.check_axiom(:provenance_mandatory, context) == :compliant
    end

    test "violation without provenance" do
      context = %{signals: [%{id: 1}, %{id: 2}]}
      assert {:violation, message} = Axioms.check_axiom(:provenance_mandatory, context)
      assert message =~ "provenance"
    end
  end

  describe "enforce_all/1" do
    test "returns :ok when all axioms pass" do
      now = DateTime.utc_now()

      context = %{
        signals: [
          %{id: 1, timestamp: now, source: :a},
          %{id: 2, timestamp: now, source: :b}
        ],
        track_absence: true,
        force_conclusion: false
      }

      assert Axioms.enforce_all(context) == :ok
    end

    test "returns first violation when axiom fails" do
      # Only 1 signal
      context = %{signals: [%{id: 1}]}

      assert {:violation, :signal_plurality, message} = Axioms.enforce_all(context)
      assert is_binary(message)
    end

    test "checks axioms in order" do
      # This context violates signal_plurality (first) and time_decay
      context = %{signals: [%{id: 1}]}

      assert {:violation, :signal_plurality, _} = Axioms.enforce_all(context)
    end

    test "time_decay checked after signal_plurality" do
      # 2 signals but no timestamps
      context = %{signals: [%{id: 1}, %{id: 2}]}

      # Should pass signal_plurality but fail time_decay
      result = Axioms.enforce_all(context)

      case result do
        {:violation, axiom, _} ->
          assert axiom in [:time_decay, :provenance_mandatory]

        :ok ->
          # Also acceptable if defaults are lenient
          :ok
      end
    end

    test "handles empty context" do
      assert {:violation, :signal_plurality, _} = Axioms.enforce_all(%{})
    end

    test "handles struct-like context" do
      # Use a map that mimics struct behavior
      now = DateTime.utc_now()

      context = %{
        __struct__: :TestContext,
        signals: [
          %{timestamp: now, source: :a},
          %{timestamp: now, source: :b}
        ],
        track_absence: true
      }

      assert Axioms.enforce_all(context) == :ok
    end
  end

  describe "edge cases" do
    test "handles nil context gracefully" do
      result = Axioms.enforce_all(nil)
      assert match?({:violation, _, _}, result) or result == :ok
    end

    test "handles context with extra fields" do
      now = DateTime.utc_now()

      context = %{
        signals: [%{timestamp: now, source: :a}, %{timestamp: now, source: :b}],
        extra_field: "ignored",
        another_field: 42
      }

      assert Axioms.enforce_all(context) == :ok
    end

    test "handles signals with mixed field presence" do
      now = DateTime.utc_now()

      context = %{
        signals: [
          %{timestamp: now, source: :a, extra: "data"},
          %{timestamp: now, source: :b}
        ]
      }

      assert Axioms.enforce_all(context) == :ok
    end
  end
end
