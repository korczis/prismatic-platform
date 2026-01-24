defmodule PrismaticBifurcation.Nabla.AxiomEnforcementTest do
  @moduledoc """
  Tests for NABLA 7 Axioms Enforcement in Bifurcation.

  Validates that all 7 axioms are properly enforced:
  1. Signal Plurality
  2. Contradiction Evidence
  3. Absence Informative
  4. Time Decay
  5. Unknown Valid
  6. Source Independence
  7. Provenance Mandatory
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Nabla.AxiomEnforcement

  # ---------------------------------------------------------------------------
  # Test Fixtures
  # ---------------------------------------------------------------------------

  defp valid_detection do
    %{
      signals: [
        %{id: 1, timestamp: DateTime.utc_now(), source: "detector_a", value: 0.5},
        %{id: 2, timestamp: DateTime.utc_now(), source: "detector_b", value: 0.6}
      ],
      type: :hopf,
      confidence: 0.85,
      contradiction_resolution: :preserve,
      track_absence: true,
      force_conclusion: false
    }
  end

  defp single_signal_detection do
    %{
      signals: [
        %{id: 1, timestamp: DateTime.utc_now(), source: "detector_a"}
      ]
    }
  end

  defp hidden_contradictions_detection do
    %{
      signals: [
        %{id: 1, timestamp: DateTime.utc_now(), source: "detector_a"},
        %{id: 2, timestamp: DateTime.utc_now(), source: "detector_b"}
      ],
      contradiction_resolution: :hide
    }
  end

  defp no_timestamps_detection do
    %{
      signals: [
        %{id: 1, source: "detector_a"},
        %{id: 2, source: "detector_b"}
      ]
    }
  end

  defp forced_conclusion_detection do
    %{
      signals: [
        %{id: 1, timestamp: DateTime.utc_now(), source: "detector_a"},
        %{id: 2, timestamp: DateTime.utc_now(), source: "detector_b"}
      ],
      force_conclusion: true
    }
  end

  defp correlated_sources_detection do
    %{
      signals: [
        %{id: 1, timestamp: DateTime.utc_now(), source: "detector_a"},
        %{id: 2, timestamp: DateTime.utc_now(), source: "detector_a"}
      ]
    }
  end

  defp no_provenance_detection do
    # Note: source independence check happens before provenance check,
    # so we need to make sources unique but missing source/provenance/origin
    %{
      signals: [
        %{id: 1, timestamp: DateTime.utc_now()},
        %{id: 2, timestamp: DateTime.utc_now()}
      ],
      # Bypass source independence check for this test
      correlation_acknowledged: true
    }
  end

  # ---------------------------------------------------------------------------
  # enforce_all/1 Tests
  # ---------------------------------------------------------------------------

  describe "enforce_all/1" do
    test "returns :ok when all axioms satisfied" do
      detection = valid_detection()

      assert :ok = AxiomEnforcement.enforce_all(detection)
    end

    test "returns violation for signal plurality" do
      detection = single_signal_detection()

      assert {:violation, :signal_plurality, reason} = AxiomEnforcement.enforce_all(detection)
      assert String.contains?(reason, "1 signal")
    end

    test "returns violation for contradiction evidence" do
      detection = hidden_contradictions_detection()

      assert {:violation, :contradiction_evidence, reason} =
               AxiomEnforcement.enforce_all(detection)

      assert String.contains?(reason, "preserve")
    end

    test "returns violation for time decay (missing timestamps)" do
      detection = no_timestamps_detection()

      assert {:violation, :time_decay, reason} = AxiomEnforcement.enforce_all(detection)
      assert String.contains?(reason, "timestamps")
    end

    test "returns violation for unknown valid" do
      detection = forced_conclusion_detection()

      assert {:violation, :unknown_valid, reason} = AxiomEnforcement.enforce_all(detection)
      assert String.contains?(reason, "force_conclusion")
    end

    test "returns violation for source independence" do
      detection = correlated_sources_detection()

      assert {:violation, :source_independence, reason} = AxiomEnforcement.enforce_all(detection)
      assert String.contains?(reason, "correlated")
    end

    test "returns violation for provenance mandatory" do
      detection = no_provenance_detection()

      assert {:violation, :provenance_mandatory, reason} = AxiomEnforcement.enforce_all(detection)
      assert String.contains?(reason, "provenance")
    end
  end

  # ---------------------------------------------------------------------------
  # check_axiom/2 Tests - Signal Plurality
  # ---------------------------------------------------------------------------

  describe "check_axiom/2 - signal_plurality" do
    test "compliant with 2+ signals" do
      detection = valid_detection()

      result = AxiomEnforcement.check_axiom(:signal_plurality, detection)

      assert result.compliant
      assert result.axiom == :signal_plurality
      assert is_nil(result.violation_reason)
    end

    test "not compliant with 1 signal" do
      detection = single_signal_detection()

      result = AxiomEnforcement.check_axiom(:signal_plurality, detection)

      refute result.compliant
      assert String.contains?(result.violation_reason, "1 signal")
      assert String.contains?(result.remediation, "additional")
    end

    test "not compliant with 0 signals" do
      detection = %{signals: []}

      result = AxiomEnforcement.check_axiom(:signal_plurality, detection)

      refute result.compliant
      assert String.contains?(result.violation_reason, "0 signal")
    end
  end

  # ---------------------------------------------------------------------------
  # check_axiom/2 Tests - Contradiction Evidence
  # ---------------------------------------------------------------------------

  describe "check_axiom/2 - contradiction_evidence" do
    test "compliant with :preserve resolution" do
      detection = %{contradiction_resolution: :preserve}

      result = AxiomEnforcement.check_axiom(:contradiction_evidence, detection)

      assert result.compliant
    end

    test "compliant with nil resolution (defaults to preserve)" do
      detection = %{}

      result = AxiomEnforcement.check_axiom(:contradiction_evidence, detection)

      assert result.compliant
    end

    test "not compliant with :hide resolution" do
      detection = %{contradiction_resolution: :hide}

      result = AxiomEnforcement.check_axiom(:contradiction_evidence, detection)

      refute result.compliant
      assert String.contains?(result.violation_reason, "hide")
    end

    test "not compliant with :average resolution" do
      detection = %{contradiction_resolution: :average}

      result = AxiomEnforcement.check_axiom(:contradiction_evidence, detection)

      refute result.compliant
    end
  end

  # ---------------------------------------------------------------------------
  # check_axiom/2 Tests - Time Decay
  # ---------------------------------------------------------------------------

  describe "check_axiom/2 - time_decay" do
    test "compliant when all signals have timestamps" do
      detection = valid_detection()

      result = AxiomEnforcement.check_axiom(:time_decay, detection)

      assert result.compliant
    end

    test "compliant with created_at instead of timestamp" do
      detection = %{
        signals: [
          %{id: 1, created_at: DateTime.utc_now()},
          %{id: 2, created_at: DateTime.utc_now()}
        ]
      }

      result = AxiomEnforcement.check_axiom(:time_decay, detection)

      assert result.compliant
    end

    test "not compliant when signals missing timestamps" do
      detection = no_timestamps_detection()

      result = AxiomEnforcement.check_axiom(:time_decay, detection)

      refute result.compliant
      assert String.contains?(result.violation_reason, "2 signal(s) missing")
    end
  end

  # ---------------------------------------------------------------------------
  # check_axiom/2 Tests - Unknown Valid
  # ---------------------------------------------------------------------------

  describe "check_axiom/2 - unknown_valid" do
    test "compliant when force_conclusion is false" do
      detection = %{force_conclusion: false}

      result = AxiomEnforcement.check_axiom(:unknown_valid, detection)

      assert result.compliant
    end

    test "compliant when force_conclusion not set" do
      detection = %{}

      result = AxiomEnforcement.check_axiom(:unknown_valid, detection)

      assert result.compliant
    end

    test "not compliant when force_conclusion is true" do
      detection = forced_conclusion_detection()

      result = AxiomEnforcement.check_axiom(:unknown_valid, detection)

      refute result.compliant
      assert String.contains?(result.remediation, ":unknown")
    end
  end

  # ---------------------------------------------------------------------------
  # check_axiom/2 Tests - Source Independence
  # ---------------------------------------------------------------------------

  describe "check_axiom/2 - source_independence" do
    test "compliant with unique sources" do
      detection = valid_detection()

      result = AxiomEnforcement.check_axiom(:source_independence, detection)

      assert result.compliant
    end

    test "compliant with correlation acknowledged" do
      detection = %{
        signals: [
          %{id: 1, timestamp: DateTime.utc_now(), source: "same"},
          %{id: 2, timestamp: DateTime.utc_now(), source: "same"}
        ],
        correlation_acknowledged: true
      }

      result = AxiomEnforcement.check_axiom(:source_independence, detection)

      assert result.compliant
    end

    test "not compliant with duplicate sources unacknowledged" do
      detection = correlated_sources_detection()

      result = AxiomEnforcement.check_axiom(:source_independence, detection)

      refute result.compliant
      assert String.contains?(result.violation_reason, "1 correlated")
    end
  end

  # ---------------------------------------------------------------------------
  # check_axiom/2 Tests - Provenance Mandatory
  # ---------------------------------------------------------------------------

  describe "check_axiom/2 - provenance_mandatory" do
    test "compliant with :source field" do
      detection = valid_detection()

      result = AxiomEnforcement.check_axiom(:provenance_mandatory, detection)

      assert result.compliant
    end

    test "compliant with :provenance field" do
      detection = %{
        signals: [
          %{id: 1, timestamp: DateTime.utc_now(), provenance: "system_a"},
          %{id: 2, timestamp: DateTime.utc_now(), provenance: "system_b"}
        ]
      }

      result = AxiomEnforcement.check_axiom(:provenance_mandatory, detection)

      assert result.compliant
    end

    test "compliant with :origin field" do
      detection = %{
        signals: [
          %{id: 1, timestamp: DateTime.utc_now(), origin: "sensor_1"},
          %{id: 2, timestamp: DateTime.utc_now(), origin: "sensor_2"}
        ]
      }

      result = AxiomEnforcement.check_axiom(:provenance_mandatory, detection)

      assert result.compliant
    end

    test "not compliant when provenance missing" do
      detection = no_provenance_detection()

      result = AxiomEnforcement.check_axiom(:provenance_mandatory, detection)

      refute result.compliant
      assert String.contains?(result.violation_reason, "2 signal(s) missing")
    end
  end

  # ---------------------------------------------------------------------------
  # apply_time_decay/2 Tests
  # ---------------------------------------------------------------------------

  describe "apply_time_decay/2" do
    test "applies decay based on age" do
      old_time = DateTime.add(DateTime.utc_now(), -48, :hour)

      detection = %{
        confidence: 1.0,
        timestamp: old_time
      }

      result = AxiomEnforcement.apply_time_decay(detection)

      assert result.decay_applied
      assert result.confidence < 1.0
      assert result.original_confidence == 1.0
      assert result.age_hours >= 48
    end

    test "fresh detections have minimal decay" do
      detection = %{
        confidence: 1.0,
        timestamp: DateTime.utc_now()
      }

      result = AxiomEnforcement.apply_time_decay(detection)

      assert result.confidence >= 0.99
    end

    test "very old detections are capped at stale threshold" do
      very_old_time = DateTime.add(DateTime.utc_now(), -500, :hour)

      detection = %{
        confidence: 1.0,
        timestamp: very_old_time
      }

      result = AxiomEnforcement.apply_time_decay(detection)

      assert result.confidence == 0.5
    end
  end

  # ---------------------------------------------------------------------------
  # mark_unknown_type/1 Tests
  # ---------------------------------------------------------------------------

  describe "mark_unknown_type/1" do
    test "sets type to :unknown" do
      detection = %{type: :hopf, confidence: 0.3}

      result = AxiomEnforcement.mark_unknown_type(detection)

      assert result.type == :unknown
      assert result.original_type == :hopf
      assert String.contains?(result.unknown_reason, "Axiom 5")
    end
  end

  # ---------------------------------------------------------------------------
  # validate_source_independence/1 Tests
  # ---------------------------------------------------------------------------

  describe "validate_source_independence/1" do
    test "returns true for independent sources" do
      detections = [
        %{signals: [%{source: "a"}, %{source: "b"}]},
        %{signals: [%{source: "c"}, %{source: "d"}]}
      ]

      assert AxiomEnforcement.validate_source_independence(detections)
    end

    test "returns false for duplicate sources across detections" do
      detections = [
        %{signals: [%{source: "a"}, %{source: "b"}]},
        %{signals: [%{source: "a"}, %{source: "c"}]}
      ]

      refute AxiomEnforcement.validate_source_independence(detections)
    end
  end

  # ---------------------------------------------------------------------------
  # all_axioms/0 Tests
  # ---------------------------------------------------------------------------

  describe "all_axioms/0" do
    test "returns all 7 axioms" do
      axioms = AxiomEnforcement.all_axioms()

      assert length(axioms) == 7
      assert {:signal_plurality, _} = List.first(axioms)
      assert {:provenance_mandatory, _} = List.last(axioms)
    end
  end

  # ---------------------------------------------------------------------------
  # full_compliance_report/1 Tests
  # ---------------------------------------------------------------------------

  describe "full_compliance_report/1" do
    test "returns compliant report for valid detection" do
      detection = valid_detection()

      report = AxiomEnforcement.full_compliance_report(detection)

      assert report.compliant
      assert length(report.checks) == 7
      assert Enum.empty?(report.violations)
    end

    test "returns non-compliant report with violations" do
      detection = single_signal_detection()

      report = AxiomEnforcement.full_compliance_report(detection)

      refute report.compliant
      assert length(report.violations) > 0
    end
  end
end
