defmodule AppAiTransparency.TrackerTest do
  use ExUnit.Case, async: true

  alias AppAiTransparency.Tracker

  setup do
    AppAiTransparency.DataProvenance.init()
    AppAiTransparency.DecisionAudit.init()
    :ok
  end

  describe "new/1" do
    test "creates a tracker with default config" do
      tracker = Tracker.new()
      assert %Tracker{} = tracker
      assert tracker.config == %{}
      assert tracker.state == %{}
    end

    test "creates a tracker with custom config" do
      tracker = Tracker.new(confidence_threshold: 0.9, mode: :strict)
      assert tracker.config == %{confidence_threshold: 0.9, mode: :strict}
    end
  end

  describe "assess_alignment/3 (Alignable trait)" do
    test "assesses transparency alignment" do
      tracker = Tracker.new()
      subject = %{entity_id: "test_entity"}

      assert {:ok, result} = Tracker.assess_alignment(tracker, subject, [])
      assert is_float(result.score)
      assert result.score >= 0.0 and result.score <= 1.0
      assert is_float(result.confidence)
      assert is_list(result.evidence)
      assert length(result.evidence) == 3
      assert %DateTime{} = result.timestamp
    end

    test "produces higher score with provenance data" do
      unique_id = "tracked_entity_#{System.unique_integer([:positive])}"
      no_data_id = "no_data_#{System.unique_integer([:positive])}"

      {:ok, _} =
        AppAiTransparency.DataProvenance.track(%{
          entity_id: unique_id,
          source: :db,
          transformations: []
        })

      tracker = Tracker.new()

      assert {:ok, with_data} = Tracker.assess_alignment(tracker, %{entity_id: unique_id}, [])
      assert {:ok, without_data} = Tracker.assess_alignment(tracker, %{entity_id: no_data_id}, [])
      assert with_data.score > without_data.score
    end

    test "includes evidence for all dimensions" do
      tracker = Tracker.new()
      assert {:ok, result} = Tracker.assess_alignment(tracker, %{entity_id: "e1"}, [])

      dimensions = Enum.map(result.evidence, & &1.dimension)
      assert "data_tracking" in dimensions
      assert "decision_audit" in dimensions
      assert "transparency_reporting" in dimensions
    end

    test "accepts string subject" do
      tracker = Tracker.new()
      assert {:ok, result} = Tracker.assess_alignment(tracker, "string_entity", [])
      assert is_float(result.score)
    end

    test "stores options in metadata" do
      tracker = Tracker.new()

      assert {:ok, result} =
               Tracker.assess_alignment(tracker, %{entity_id: "e1"}, detail_level: :full)

      assert result.metadata == %{detail_level: :full}
    end
  end

  describe "enforce_alignment/3 (Alignable trait)" do
    test "returns enforcement pending" do
      tracker = Tracker.new()
      assert {:ok, :enforcement_pending} = Tracker.enforce_alignment(tracker, %{}, [])
    end
  end

  describe "track_provenance/3 (Transparent trait)" do
    test "tracks provenance for a data item" do
      tracker = Tracker.new()
      data_item = %{source: :sensor, transformations: [%{type: :normalize}]}

      assert {:ok, record} = Tracker.track_provenance(tracker, data_item, [])
      assert is_binary(record.id)
      assert record.source == :sensor
      assert length(record.transformations) == 1
      assert is_integer(record.timestamp)
    end

    test "tracks with default source for missing source" do
      tracker = Tracker.new()
      assert {:ok, record} = Tracker.track_provenance(tracker, %{}, [])
      assert record.source == :unknown
    end

    test "includes metadata when provided" do
      tracker = Tracker.new()
      data_item = %{source: :api, metadata: %{version: "2.0"}}
      assert {:ok, record} = Tracker.track_provenance(tracker, data_item, [])
      assert record.metadata == %{version: "2.0"}
    end
  end

  describe "generate_report/3 (Transparent trait)" do
    test "generates report for a subject" do
      tracker = Tracker.new()
      assert {:ok, report} = Tracker.generate_report(tracker, %{entity_id: "e1"}, [])
      assert report.subject == %{entity_id: "e1"}
      assert is_list(report.data_sources)
      assert is_list(report.processing_history)
      assert is_list(report.audit_entries)
      assert is_integer(report.generated_at)
    end

    test "includes data sources when provenance exists" do
      unique_id = "sourced_entity_#{System.unique_integer([:positive])}"

      {:ok, _} =
        AppAiTransparency.DataProvenance.track(%{
          entity_id: unique_id,
          source: :main_db,
          transformations: []
        })

      tracker = Tracker.new()
      assert {:ok, report} = Tracker.generate_report(tracker, %{entity_id: unique_id}, [])
      assert :main_db in report.data_sources
    end
  end

  describe "subscribe/3 and emit_event/3 (Observable trait)" do
    test "subscribe returns a reference" do
      tracker = Tracker.new()
      assert {:ok, ref} = Tracker.subscribe(tracker, [:transparency_update], fn _, _ -> :ok end)
      assert is_reference(ref)
    end

    test "emit_event returns ok" do
      tracker = Tracker.new()
      assert :ok = Tracker.emit_event(tracker, :transparency_update, %{score: 0.9})
    end
  end

  describe "configure/3 and get_config/1 (Configurable trait)" do
    test "configures the tracker" do
      tracker = Tracker.new()
      assert {:ok, updated} = Tracker.configure(tracker, %{mode: :strict}, [])
      assert updated.config == %{mode: :strict}
    end

    test "retrieves current config" do
      tracker = Tracker.new(threshold: 0.8)
      assert {:ok, config} = Tracker.get_config(tracker)
      assert config == %{threshold: 0.8}
    end
  end

  describe "__adapter_traits__/0" do
    test "reports all implemented traits" do
      traits = Tracker.__adapter_traits__()
      assert PrismaticAiAlignmentCore.Traits.Alignable in traits
      assert PrismaticAiAlignmentCore.Traits.Transparent in traits
      assert PrismaticAiAlignmentCore.Traits.Observable in traits
      assert PrismaticAiAlignmentCore.Traits.Configurable in traits
    end
  end
end
