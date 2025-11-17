defmodule Prismatic.Coherence.DetectorTest do
  use ExUnit.Case, async: true
  doctest Prismatic.Coherence.Detector

  alias Prismatic.Blackboard.Frame
  alias Prismatic.Coherence.Detector

  doctest Detector

  describe "detect/2" do
    test "returns empty list for coherent frames" do
      frames = [
        Frame.new(:user_input, :raw, %{query: "test"}),
        Frame.new(:analysis, :features, %{intent: "search"})
      ]

      assert {:ok, violations} = Detector.detect(frames)
      assert violations == []
    end

    test "detects contradictions" do
      frame1 = Frame.new(:analysis, :features, %{status: "active"})
      frame2 = Frame.new(:analysis, :features, %{status: "inactive"})
      frames = [frame1, frame2]

      assert {:ok, violations} = Detector.detect(frames)
      assert length(violations) > 0

      contradiction = Enum.find(violations, &(&1.type == :contradiction))
      assert contradiction != nil
      assert contradiction.severity in [:low, :medium, :high, :critical]
    end

    test "detects temporal inconsistencies" do
      old_time = DateTime.add(DateTime.utc_now(), -7200, :second)

      frame =
        Frame.new(:analysis, :raw, %{data: "old"})
        |> Map.put(:meta, %{
          created_at: old_time,
          version: 1,
          source: "test",
          provenance: %{}
        })

      frames = [frame]

      assert {:ok, violations} = Detector.detect(frames, temporal_threshold_seconds: 3600)
      assert length(violations) > 0

      temporal = Enum.find(violations, &(&1.type == :temporal_inconsistency))
      assert temporal != nil
      assert temporal.severity in [:low, :medium, :high, :critical]
    end

    test "detects logic violations with invalid confidence" do
      frame = Frame.new(:analysis, :features, %{confidence: 1.5, data: "test"})
      frames = [frame]

      assert {:ok, violations} = Detector.detect(frames)
      assert length(violations) > 0

      logic = Enum.find(violations, &(&1.type == :logic_violation))
      assert logic != nil
      assert logic.description =~ "confidence"
    end

    test "detects data integrity issues with empty slots" do
      frame = Frame.new(:analysis, :features, %{})
      frames = [frame]

      assert {:ok, violations} = Detector.detect(frames)
      assert length(violations) > 0

      integrity = Enum.find(violations, &(&1.type == :data_integrity))
      assert integrity != nil
      assert integrity.description =~ "empty slots"
    end

    test "validates frames before detection" do
      invalid_frame = %Frame{
        id: "",
        type: :invalid,
        level: :raw,
        slots: %{},
        tags: [],
        meta: %{created_at: DateTime.utc_now(), version: 1, source: "test", provenance: %{}}
      }

      assert {:error, {:invalid_frames, 1}} = Detector.detect([invalid_frame])
    end

    test "emits telemetry events" do
      # Attach test telemetry handler
      :telemetry.attach(
        "detector-test-started",
        [:prismatic, :coherence, :detection, :started],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, :started, event_name, measurements, metadata})
        end,
        nil
      )

      :telemetry.attach(
        "detector-test-completed",
        [:prismatic, :coherence, :detection, :completed],
        fn event_name, measurements, metadata, _config ->
          send(self(), {:telemetry, :completed, event_name, measurements, metadata})
        end,
        nil
      )

      frames = [Frame.new(:user_input, :raw, %{test: true})]
      assert {:ok, _violations} = Detector.detect(frames)

      # Verify started event
      assert_receive {:telemetry, :started, [:prismatic, :coherence, :detection, :started],
                      %{count: 1, frames_count: 1}, _metadata}

      # Verify completed event
      assert_receive {:telemetry, :completed, [:prismatic, :coherence, :detection, :completed],
                      %{count: 1, violations_count: _count, duration_microseconds: _duration},
                      _metadata}

      # Cleanup
      :telemetry.detach("detector-test-started")
      :telemetry.detach("detector-test-completed")
    end

    test "supports selective algorithm execution" do
      frame1 = Frame.new(:analysis, :features, %{status: "active"})
      frame2 = Frame.new(:analysis, :features, %{status: "inactive"})
      frames = [frame1, frame2]

      # Run only contradiction detection
      assert {:ok, violations} = Detector.detect(frames, algorithms: [:contradictions])
      assert Enum.all?(violations, &(&1.type == :contradiction))
    end
  end

  describe "detect_contradictions/2" do
    test "finds contradictory slot values" do
      frame1 = Frame.new(:analysis, :features, %{temperature: 100})
      frame2 = Frame.new(:analysis, :features, %{temperature: -50})
      frames = [frame1, frame2]

      assert {:ok, violations} = Detector.detect_contradictions(frames, 0.8)
      assert length(violations) > 0

      violation = List.first(violations)
      assert violation.type == :contradiction
      assert :temperature in violation.metadata.contradictory_keys
    end

    test "ignores frames with no common slots" do
      frame1 = Frame.new(:analysis, :features, %{field_a: 1})
      frame2 = Frame.new(:analysis, :features, %{field_b: 2})
      frames = [frame1, frame2]

      assert {:ok, violations} = Detector.detect_contradictions(frames, 0.8)
      assert violations == []
    end

    test "ignores nil values in slots" do
      frame1 = Frame.new(:analysis, :features, %{status: "active"})
      frame2 = Frame.new(:analysis, :features, %{status: nil})
      frames = [frame1, frame2]

      assert {:ok, violations} = Detector.detect_contradictions(frames, 0.8)
      assert violations == []
    end

    test "handles single frame gracefully" do
      frames = [Frame.new(:analysis, :features, %{test: true})]

      assert {:ok, violations} = Detector.detect_contradictions(frames, 0.8)
      assert violations == []
    end
  end

  describe "detect_missing_dependencies/1" do
    test "detects missing required dependencies" do
      frame =
        Frame.new(:analysis, :decisions, %{decision: "approve"})
        |> Map.put(:meta, %{
          created_at: DateTime.utc_now(),
          version: 1,
          source: "test",
          provenance: %{requires: ["missing-frame-id"]}
        })

      frames = [frame]

      assert {:ok, violations} = Detector.detect_missing_dependencies(frames)
      assert length(violations) > 0

      violation = List.first(violations)
      assert violation.type == :missing_dependency
      assert violation.severity == :high
      assert "missing-frame-id" in violation.metadata.missing_ids
    end

    test "validates when all dependencies present" do
      frame1 = Frame.new(:analysis, :features, %{data: "dependency"})

      frame2 =
        Frame.new(:analysis, :decisions, %{decision: "approve"})
        |> Map.put(:meta, %{
          created_at: DateTime.utc_now(),
          version: 1,
          source: "test",
          provenance: %{requires: [frame1.id]}
        })

      frames = [frame1, frame2]

      assert {:ok, violations} = Detector.detect_missing_dependencies(frames)
      assert violations == []
    end

    test "handles frames without dependencies" do
      frames = [Frame.new(:user_input, :raw, %{test: true})]

      assert {:ok, violations} = Detector.detect_missing_dependencies(frames)
      assert violations == []
    end
  end

  describe "detect_temporal_inconsistencies/2" do
    test "flags stale frames beyond threshold" do
      old_time = DateTime.add(DateTime.utc_now(), -7200, :second)

      frame =
        Frame.new(:analysis, :raw, %{data: "old"})
        |> Map.put(:meta, %{
          created_at: old_time,
          version: 1,
          source: "test",
          provenance: %{}
        })

      frames = [frame]

      assert {:ok, violations} = Detector.detect_temporal_inconsistencies(frames, 3600)
      assert length(violations) == 1

      violation = List.first(violations)
      assert violation.type == :temporal_inconsistency
      assert violation.metadata.age_seconds >= 7200
    end

    test "calculates severity based on age ratio" do
      now = DateTime.utc_now()

      # Low severity: 1.5x threshold
      frame1 =
        Frame.new(:analysis, :raw, %{})
        |> Map.put(:meta, %{
          created_at: DateTime.add(now, -5400, :second),
          version: 1,
          source: "test",
          provenance: %{}
        })

      # High severity: 8x threshold
      frame2 =
        Frame.new(:analysis, :raw, %{})
        |> Map.put(:meta, %{
          created_at: DateTime.add(now, -28800, :second),
          version: 1,
          source: "test",
          provenance: %{}
        })

      assert {:ok, violations} = Detector.detect_temporal_inconsistencies([frame1, frame2], 3600)
      assert length(violations) == 2

      severities = Enum.map(violations, & &1.severity)
      assert :low in severities or :medium in severities
      assert :high in severities or :critical in severities
    end

    test "ignores fresh frames" do
      frame = Frame.new(:analysis, :raw, %{fresh: true})
      frames = [frame]

      assert {:ok, violations} = Detector.detect_temporal_inconsistencies(frames, 3600)
      assert violations == []
    end
  end

  describe "detect_logic_violations/1" do
    test "detects invalid confidence values" do
      frame = Frame.new(:analysis, :features, %{confidence: 2.0, data: "test"})
      frames = [frame]

      assert {:ok, violations} = Detector.detect_logic_violations(frames)
      assert length(violations) > 0

      violation = Enum.find(violations, &(&1.metadata.field == :confidence))
      assert violation != nil
      assert violation.type == :logic_violation
    end

    test "detects invalid state transitions" do
      # Decision frame without analysis provenance
      frame =
        Frame.new(:analysis, :decisions, %{decision: "approve"})
        |> Map.put(:meta, %{
          created_at: DateTime.utc_now(),
          version: 1,
          source: "test",
          provenance: %{}
        })

      frames = [frame]

      assert {:ok, violations} = Detector.detect_logic_violations(frames)

      transition_violation =
        Enum.find(violations, &(&1.metadata[:missing_provenance] == :analysis))

      assert transition_violation != nil
      assert transition_violation.type == :logic_violation
    end

    test "passes valid frames" do
      frame = Frame.new(:analysis, :features, %{confidence: 0.85, data: "valid"})
      frames = [frame]

      assert {:ok, violations} = Detector.detect_logic_violations(frames)

      # Filter out only confidence violations (might have other logic checks)
      confidence_violations =
        Enum.filter(violations, &(&1.metadata[:field] == :confidence))

      assert confidence_violations == []
    end
  end

  describe "detect_data_integrity_issues/1" do
    test "detects empty slots" do
      frame = Frame.new(:analysis, :features, %{})
      frames = [frame]

      assert {:ok, violations} = Detector.detect_data_integrity_issues(frames)

      empty_slot_violation = Enum.find(violations, &(&1.metadata[:slots_count] == 0))
      assert empty_slot_violation != nil
      assert empty_slot_violation.type == :data_integrity
    end

    test "passes frames with valid data" do
      frame = Frame.new(:analysis, :features, %{data: "test", confidence: 0.9})
      frames = [frame]

      assert {:ok, violations} = Detector.detect_data_integrity_issues(frames)

      # Should have created_at since Frame.new sets it
      created_at_violations =
        Enum.filter(violations, &(&1.metadata[:missing_field] == :created_at))

      assert created_at_violations == []
    end
  end
end
