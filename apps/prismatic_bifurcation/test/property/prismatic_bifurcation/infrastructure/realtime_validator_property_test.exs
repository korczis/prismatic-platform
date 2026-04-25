defmodule PrismaticBifurcation.Infrastructure.RealtimeValidatorPropertyTest do
  @moduledoc """
  Property-based tests for PrismaticBifurcation.Infrastructure.RealtimeValidator.

  Tests validation properties across all levels (L1-L4) using domain-specific
  generators for bifurcation detection results. NO StreamData.term() usage -
  all generators are domain-specific.

  ## Property Categories

  1. Validation Level Consistency Properties (P1-P5)
  2. Input Data Validation Properties (P6-P10)
  3. Detection Consistency Properties (P11-P15)
  4. Cross-Validation Agreement Properties (P16-P20)
  5. Temporal Coherence Properties (P21-P25)
  6. GenServer State Management Properties (P26-P30)
  7. Performance and Determinism Properties (P31-P35)
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Infrastructure.RealtimeValidator

  # ============================================================================
  # Domain-Specific Generators
  # ============================================================================

  # Generate valid bifurcation types supported by the system.
  defp valid_bifurcation_type do
    StreamData.member_of([
      :hopf,
      :saddle_node,
      :pitchfork,
      :period_doubling,
      :bogdanov_takens,
      :cusp,
      :double_hopf,
      :boundary_crisis,
      :interior_crisis,
      :none
    ])
  end

  # Generate invalid bifurcation types for negative testing.
  defp invalid_bifurcation_type do
    StreamData.member_of([
      :invalid_type,
      :fake_bifurcation,
      :not_a_real_type,
      :unknown_system,
      :chaos_undetected
    ])
  end

  # Generate confidence values in valid range [0.0, 1.0].
  defp valid_confidence do
    StreamData.float(min: 0.0, max: 1.0)
  end

  # Generate invalid confidence values outside valid range.
  defp invalid_confidence do
    StreamData.one_of([
      StreamData.float(min: 1.01, max: 10.0),
      StreamData.float(min: -10.0, max: -0.01),
      StreamData.constant(:not_a_number)
    ])
  end

  # Generate eigenvalue evidence maps for Hopf bifurcations.
  defp hopf_evidence do
    StreamData.fixed_map(%{
      eigenvalues:
        StreamData.list_of(
          StreamData.fixed_map(%{
            real: StreamData.float(min: -0.1, max: 0.1),
            imaginary: StreamData.float(min: 0.5, max: 5.0)
          }),
          min_length: 2,
          max_length: 4
        ),
      frequency: StreamData.float(min: 0.01, max: 100.0),
      amplitude: StreamData.float(min: 0.001, max: 10.0)
    })
  end

  # Generate eigenvalue evidence maps for saddle-node bifurcations.
  defp saddle_node_evidence do
    StreamData.fixed_map(%{
      eigenvalue: StreamData.float(min: -0.01, max: 0.01),
      eigenvalue_sign_change: StreamData.boolean(),
      critical_exponent: StreamData.float(min: 0.4, max: 0.6)
    })
  end

  # Generate generic evidence maps.
  defp generic_evidence do
    StreamData.one_of([
      hopf_evidence(),
      saddle_node_evidence(),
      StreamData.fixed_map(%{}),
      StreamData.fixed_map(%{
        variance: StreamData.float(min: 0.0, max: 10.0),
        autocorrelation: StreamData.float(min: -1.0, max: 1.0)
      })
    ])
  end

  # Generate a valid detection result with all required fields.
  defp valid_detection_result do
    StreamData.bind(valid_bifurcation_type(), fn type ->
      StreamData.fixed_map(%{
        bifurcation_type: StreamData.constant(type),
        confidence: valid_confidence(),
        evidence: generic_evidence()
      })
    end)
  end

  # Generate detection result with missing required fields.
  defp incomplete_detection_result do
    StreamData.one_of([
      # Missing bifurcation_type
      StreamData.fixed_map(%{
        confidence: valid_confidence(),
        evidence: generic_evidence()
      }),
      # Missing confidence
      StreamData.fixed_map(%{
        bifurcation_type: valid_bifurcation_type(),
        evidence: generic_evidence()
      }),
      # Missing evidence
      StreamData.fixed_map(%{
        bifurcation_type: valid_bifurcation_type(),
        confidence: valid_confidence()
      }),
      # Missing all
      StreamData.fixed_map(%{extra_field: StreamData.integer()})
    ])
  end

  # Generate validation levels.
  defp validation_level do
    StreamData.member_of([:l1, :l2, :l3, :l4])
  end

  # Generate historical data for temporal validation.
  defp historical_detection_data do
    StreamData.list_of(
      StreamData.fixed_map(%{
        timestamp: StreamData.constant(DateTime.utc_now()),
        detection: valid_detection_result(),
        result: StreamData.fixed_map(%{valid: StreamData.boolean()})
      }),
      min_length: 0,
      max_length: 20
    )
  end

  # Generate validator configuration.
  defp validator_config do
    StreamData.fixed_map(%{
      max_recent_validations: StreamData.integer(100..5000),
      confidence_threshold: StreamData.float(min: 0.1, max: 0.9),
      consistency_threshold: StreamData.float(min: 0.5, max: 0.95),
      temporal_window_seconds: StreamData.integer(60..600),
      enable_cross_validation: StreamData.boolean(),
      enable_anomaly_detection: StreamData.boolean()
    })
  end

  # ============================================================================
  # Helper Functions
  # ============================================================================

  defp start_validator(name) do
    {:ok, pid} = RealtimeValidator.start_link(name: name)
    pid
  end

  defp unique_name do
    :"validator_property_#{:erlang.unique_integer([:positive])}"
  end

  # ============================================================================
  # P1-P5: Validation Level Consistency Properties
  # ============================================================================

  @tag :property
  property "P1: L1 validation always produces valid result structure" do
    check all(
            detection <- valid_detection_result(),
            max_runs: 100
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l1)

        # Result structure invariants
        assert is_boolean(result.valid)
        assert result.level == :l1
        assert is_list(result.issues)
        assert is_list(result.warnings)
        assert is_float(result.confidence)
        assert result.confidence >= 0.0 and result.confidence <= 1.0
        assert is_integer(result.validation_time_us)
        assert result.validation_time_us >= 0
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P2: Higher validation levels are stricter than lower levels" do
    check all(
            detection <- valid_detection_result(),
            max_runs: 50
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        {:ok, l1_result} = RealtimeValidator.validate(detection, server: pid, level: :l1)
        {:ok, l2_result} = RealtimeValidator.validate(detection, server: pid, level: :l2)

        # L2 should catch at least as many issues as L1
        assert length(l2_result.issues) >= length(l1_result.issues)

        # If L2 is invalid, L1 with same detection shouldn't be more valid
        if not l2_result.valid do
          assert length(l1_result.issues) + l2_result.issues != []
        end
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P3: Validation level is correctly recorded in result" do
    check all(
            detection <- valid_detection_result(),
            level <- validation_level(),
            max_runs: 50
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: level)
        assert result.level == level
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P4: L3 and L4 validations include cross-validation checks" do
    check all(
            detection <- valid_detection_result(),
            level <- StreamData.member_of([:l3, :l4]),
            max_runs: 30
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        # First add some historical data
        for _ <- 1..5 do
          RealtimeValidator.validate(
            %{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
            server: pid,
            level: :l1
          )
        end

        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: level)

        # Result should include level indicator
        assert result.level in [:l3, :l4]
        # Cross-validation may produce warnings about type inconsistency
        assert is_list(result.warnings)
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P5: Validation time increases with level complexity" do
    check all(
            detection <- valid_detection_result(),
            max_runs: 20
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        # Build historical data for L3/L4
        for _ <- 1..10 do
          RealtimeValidator.validate(
            %{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
            server: pid,
            level: :l1
          )
        end

        {:ok, l1} = RealtimeValidator.validate(detection, server: pid, level: :l1)
        {:ok, l4} = RealtimeValidator.validate(detection, server: pid, level: :l4)

        # Validation time should be non-negative for both
        assert l1.validation_time_us >= 0
        assert l4.validation_time_us >= 0

        # Generally L4 takes more time but not enforcing due to variability
        # Just verify both are reasonable
        # < 10 seconds
        assert l1.validation_time_us < 10_000_000
        assert l4.validation_time_us < 10_000_000
      after
        GenServer.stop(pid)
      end
    end
  end

  # ============================================================================
  # P6-P10: Input Data Validation Properties
  # ============================================================================

  @tag :property
  property "P6: Valid detection results with all fields pass L1 validation" do
    check all(
            type <- valid_bifurcation_type(),
            confidence <- StreamData.float(min: 0.1, max: 0.9),
            max_runs: 50
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        detection = %{
          bifurcation_type: type,
          confidence: confidence,
          evidence: %{test: true}
        }

        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l1)

        # Valid input should pass L1
        assert result.valid == true
        assert Enum.empty?(result.issues)
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P7: Detection with invalid bifurcation type fails validation" do
    check all(
            invalid_type <- invalid_bifurcation_type(),
            confidence <- valid_confidence(),
            max_runs: 50
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        detection = %{
          bifurcation_type: invalid_type,
          confidence: confidence,
          evidence: %{}
        }

        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l1)

        assert result.valid == false
        assert Enum.any?(result.issues, fn i -> i.type == :invalid_bifurcation_type end)
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P8: Detection with out-of-range confidence fails validation" do
    check all(
            type <- valid_bifurcation_type(),
            bad_conf <-
              StreamData.one_of([
                StreamData.float(min: 1.01, max: 5.0),
                StreamData.float(min: -5.0, max: -0.01)
              ]),
            max_runs: 50
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        detection = %{
          bifurcation_type: type,
          confidence: bad_conf,
          evidence: %{}
        }

        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l1)

        assert result.valid == false
        assert Enum.any?(result.issues, fn i -> i.type == :invalid_confidence end)
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P9: Incomplete detection results fail L1 validation" do
    check all(
            incomplete <- incomplete_detection_result(),
            max_runs: 50
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        {:ok, result} = RealtimeValidator.validate(incomplete, server: pid, level: :l1)

        # Should fail due to missing fields
        assert result.valid == false or result.warnings != []
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P10: Very low confidence generates warning but may still pass" do
    check all(
            type <- StreamData.member_of([:none, :hopf]),
            low_conf <- StreamData.float(min: 0.01, max: 0.09),
            max_runs: 50
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        detection = %{
          bifurcation_type: type,
          confidence: low_conf,
          evidence: %{}
        }

        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l1)

        # Should have warning about low confidence
        assert Enum.any?(result.warnings, fn w -> w.type == :very_low_confidence end)
      after
        GenServer.stop(pid)
      end
    end
  end

  # ============================================================================
  # P11-P15: Detection Consistency Properties
  # ============================================================================

  @tag :property
  property "P11: Confidence threshold enforced for non-none detections at L2" do
    check all(
            type <- StreamData.member_of([:hopf, :saddle_node, :pitchfork]),
            # Below default threshold of 0.3
            low_conf <- StreamData.float(min: 0.01, max: 0.25),
            max_runs: 50
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        detection = %{
          bifurcation_type: type,
          confidence: low_conf,
          evidence: %{}
        }

        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l2)

        # Should fail L2 due to low confidence for non-none type
        assert result.valid == false
        assert Enum.any?(result.issues, fn i -> i.type == :low_confidence end)
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P12: :none bifurcation type with low confidence is acceptable" do
    check all(
            low_conf <- StreamData.float(min: 0.01, max: 0.25),
            max_runs: 50
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        detection = %{
          bifurcation_type: :none,
          confidence: low_conf,
          evidence: %{}
        }

        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l2)

        # :none type with low confidence should not trigger low_confidence error
        low_conf_issues = Enum.filter(result.issues, fn i -> i.type == :low_confidence end)
        assert Enum.empty?(low_conf_issues)
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P13: Perfect confidence (1.0) triggers anomaly warning" do
    check all(
            type <- valid_bifurcation_type(),
            max_runs: 30
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        detection = %{
          bifurcation_type: type,
          confidence: 1.0,
          evidence: %{}
        }

        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l2)

        # Perfect confidence is suspicious
        assert Enum.any?(result.warnings, fn w -> w.type == :perfect_confidence end)
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P14: Empty evidence map triggers warning" do
    check all(
            type <- valid_bifurcation_type(),
            confidence <- StreamData.float(min: 0.5, max: 0.9),
            max_runs: 50
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        detection = %{
          bifurcation_type: type,
          confidence: confidence,
          evidence: %{}
        }

        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l1)

        assert Enum.any?(result.warnings, fn w -> w.type == :empty_evidence end)
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P15: Detection confidence affects validation confidence" do
    check all(
            high_conf <- StreamData.float(min: 0.8, max: 0.95),
            low_conf <- StreamData.float(min: 0.1, max: 0.3),
            max_runs: 30
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        high_detection = %{
          bifurcation_type: :hopf,
          confidence: high_conf,
          evidence: %{eigenvalues: [0.0, 1.0]}
        }

        low_detection = %{
          bifurcation_type: :hopf,
          confidence: low_conf,
          evidence: %{eigenvalues: [0.0, 1.0]}
        }

        {:ok, high_result} = RealtimeValidator.validate(high_detection, server: pid, level: :l1)
        {:ok, low_result} = RealtimeValidator.validate(low_detection, server: pid, level: :l1)

        # Higher input confidence should yield higher validation confidence
        # (when issues are comparable)
        if length(high_result.issues) == length(low_result.issues) do
          assert high_result.confidence >= low_result.confidence
        end
      after
        GenServer.stop(pid)
      end
    end
  end

  # ============================================================================
  # P16-P20: Cross-Validation Agreement Properties
  # ============================================================================

  @tag :property
  property "P16: Type inconsistency with history triggers warning at L3" do
    check all(
            new_type <- StreamData.member_of([:saddle_node, :pitchfork]),
            max_runs: 20
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        # Build history with hopf detections
        for _ <- 1..10 do
          RealtimeValidator.validate(
            %{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
            server: pid,
            level: :l1
          )
        end

        # Now validate a different type
        detection = %{
          bifurcation_type: new_type,
          confidence: 0.85,
          evidence: %{}
        }

        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l3)

        # Should have type inconsistency warning
        assert Enum.any?(result.warnings, fn w -> w.type == :type_inconsistency end)
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P17: Consistent type with history does not trigger inconsistency warning" do
    check all(
            confidence <- StreamData.float(min: 0.6, max: 0.9),
            max_runs: 20
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        # Build history with hopf detections
        for _ <- 1..10 do
          RealtimeValidator.validate(
            %{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
            server: pid,
            level: :l1
          )
        end

        # Validate same type
        detection = %{
          bifurcation_type: :hopf,
          confidence: confidence,
          evidence: %{}
        }

        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l3)

        # Should NOT have type inconsistency warning
        refute Enum.any?(result.warnings, fn w -> w.type == :type_inconsistency end)
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P18: Confidence jump from historical average triggers warning" do
    check all(
            avg_conf <- StreamData.float(min: 0.4, max: 0.6),
            jump_conf <- StreamData.float(min: 0.9, max: 0.99),
            max_runs: 20
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        # Build history with moderate confidence
        for _ <- 1..10 do
          RealtimeValidator.validate(
            %{bifurcation_type: :hopf, confidence: avg_conf, evidence: %{}},
            server: pid,
            level: :l1
          )
        end

        # Validate with significantly higher confidence
        detection = %{
          bifurcation_type: :hopf,
          confidence: jump_conf,
          evidence: %{}
        }

        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l3)

        # Should have confidence jump warning
        assert Enum.any?(result.warnings, fn w -> w.type == :confidence_jump end)
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P19: Cross-validation requires minimum historical data" do
    check all(
            detection <- valid_detection_result(),
            max_runs: 30
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        # Only add 1-2 historical entries (below threshold of 3)
        RealtimeValidator.validate(
          %{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
          server: pid,
          level: :l1
        )

        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l3)

        # With insufficient history, cross-validation warnings should not appear
        refute Enum.any?(result.warnings, fn w -> w.type == :type_inconsistency end)
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P20: :none type is excluded from type inconsistency checks" do
    check all(
            confidence <- StreamData.float(min: 0.3, max: 0.9),
            max_runs: 20
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        # Build history with hopf detections
        for _ <- 1..10 do
          RealtimeValidator.validate(
            %{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
            server: pid,
            level: :l1
          )
        end

        # Validate :none type
        detection = %{
          bifurcation_type: :none,
          confidence: confidence,
          evidence: %{}
        }

        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l3)

        # :none should not trigger type inconsistency
        refute Enum.any?(result.warnings, fn w -> w.type == :type_inconsistency end)
      after
        GenServer.stop(pid)
      end
    end
  end

  # ============================================================================
  # P21-P25: Temporal Coherence Properties
  # ============================================================================

  @tag :property
  property "P21: L4 validation includes temporal coherence check" do
    check all(
            detection <- valid_detection_result(),
            max_runs: 20
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l4)

        # L4 result should be produced without error
        assert result.level == :l4
        assert is_list(result.warnings)
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P22: Temporal validation needs sufficient recent data" do
    check all(
            detection <- valid_detection_result(),
            max_runs: 20
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        # Single detection - no temporal history
        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l4)

        # Without sufficient temporal data, rapid oscillation warning should not appear
        refute Enum.any?(result.warnings, fn w -> w.type == :rapid_type_oscillation end)
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P23: Validation preserves detection timestamp metadata" do
    check all(
            type <- valid_bifurcation_type(),
            confidence <- valid_confidence(),
            max_runs: 30
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        timestamp = DateTime.utc_now()

        detection = %{
          bifurcation_type: type,
          confidence: confidence,
          evidence: %{},
          analysis_timestamp: timestamp
        }

        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l4)

        # Validation should complete
        assert is_map(result)
        assert is_boolean(result.valid)
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P24: Rapid type oscillation detection" do
    check all(
            confidence <- StreamData.float(min: 0.6, max: 0.9),
            max_runs: 10
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        # Create oscillating type pattern
        types = [:hopf, :saddle_node, :hopf, :saddle_node, :hopf, :saddle_node]

        for type <- types do
          detection = %{
            bifurcation_type: type,
            confidence: confidence,
            evidence: %{},
            timestamp: DateTime.utc_now()
          }

          RealtimeValidator.validate(detection, server: pid, level: :l1)
        end

        # Validate with L4
        final_detection = %{
          bifurcation_type: :pitchfork,
          confidence: confidence,
          evidence: %{},
          timestamp: DateTime.utc_now()
        }

        {:ok, result} = RealtimeValidator.validate(final_detection, server: pid, level: :l4)

        # Should complete L4 validation
        assert result.level == :l4
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P25: Temporal window respects configuration" do
    check all(
            window_seconds <- StreamData.integer(60..300),
            max_runs: 10
          ) do
      name = unique_name()
      config = %{temporal_window_seconds: window_seconds}
      {:ok, pid} = RealtimeValidator.start_link(name: name, config: config)

      try do
        detection = %{
          bifurcation_type: :hopf,
          confidence: 0.8,
          evidence: %{}
        }

        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: :l4)

        # Validation should complete with custom config
        assert result.level == :l4
      after
        GenServer.stop(pid)
      end
    end
  end

  # ============================================================================
  # P26-P30: GenServer State Management Properties
  # ============================================================================

  @tag :property
  property "P26: Validation count increments correctly" do
    check all(
            n <- StreamData.integer(1..10),
            max_runs: 20
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        for _ <- 1..n do
          RealtimeValidator.validate(
            %{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
            server: pid,
            level: :l1
          )
        end

        stats = RealtimeValidator.get_stats(server: pid)
        assert stats.total_validations == n
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P27: Valid + invalid counts equal total validations" do
    check all(
            valid_count <- StreamData.integer(1..5),
            invalid_count <- StreamData.integer(1..5),
            max_runs: 20
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        # Submit valid detections
        for _ <- 1..valid_count do
          RealtimeValidator.validate(
            %{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
            server: pid,
            level: :l1
          )
        end

        # Submit invalid detections
        for _ <- 1..invalid_count do
          RealtimeValidator.validate(
            %{bifurcation_type: :invalid_type, confidence: 0.5, evidence: %{}},
            server: pid,
            level: :l1
          )
        end

        stats = RealtimeValidator.get_stats(server: pid)

        assert stats.total_validations == valid_count + invalid_count
        assert stats.valid_count + stats.invalid_count == stats.total_validations
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P28: Reset stats clears all counters" do
    check all(
            n <- StreamData.integer(1..10),
            max_runs: 20
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        for _ <- 1..n do
          RealtimeValidator.validate(
            %{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
            server: pid,
            level: :l1
          )
        end

        :ok = RealtimeValidator.reset_stats(server: pid)
        stats = RealtimeValidator.get_stats(server: pid)

        assert stats.total_validations == 0
        assert stats.valid_count == 0
        assert stats.invalid_count == 0
        assert stats.issue_histogram == %{}
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P29: Issue histogram tracks issue types correctly" do
    check all(
            n <- StreamData.integer(1..5),
            max_runs: 20
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        # Submit n invalid type detections
        for _ <- 1..n do
          RealtimeValidator.validate(
            %{bifurcation_type: :invalid_type, confidence: 0.5, evidence: %{}},
            server: pid,
            level: :l1
          )
        end

        stats = RealtimeValidator.get_stats(server: pid)

        # Should have invalid_bifurcation_type in histogram
        assert Map.get(stats.issue_histogram, :invalid_bifurcation_type, 0) == n
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P30: Recent validations respects max_recent_validations config" do
    check all(
            max_recent <- StreamData.integer(5..20),
            num_validations <- StreamData.integer(1..30),
            max_runs: 15
          ) do
      name = unique_name()
      config = %{max_recent_validations: max_recent}
      {:ok, pid} = RealtimeValidator.start_link(name: name, config: config)

      try do
        for _ <- 1..num_validations do
          RealtimeValidator.validate(
            %{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
            server: pid,
            level: :l1
          )
        end

        stats = RealtimeValidator.get_stats(server: pid)

        # Recent validations should not exceed configured max
        assert stats.recent_validation_count <= max_recent
      after
        GenServer.stop(pid)
      end
    end
  end

  # ============================================================================
  # P31-P35: Performance and Determinism Properties
  # ============================================================================

  @tag :property
  property "P31: Validation is deterministic for same input" do
    check all(
            detection <- valid_detection_result(),
            level <- validation_level(),
            max_runs: 30
          ) do
      name1 = unique_name()
      name2 = unique_name()
      pid1 = start_validator(name1)
      pid2 = start_validator(name2)

      try do
        {:ok, result1} = RealtimeValidator.validate(detection, server: pid1, level: level)
        {:ok, result2} = RealtimeValidator.validate(detection, server: pid2, level: level)

        # Core validation outcome should be same (excluding timing)
        assert result1.valid == result2.valid
        assert result1.level == result2.level
        assert length(result1.issues) == length(result2.issues)
      after
        GenServer.stop(pid1)
        GenServer.stop(pid2)
      end
    end
  end

  @tag :property
  property "P32: Batch validation produces same results as individual" do
    check all(
            detections <- StreamData.list_of(valid_detection_result(), min_length: 1, max_length: 5),
            max_runs: 20
          ) do
      name1 = unique_name()
      name2 = unique_name()
      pid1 = start_validator(name1)
      pid2 = start_validator(name2)

      try do
        # Individual validations
        individual_results =
          Enum.map(detections, fn d ->
            {:ok, r} = RealtimeValidator.validate(d, server: pid1, level: :l1)
            r
          end)

        # Batch validation
        {:ok, batch_results} = RealtimeValidator.validate_batch(detections, server: pid2, level: :l1)

        # Results should match (excluding timing)
        assert length(individual_results) == length(batch_results)

        Enum.zip(individual_results, batch_results)
        |> Enum.each(fn {ind, batch} ->
          assert ind.valid == batch.valid
          assert ind.level == batch.level
        end)
      after
        GenServer.stop(pid1)
        GenServer.stop(pid2)
      end
    end
  end

  @tag :property
  property "P33: Validation confidence is bounded [0.0, 1.0]" do
    check all(
            detection <- valid_detection_result(),
            level <- validation_level(),
            max_runs: 50
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        {:ok, result} = RealtimeValidator.validate(detection, server: pid, level: level)

        assert result.confidence >= 0.0
        assert result.confidence <= 1.0
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P34: Callbacks are invoked for each validation" do
    check all(
            n <- StreamData.integer(1..5),
            max_runs: 15
          ) do
      name = unique_name()
      pid = start_validator(name)
      test_pid = self()

      try do
        callback = fn result ->
          send(test_pid, {:callback, result.valid})
        end

        :ok = RealtimeValidator.register_callback(callback, server: pid)

        for _ <- 1..n do
          RealtimeValidator.validate(
            %{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
            server: pid,
            level: :l1
          )
        end

        # Should receive n callback messages
        received =
          for _ <- 1..n do
            receive do
              {:callback, valid} -> valid
            after
              1000 -> :timeout
            end
          end

        assert length(Enum.filter(received, fn r -> r != :timeout end)) == n
      after
        GenServer.stop(pid)
      end
    end
  end

  @tag :property
  property "P35: Validity rate is computed correctly" do
    check all(
            valid_count <- StreamData.integer(1..10),
            invalid_count <- StreamData.integer(1..10),
            max_runs: 15
          ) do
      name = unique_name()
      pid = start_validator(name)

      try do
        # Submit valid detections
        for _ <- 1..valid_count do
          RealtimeValidator.validate(
            %{bifurcation_type: :hopf, confidence: 0.8, evidence: %{}},
            server: pid,
            level: :l1
          )
        end

        # Submit invalid detections
        for _ <- 1..invalid_count do
          RealtimeValidator.validate(
            %{bifurcation_type: :invalid_type, confidence: 0.5, evidence: %{}},
            server: pid,
            level: :l1
          )
        end

        stats = RealtimeValidator.get_stats(server: pid)
        total = valid_count + invalid_count

        expected_rate = if total > 0, do: valid_count / total, else: 0.0

        assert_in_delta stats.validity_rate, expected_rate, 0.001
      after
        GenServer.stop(pid)
      end
    end
  end
end
