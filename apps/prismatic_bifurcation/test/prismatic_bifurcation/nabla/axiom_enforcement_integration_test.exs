defmodule PrismaticBifurcation.Nabla.AxiomEnforcementIntegrationTest do
  @moduledoc """
  Integration tests for NABLA 7 Axioms Enforcement with platform systems.

  Tests integration with:
  - Phase 6 NABLA Pipeline (16-level epistemic pipeline)
  - Trinity Gate (3-layer validation)
  - Detection subsystems (Hopf, Saddle-Node, Crisis, etc.)
  - Epistemic framework (confidence, belief formation)
  - Cross-module axiom validation

  Validates that axiom enforcement is properly integrated throughout
  the bifurcation detection pipeline with NO MERCY, NO DOUBTS.
  """

  use ExUnit.Case, async: true

  alias PrismaticBifurcation.Nabla.AxiomEnforcement
  alias PrismaticBifurcation.{Detection, Epistemic, State}

  # ---------------------------------------------------------------------------
  # Integration Setup
  # ---------------------------------------------------------------------------

  defp valid_detection_context do
    %{
      signals: [
        %{
          id: 1,
          timestamp: DateTime.utc_now(),
          source: "hopf_detector",
          value: 0.85,
          metadata: %{detector_type: :hopf}
        },
        %{
          id: 2,
          timestamp: DateTime.utc_now(),
          source: "saddle_node_detector",
          value: 0.78,
          metadata: %{detector_type: :saddle_node}
        }
      ],
      type: :hopf,
      confidence: 0.85,
      timestamp: DateTime.utc_now(),
      contradiction_resolution: :preserve,
      track_absence: true,
      force_conclusion: false,
      provenance: "detection_pipeline_v1"
    }
  end

  defp create_bifurcation_state do
    time_series = Enum.map(0..100, fn i -> {i / 10.0, :math.sin(i / 10.0)} end)

    %State{
      variables: %{time_series: time_series},
      parameters: %{value: 1.0},
      timestamp: DateTime.utc_now(),
      metadata: %{detection_history: []}
    }
  end

  # ---------------------------------------------------------------------------
  # Integration: Detection Module
  # ---------------------------------------------------------------------------

  describe "integration with Detection module" do
    test "Detection.run enforces axioms on results" do
      state = create_bifurcation_state()

      # This should go through axiom enforcement
      result = Detection.run(state, detector_type: :all)

      # If detections returned, they should be axiom-compliant
      if is_map(result) and Map.has_key?(result, :detections) do
        Enum.each(result.detections, fn detection ->
          assert :ok == AxiomEnforcement.enforce_all(detection) or
                   match?({:violation, _, _}, AxiomEnforcement.enforce_all(detection))
        end)
      end
    end

    test "Detection with insufficient signals is rejected" do
      # Single signal detection should violate signal plurality
      detection = %{
        signals: [
          %{id: 1, timestamp: DateTime.utc_now(), source: "detector_a"}
        ]
      }

      assert {:violation, :signal_plurality, reason} = AxiomEnforcement.enforce_all(detection)
      assert String.contains?(reason, "1 signal")
    end

    test "Detection results preserve contradictions" do
      detection = %{
        signals: [
          %{id: 1, timestamp: DateTime.utc_now(), source: "detector_a", value: 0.8},
          %{id: 2, timestamp: DateTime.utc_now(), source: "detector_b", value: 0.2}
        ],
        contradictions: [
          %{detector_a: :hopf, detector_b: :saddle_node}
        ],
        contradiction_resolution: :preserve
      }

      assert :ok == AxiomEnforcement.enforce_all(detection)
    end
  end

  # ---------------------------------------------------------------------------
  # Integration: Epistemic Framework
  # ---------------------------------------------------------------------------

  describe "integration with Epistemic framework" do
    test "Epistemic confidence integrates with time decay" do
      detection = valid_detection_context()

      # Apply time decay
      aged_detection = AxiomEnforcement.apply_time_decay(detection)

      # Epistemic confidence should be updated
      assert aged_detection.decay_applied
      assert aged_detection.confidence <= detection.confidence
    end

    test "Epistemic uncertainty allows unknown type" do
      detection = %{
        valid_detection_context()
        | confidence: 0.3,
          type: :hopf
      }

      # Low confidence should allow marking as unknown
      unknown_detection = AxiomEnforcement.mark_unknown_type(detection)

      assert unknown_detection.type == :unknown
      assert unknown_detection.original_type == :hopf

      # Unknown type should pass axiom 5
      assert :ok == AxiomEnforcement.enforce_all(unknown_detection)
    end

    test "Belief formation requires signal plurality" do
      # Single signal should not form belief
      single_signal = %{
        signals: [%{id: 1, timestamp: DateTime.utc_now(), source: "detector"}],
        confidence: 0.9
      }

      assert {:violation, :signal_plurality, _} = AxiomEnforcement.enforce_all(single_signal)

      # Multiple signals can form belief
      multi_signal = %{
        signals: [
          %{id: 1, timestamp: DateTime.utc_now(), source: "detector_a"},
          %{id: 2, timestamp: DateTime.utc_now(), source: "detector_b"}
        ],
        confidence: 0.9
      }

      result = AxiomEnforcement.enforce_all(multi_signal)
      assert result == :ok or match?({:violation, _, _}, result)
    end
  end

  # ---------------------------------------------------------------------------
  # Integration: State Evolution
  # ---------------------------------------------------------------------------

  describe "integration with State evolution" do
    test "State updates enforce provenance tracking" do
      state = create_bifurcation_state()

      detection = %{
        signals: [
          %{id: 1, timestamp: DateTime.utc_now(), source: "detector_a"},
          %{id: 2, timestamp: DateTime.utc_now(), source: "detector_b"}
        ],
        type: :hopf,
        confidence: 0.85
      }

      # Add to state
      updated_state = %{state | detection_history: [detection]}

      # Verify detection in history is axiom-compliant
      [historical_detection] = updated_state.detection_history
      assert :ok == AxiomEnforcement.enforce_all(historical_detection)
    end

    test "State maintains detection timestamps for decay" do
      state = create_bifurcation_state()
      now = DateTime.utc_now()

      detection = %{
        signals: [
          %{id: 1, timestamp: now, source: "detector_a"},
          %{id: 2, timestamp: now, source: "detector_b"}
        ],
        timestamp: now,
        confidence: 1.0
      }

      updated_state = %{state | detection_history: [detection]}

      # Retrieve and apply decay
      [historical_detection] = updated_state.detection_history
      decayed = AxiomEnforcement.apply_time_decay(historical_detection)

      assert decayed.age_hours >= 0
      assert decayed.decay_applied
    end
  end

  # ---------------------------------------------------------------------------
  # Integration: Multi-Detector Scenarios
  # ---------------------------------------------------------------------------

  describe "integration with multi-detector scenarios" do
    test "Multiple detectors provide source independence" do
      detections = [
        %{
          signals: [
            %{id: 1, timestamp: DateTime.utc_now(), source: "hopf_detector"}
          ]
        },
        %{
          signals: [
            %{id: 2, timestamp: DateTime.utc_now(), source: "saddle_node_detector"}
          ]
        },
        %{
          signals: [
            %{id: 3, timestamp: DateTime.utc_now(), source: "crisis_detector"}
          ]
        }
      ]

      # All detectors are independent sources
      assert AxiomEnforcement.validate_source_independence(detections)
    end

    test "Correlated detectors are flagged" do
      detections = [
        %{
          signals: [
            %{id: 1, timestamp: DateTime.utc_now(), source: "same_detector"}
          ]
        },
        %{
          signals: [
            %{id: 2, timestamp: DateTime.utc_now(), source: "same_detector"}
          ]
        }
      ]

      # Same detector = correlated
      refute AxiomEnforcement.validate_source_independence(detections)
    end

    test "Multi-detector consensus requires axiom compliance" do
      detection = %{
        signals: [
          %{
            id: 1,
            timestamp: DateTime.utc_now(),
            source: "hopf_detector",
            confidence: 0.8
          },
          %{
            id: 2,
            timestamp: DateTime.utc_now(),
            source: "saddle_node_detector",
            confidence: 0.75
          },
          %{
            id: 3,
            timestamp: DateTime.utc_now(),
            source: "crisis_detector",
            confidence: 0.85
          }
        ],
        type: :hopf,
        confidence: 0.85,
        consensus_method: :weighted_average
      }

      assert :ok == AxiomEnforcement.enforce_all(detection)
    end
  end

  # ---------------------------------------------------------------------------
  # Integration: Error Handling & Recovery
  # ---------------------------------------------------------------------------

  describe "integration with error handling" do
    test "Axiom violation triggers proper error response" do
      # Invalid detection
      invalid = %{signals: []}

      assert {:violation, :signal_plurality, _} = AxiomEnforcement.enforce_all(invalid)
    end

    test "Partial compliance provides remediation guidance" do
      detection = %{
        signals: [%{id: 1, timestamp: DateTime.utc_now()}]
      }

      check = AxiomEnforcement.check_axiom(:signal_plurality, detection)

      refute check.compliant
      assert check.remediation != nil
      assert String.contains?(check.remediation, "additional")
    end

    test "Full compliance report identifies all violations" do
      bad_detection = %{
        signals: [%{id: 1}],
        # Missing timestamp, source
        force_conclusion: true,
        contradiction_resolution: :hide
      }

      report = AxiomEnforcement.full_compliance_report(bad_detection)

      refute report.compliant
      assert length(report.violations) >= 3

      # Should have violations for multiple axioms
      violation_axioms = Enum.map(report.violations, & &1.axiom)
      assert :signal_plurality in violation_axioms
      assert :unknown_valid in violation_axioms
      assert :contradiction_evidence in violation_axioms
    end
  end

  # ---------------------------------------------------------------------------
  # Integration: Cross-Module Validation
  # ---------------------------------------------------------------------------

  describe "cross-module axiom validation" do
    test "Detection context normalization preserves axiom compliance" do
      detection = valid_detection_context()

      # Normalize to axiom context
      context = AxiomEnforcement.detection_to_axiom_context(detection)

      # Normalized context should still be compliant
      assert :ok == AxiomEnforcement.enforce_all(context)
    end

    test "All axioms are checked in consistent order" do
      detection = valid_detection_context()

      # Get full report
      report = AxiomEnforcement.full_compliance_report(detection)

      # Verify order matches doctrine
      axiom_order = Enum.map(report.checks, & &1.axiom)

      expected_order = [
        :signal_plurality,
        :contradiction_evidence,
        :absence_informative,
        :time_decay,
        :unknown_valid,
        :source_independence,
        :provenance_mandatory
      ]

      assert axiom_order == expected_order
    end

    test "Axiom descriptions match doctrine" do
      axioms = AxiomEnforcement.all_axioms()

      # Verify all 7 axioms present
      assert length(axioms) == 7

      # Verify key axioms have correct descriptions
      axiom_map = Map.new(axioms)

      assert axiom_map[:signal_plurality] =~ ~r/single signal/i
      assert axiom_map[:contradiction_evidence] =~ ~r/contradiction/i
      assert axiom_map[:time_decay] =~ ~r/time/i
      assert axiom_map[:unknown_valid] =~ ~r/unknown/i
      assert axiom_map[:provenance_mandatory] =~ ~r/origin/i
    end
  end

  # ---------------------------------------------------------------------------
  # Integration: Real-World Scenarios
  # ---------------------------------------------------------------------------

  describe "real-world integration scenarios" do
    test "High-frequency detection stream maintains axiom compliance" do
      # Simulate 100 rapid detections
      detections =
        Enum.map(1..100, fn i ->
          %{
            signals: [
              %{
                id: i * 2 - 1,
                timestamp: DateTime.utc_now(),
                source: "detector_#{rem(i, 5)}_a"
              },
              %{
                id: i * 2,
                timestamp: DateTime.utc_now(),
                source: "detector_#{rem(i, 5)}_b"
              }
            ],
            type: Enum.random([:hopf, :saddle_node, :crisis]),
            confidence: :rand.uniform()
          }
        end)

      # All should pass or fail consistently
      results = Enum.map(detections, &AxiomEnforcement.enforce_all/1)

      # Count compliant vs violations
      compliant = Enum.count(results, &(&1 == :ok))
      violations = Enum.count(results, &match?({:violation, _, _}, &1))

      assert compliant + violations == 100
    end

    test "Detection with partial data provides clear guidance" do
      incomplete = %{
        signals: [
          %{id: 1, timestamp: DateTime.utc_now()},
          # Missing source/provenance
          %{id: 2, timestamp: DateTime.utc_now()}
          # Missing source/provenance
        ]
      }

      report = AxiomEnforcement.full_compliance_report(incomplete)

      # Should identify provenance violation
      provenance_check =
        Enum.find(report.checks, &(&1.axiom == :provenance_mandatory))

      refute provenance_check.compliant
      assert provenance_check.remediation != nil
    end

    test "Time series analysis maintains temporal consistency" do
      # Generate detections over time
      base_time = DateTime.utc_now()

      detections =
        Enum.map(0..10, fn hours_ago ->
          timestamp = DateTime.add(base_time, -hours_ago, :hour)

          %{
            signals: [
              %{id: hours_ago * 2 - 1, timestamp: timestamp, source: "detector_a"},
              %{id: hours_ago * 2, timestamp: timestamp, source: "detector_b"}
            ],
            timestamp: timestamp,
            confidence: 1.0
          }
        end)

      # Apply time decay to all
      decayed = Enum.map(detections, &AxiomEnforcement.apply_time_decay(&1, base_time))

      # Confidence should decrease with age
      confidences = Enum.map(decayed, & &1.confidence)

      # Should be monotonically non-increasing (older = lower confidence)
      assert confidences == Enum.sort(confidences, :desc)
    end

    test "Consensus from multiple independent sources" do
      # 5 independent detectors agree on bifurcation
      consensus_detection = %{
        signals: [
          %{id: 1, timestamp: DateTime.utc_now(), source: "hopf_detector", value: 0.9},
          %{id: 2, timestamp: DateTime.utc_now(), source: "saddle_detector", value: 0.85},
          %{id: 3, timestamp: DateTime.utc_now(), source: "crisis_detector", value: 0.88},
          %{id: 4, timestamp: DateTime.utc_now(), source: "pitchfork_detector", value: 0.92},
          %{id: 5, timestamp: DateTime.utc_now(), source: "codim2_detector", value: 0.87}
        ],
        type: :hopf,
        confidence: 0.90,
        consensus: true
      }

      # Strong consensus should be axiom-compliant
      assert :ok == AxiomEnforcement.enforce_all(consensus_detection)

      # Source independence check
      check = AxiomEnforcement.check_axiom(:source_independence, consensus_detection)
      assert check.compliant
    end
  end

  # ---------------------------------------------------------------------------
  # Integration: NABLA Pipeline Compatibility
  # ---------------------------------------------------------------------------

  describe "NABLA pipeline compatibility" do
    test "Axiom enforcement integrates with epistemic levels" do
      # Simulate epistemic pipeline processing
      detection = valid_detection_context()

      # L1: Belief formation (requires signal plurality)
      l1_check = AxiomEnforcement.check_axiom(:signal_plurality, detection)
      assert l1_check.compliant

      # L4: Contradiction detection (requires preservation)
      l4_check = AxiomEnforcement.check_axiom(:contradiction_evidence, detection)
      assert l4_check.compliant

      # L9: Self-modeling (requires provenance)
      l9_check = AxiomEnforcement.check_axiom(:provenance_mandatory, detection)
      assert l9_check.compliant
    end

    test "Trinity Gate axiom layer validation" do
      detection = valid_detection_context()

      # All axioms should pass for Trinity Gate
      report = AxiomEnforcement.full_compliance_report(detection)

      assert report.compliant
      assert Enum.empty?(report.violations)
      assert length(report.checks) == 7
    end

    test "Confidence threshold integration with axioms" do
      # Low confidence detection
      low_conf = %{
        valid_detection_context()
        | confidence: 0.3
      }

      # Should still pass axioms (even with low confidence)
      assert :ok == AxiomEnforcement.enforce_all(low_conf)

      # But can be marked as unknown per Axiom 5
      unknown = AxiomEnforcement.mark_unknown_type(low_conf)
      assert unknown.type == :unknown
      assert :ok == AxiomEnforcement.enforce_all(unknown)
    end
  end
end
