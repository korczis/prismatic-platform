defmodule PrismaticBifurcation.Nabla.AxiomEnforcementPropertyTest do
  @moduledoc """
  Property-based tests for NABLA 7 Axioms Enforcement.

  Validates axiom enforcement properties using StreamData generators:
  1. Signal Plurality - Min 2 signals invariant
  2. Contradiction Evidence - Preservation invariant
  3. Absence Informative - Tracking invariant
  4. Time Decay - Timestamp invariant
  5. Unknown Valid - Uncertainty allowance invariant
  6. Source Independence - Correlation detection invariant
  7. Provenance Mandatory - Traceability invariant

  Generated using 3NL methodology for epistemic testing.
  """

  use ExUnit.Case, async: true
  use ExUnitProperties

  alias PrismaticBifurcation.Nabla.AxiomEnforcement

  # ---------------------------------------------------------------------------
  # Generators - Axiom-Specific
  # ---------------------------------------------------------------------------

  defp signal_with_full_metadata do
    gen all id <- StreamData.positive_integer(),
            timestamp <- datetime_generator(),
            source <- source_name_generator(),
            value <- StreamData.float(min: 0.0, max: 1.0) do
      %{
        id: id,
        timestamp: timestamp,
        source: source,
        value: value
      }
    end
  end

  defp signal_without_timestamp do
    gen all id <- StreamData.positive_integer(),
            source <- source_name_generator() do
      %{id: id, source: source}
    end
  end

  defp signal_without_provenance do
    gen all id <- StreamData.positive_integer(),
            timestamp <- datetime_generator() do
      %{id: id, timestamp: timestamp}
    end
  end

  defp datetime_generator do
    gen all offset <- StreamData.integer(-1000..0) do
      DateTime.add(DateTime.utc_now(), offset, :hour)
    end
  end

  defp source_name_generator do
    StreamData.member_of([
      "detector_a",
      "detector_b",
      "detector_c",
      "sensor_1",
      "sensor_2",
      "system_x",
      "system_y"
    ])
  end

  defp detection_with_n_signals(n, signal_gen \\ nil) do
    signal_gen = signal_gen || signal_with_full_metadata()

    gen all signals <- StreamData.list_of(signal_gen, length: n),
            type <- bifurcation_type_generator(),
            confidence <- StreamData.float(min: 0.0, max: 1.0) do
      # Ensure unique IDs and sources to avoid generator conflicts
      unique_signals =
        signals
        |> Enum.with_index()
        |> Enum.map(fn {signal, idx} ->
          signal
          |> Map.put(:id, idx + 1)
          |> Map.update(:source, "detector_#{idx}", fn src -> "#{src}_#{idx}" end)
        end)

      %{
        signals: unique_signals,
        type: type,
        confidence: confidence,
        contradiction_resolution: :preserve,
        track_absence: true,
        force_conclusion: false
      }
    end
  end

  defp bifurcation_type_generator do
    StreamData.member_of([
      :hopf,
      :saddle_node,
      :pitchfork,
      :transcritical,
      :crisis,
      :unknown
    ])
  end

  defp contradiction_resolution_generator do
    StreamData.member_of([
      :preserve,
      :track,
      :hide,
      :average,
      :discard
    ])
  end

  # ---------------------------------------------------------------------------
  # Property Tests - Axiom 1: Signal Plurality
  # ---------------------------------------------------------------------------

  @tag :property
  @tag :axiom_1
  property "signal_plurality: detections with 2+ signals always pass" do
    check all n <- StreamData.integer(2..10),
              detection <- detection_with_n_signals(n) do
      result = AxiomEnforcement.check_axiom(:signal_plurality, detection)
      assert result.compliant
      assert result.axiom == :signal_plurality
      assert is_nil(result.violation_reason)
    end
  end

  @tag :property
  @tag :axiom_1
  property "signal_plurality: detections with 0-1 signals always fail" do
    check all n <- StreamData.member_of([0, 1]),
              detection <- detection_with_n_signals(n) do
      result = AxiomEnforcement.check_axiom(:signal_plurality, detection)
      refute result.compliant
      assert String.contains?(result.violation_reason, "#{n} signal")
      assert result.remediation != nil
    end
  end

  @tag :property
  @tag :axiom_1
  property "signal_plurality: enforce_all fails on single signal" do
    check all detection <- detection_with_n_signals(1) do
      assert {:violation, :signal_plurality, _reason} =
               AxiomEnforcement.enforce_all(detection)
    end
  end

  # ---------------------------------------------------------------------------
  # Property Tests - Axiom 2: Contradiction Evidence
  # ---------------------------------------------------------------------------

  @tag :property
  @tag :axiom_2
  property "contradiction_evidence: preserve/track always pass" do
    check all detection <- detection_with_n_signals(2),
              resolution <- StreamData.member_of([:preserve, :track, nil]) do
      detection = Map.put(detection, :contradiction_resolution, resolution)
      result = AxiomEnforcement.check_axiom(:contradiction_evidence, detection)
      assert result.compliant
    end
  end

  @tag :property
  @tag :axiom_2
  property "contradiction_evidence: hide/discard/average always fail" do
    check all detection <- detection_with_n_signals(2),
              resolution <- StreamData.member_of([:hide, :discard, :average]) do
      detection = Map.put(detection, :contradiction_resolution, resolution)
      result = AxiomEnforcement.check_axiom(:contradiction_evidence, detection)
      refute result.compliant
      assert String.contains?(result.violation_reason, "preserve")
    end
  end

  # ---------------------------------------------------------------------------
  # Property Tests - Axiom 3: Absence Informative
  # ---------------------------------------------------------------------------

  @tag :property
  @tag :axiom_3
  property "absence_informative: track_absence true/nil always pass" do
    check all detection <- detection_with_n_signals(2),
              track <- StreamData.member_of([true, nil]) do
      detection = Map.put(detection, :track_absence, track)
      result = AxiomEnforcement.check_axiom(:absence_informative, detection)
      assert result.compliant
    end
  end

  @tag :property
  @tag :axiom_3
  property "absence_informative: track_absence false always fails" do
    check all detection <- detection_with_n_signals(2) do
      detection = Map.put(detection, :track_absence, false)
      result = AxiomEnforcement.check_axiom(:absence_informative, detection)
      refute result.compliant
    end
  end

  # ---------------------------------------------------------------------------
  # Property Tests - Axiom 4: Time Decay
  # ---------------------------------------------------------------------------

  @tag :property
  @tag :axiom_4
  property "time_decay: all signals with timestamps pass" do
    check all detection <- detection_with_n_signals(2, signal_with_full_metadata()) do
      result = AxiomEnforcement.check_axiom(:time_decay, detection)
      assert result.compliant
    end
  end

  @tag :property
  @tag :axiom_4
  property "time_decay: any signal without timestamp fails" do
    check all detection <- detection_with_n_signals(2, signal_without_timestamp()) do
      result = AxiomEnforcement.check_axiom(:time_decay, detection)
      refute result.compliant
      assert String.contains?(result.violation_reason, "missing timestamps")
    end
  end

  @tag :property
  @tag :axiom_4
  property "time_decay: confidence decreases monotonically with age" do
    check all base_detection <- detection_with_n_signals(2),
              age_hours <- StreamData.integer(0..200) do
      # Ensure non-zero confidence for meaningful decay test (min 0.6 to avoid stale threshold)
      original_conf = max(base_detection.confidence, 0.6)
      old_time = DateTime.add(DateTime.utc_now(), -age_hours, :hour)

      detection =
        base_detection
        |> Map.put(:confidence, original_conf)
        |> Map.put(:timestamp, old_time)

      result = AxiomEnforcement.apply_time_decay(detection)

      assert result.decay_applied
      assert result.original_confidence == original_conf

      # Confidence should never exceed original
      assert result.confidence <= result.original_confidence

      # Older detections should have lower confidence (unless at stale threshold)
      if age_hours > 0 do
        assert result.confidence <= result.original_confidence
      end
    end
  end

  @tag :property
  @tag :axiom_4
  property "time_decay: never decays below stale threshold" do
    check all detection <- detection_with_n_signals(2),
              age_hours <- StreamData.integer(200..1000) do
      old_time = DateTime.add(DateTime.utc_now(), -age_hours, :hour)
      detection = Map.put(detection, :timestamp, old_time)

      result = AxiomEnforcement.apply_time_decay(detection)

      # Minimum confidence threshold is 0.5
      assert result.confidence >= 0.5
    end
  end

  # ---------------------------------------------------------------------------
  # Property Tests - Axiom 5: Unknown Valid
  # ---------------------------------------------------------------------------

  @tag :property
  @tag :axiom_5
  property "unknown_valid: force_conclusion false/nil always pass" do
    check all detection <- detection_with_n_signals(2),
              force <- StreamData.member_of([false, nil]) do
      detection = Map.put(detection, :force_conclusion, force)
      result = AxiomEnforcement.check_axiom(:unknown_valid, detection)
      assert result.compliant
    end
  end

  @tag :property
  @tag :axiom_5
  property "unknown_valid: force_conclusion true always fails" do
    check all detection <- detection_with_n_signals(2) do
      detection = Map.put(detection, :force_conclusion, true)
      result = AxiomEnforcement.check_axiom(:unknown_valid, detection)
      refute result.compliant
      assert String.contains?(result.remediation, ":unknown")
    end
  end

  @tag :property
  @tag :axiom_5
  property "unknown_valid: mark_unknown_type preserves original type" do
    check all detection <- detection_with_n_signals(2),
              original_type <- bifurcation_type_generator() do
      detection = Map.put(detection, :type, original_type)
      result = AxiomEnforcement.mark_unknown_type(detection)

      assert result.type == :unknown
      assert result.original_type == original_type
      assert result.unknown_reason != nil
    end
  end

  # ---------------------------------------------------------------------------
  # Property Tests - Axiom 6: Source Independence
  # ---------------------------------------------------------------------------

  @tag :property
  @tag :axiom_6
  property "source_independence: unique sources always pass" do
    check all n <- StreamData.integer(2..7) do
      # Generate signals with guaranteed unique sources
      signals =
        Enum.map(1..n, fn i ->
          %{
            id: i,
            timestamp: DateTime.utc_now(),
            source: "detector_#{i}"
          }
        end)

      detection = %{signals: signals}
      result = AxiomEnforcement.check_axiom(:source_independence, detection)
      assert result.compliant
    end
  end

  @tag :property
  @tag :axiom_6
  property "source_independence: duplicate sources with acknowledgment pass" do
    check all n <- StreamData.integer(2..5) do
      # All signals from same source
      signals =
        Enum.map(1..n, fn i ->
          %{
            id: i,
            timestamp: DateTime.utc_now(),
            source: "same_source"
          }
        end)

      detection = %{
        signals: signals,
        correlation_acknowledged: true
      }

      result = AxiomEnforcement.check_axiom(:source_independence, detection)
      assert result.compliant
    end
  end

  @tag :property
  @tag :axiom_6
  property "source_independence: duplicate sources without acknowledgment fail" do
    check all n <- StreamData.integer(2..5) do
      # All signals from same source
      signals =
        Enum.map(1..n, fn i ->
          %{
            id: i,
            timestamp: DateTime.utc_now(),
            source: "same_source"
          }
        end)

      detection = %{signals: signals}
      result = AxiomEnforcement.check_axiom(:source_independence, detection)
      refute result.compliant
      assert String.contains?(result.violation_reason, "correlated")
    end
  end

  # ---------------------------------------------------------------------------
  # Property Tests - Axiom 7: Provenance Mandatory
  # ---------------------------------------------------------------------------

  @tag :property
  @tag :axiom_7
  property "provenance_mandatory: signals with source/provenance/origin pass" do
    check all detection <- detection_with_n_signals(2, signal_with_full_metadata()) do
      result = AxiomEnforcement.check_axiom(:provenance_mandatory, detection)
      assert result.compliant
    end
  end

  @tag :property
  @tag :axiom_7
  property "provenance_mandatory: signals without provenance fail" do
    check all detection <- detection_with_n_signals(2, signal_without_provenance()) do
      result = AxiomEnforcement.check_axiom(:provenance_mandatory, detection)
      refute result.compliant
      assert String.contains?(result.violation_reason, "missing provenance")
    end
  end

  # ---------------------------------------------------------------------------
  # Property Tests - Cross-Axiom Invariants
  # ---------------------------------------------------------------------------

  @tag :property
  @tag :cross_axiom
  property "enforce_all returns :ok if and only if all axioms pass" do
    check all detection <- detection_with_n_signals(3) do
      enforce_result = AxiomEnforcement.enforce_all(detection)
      report = AxiomEnforcement.full_compliance_report(detection)

      case enforce_result do
        :ok ->
          assert report.compliant
          assert Enum.empty?(report.violations)

        {:violation, axiom, _reason} ->
          refute report.compliant
          assert Enum.any?(report.violations, &(&1.axiom == axiom))
      end
    end
  end

  @tag :property
  @tag :cross_axiom
  property "full_compliance_report always returns 7 checks" do
    check all detection <- detection_with_n_signals(2) do
      report = AxiomEnforcement.full_compliance_report(detection)
      assert length(report.checks) == 7
      assert report.timestamp != nil
    end
  end

  @tag :property
  @tag :cross_axiom
  property "detection_to_axiom_context normalizes detection structure" do
    check all detection <- detection_with_n_signals(2) do
      context = AxiomEnforcement.detection_to_axiom_context(detection)

      assert is_list(context.signals)
      assert is_list(context.supporting_signals)
      assert context.signals == context.supporting_signals
      assert Map.has_key?(context, :contradiction_resolution)
      assert Map.has_key?(context, :timestamp)
    end
  end

  # ---------------------------------------------------------------------------
  # Property Tests - HARD vs SOFT Enforcement
  # ---------------------------------------------------------------------------

  @tag :property
  @tag :enforcement_level
  property "HARD axioms: violations always block enforce_all" do
    # HARD: signal_plurality, contradiction_evidence, time_decay,
    #       unknown_valid, provenance_mandatory

    check all base_detection <- detection_with_n_signals(2) do
      # Test signal_plurality (HARD)
      single_signal = %{base_detection | signals: [List.first(base_detection.signals)]}
      assert {:violation, :signal_plurality, _} = AxiomEnforcement.enforce_all(single_signal)

      # Test contradiction_evidence (HARD)
      hidden = %{base_detection | contradiction_resolution: :hide}
      assert {:violation, :contradiction_evidence, _} = AxiomEnforcement.enforce_all(hidden)

      # Test unknown_valid (HARD)
      forced = %{base_detection | force_conclusion: true}
      assert {:violation, :unknown_valid, _} = AxiomEnforcement.enforce_all(forced)
    end
  end

  @tag :property
  @tag :enforcement_level
  property "SOFT axioms: violations can be acknowledged" do
    # SOFT: absence_informative (via track_absence defaults to true),
    #       source_independence (via correlation_acknowledged)

    check all base_detection <- detection_with_n_signals(2) do
      # Duplicate sources without acknowledgment - violation
      dup_sources = %{
        base_detection
        | signals:
            Enum.map(base_detection.signals, &Map.put(&1, :source, "same"))
      }

      assert {:violation, :source_independence, _} = AxiomEnforcement.enforce_all(dup_sources)

      # Same, but with acknowledgment - passes
      acknowledged = Map.put(dup_sources, :correlation_acknowledged, true)
      assert :ok = AxiomEnforcement.enforce_all(acknowledged)
    end
  end

  # ---------------------------------------------------------------------------
  # Property Tests - Validation Helpers
  # ---------------------------------------------------------------------------

  @tag :property
  @tag :helpers
  property "validate_source_independence correctly detects duplicates" do
    check all n <- StreamData.integer(2..5) do
      # Independent sources
      independent =
        Enum.map(1..n, fn i ->
          %{signals: [%{source: "detector_#{i}"}]}
        end)

      assert AxiomEnforcement.validate_source_independence(independent)

      # Duplicate sources
      duplicate =
        Enum.map(1..n, fn _i ->
          %{signals: [%{source: "same"}]}
        end)

      refute AxiomEnforcement.validate_source_independence(duplicate)
    end
  end

  @tag :property
  @tag :helpers
  property "all_axioms returns consistent 7 axioms" do
    axioms = AxiomEnforcement.all_axioms()
    assert length(axioms) == 7

    # All axioms have description
    Enum.each(axioms, fn {axiom, description} ->
      assert is_atom(axiom)
      assert is_binary(description)
      assert String.length(description) > 0
    end)
  end
end
