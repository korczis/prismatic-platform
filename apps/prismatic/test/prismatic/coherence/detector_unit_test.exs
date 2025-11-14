defmodule Prismatic.Coherence.DetectorUnitTest do
  use ExUnit.Case, async: true

  alias Prismatic.Blackboard.Frame
  alias Prismatic.Coherence.Detector

  describe "detect/2 - basic functionality" do
    test "returns empty list for coherent frames" do
      frames = [
        Frame.new(:user_input, :raw, %{query: "test"}),
        Frame.new(:analysis, :features, %{intent: "search"})
      ]

      assert {:ok, violations} = Detector.detect(frames)
      assert violations == []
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

    test "handles single frame gracefully" do
      frames = [Frame.new(:analysis, :features, %{test: true})]

      assert {:ok, violations} = Detector.detect_contradictions(frames, 0.8)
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

    test "passes valid frames" do
      frame = Frame.new(:analysis, :features, %{confidence: 0.85, data: "valid"})
      frames = [frame]

      assert {:ok, violations} = Detector.detect_logic_violations(frames)

      # Filter out only confidence violations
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
