defmodule PrismaticSuppression.AuditTest do
  use ExUnit.Case, async: true

  alias PrismaticSuppression.Audit

  setup do
    # Ensure ETS tables exist
    for table <- [:prismatic_suppression_audit_log, :prismatic_suppression_audit_index] do
      if :ets.whereis(table) == :undefined do
        :ets.new(table, [:named_table, :public, if(table == :prismatic_suppression_audit_index, do: :bag, else: :set)])
      end
    end

    # Clear data for test isolation
    :ets.delete_all_objects(:prismatic_suppression_audit_log)
    :ets.delete_all_objects(:prismatic_suppression_audit_index)
    :ok
  end

  # ---------------------------------------------------------------------------
  # audit_visibility/3
  # ---------------------------------------------------------------------------

  describe "audit_visibility/3" do
    test "returns {:ok, event_id}" do
      change = %{before: :public, after: :hidden, reason: "test"}
      assert {:ok, event_id} = Audit.audit_visibility("target1", change)
      assert is_binary(event_id)
      assert String.match?(event_id, ~r/^[0-9a-f]+$/)
    end

    test "stores event retrievable by get_event/1" do
      change = %{before: :public, after: :restricted}
      {:ok, event_id} = Audit.audit_visibility("my_target", change)

      assert {:ok, event} = Audit.get_event(event_id)
      assert event.event_type == :visibility_change
      assert event.target == "my_target"
      assert event.visibility_change.before == :public
      assert event.visibility_change.after == :restricted
    end

    test "accepts optional actor and metadata" do
      change = %{before: :public, after: :hidden}

      {:ok, event_id} =
        Audit.audit_visibility("tgt", change,
          actor: "system",
          metadata: %{reason: "policy"}
        )

      {:ok, event} = Audit.get_event(event_id)
      assert event.actor == "system"
      assert event.metadata.reason == "policy"
    end

    test "normalizes string visibility levels" do
      change = %{before: "public", after: "hidden"}
      {:ok, event_id} = Audit.audit_visibility("norm_target", change)
      {:ok, event} = Audit.get_event(event_id)
      assert event.visibility_change.before == :public
      assert event.visibility_change.after == :hidden
    end

    test "normalizes unknown visibility level to :unknown" do
      change = %{before: "weird", after: :public}
      {:ok, event_id} = Audit.audit_visibility("unk_target", change)
      {:ok, event} = Audit.get_event(event_id)
      assert event.visibility_change.before == :unknown
    end

    test "event includes a valid checksum" do
      change = %{before: :public, after: :limited}
      {:ok, event_id} = Audit.audit_visibility("chk_target", change)
      {:ok, event} = Audit.get_event(event_id)
      assert is_binary(event.checksum)
      assert String.length(event.checksum) == 64
    end
  end

  # ---------------------------------------------------------------------------
  # audit_detection/4
  # ---------------------------------------------------------------------------

  describe "audit_detection/4" do
    test "returns {:ok, event_id}" do
      findings = %{patterns: ["erasure"], confidence: 0.9}

      assert {:ok, event_id} =
               Audit.audit_detection(:erasure, "target_sys", findings)

      assert is_binary(event_id)
    end

    test "stores detection event with correct type" do
      findings = %{data: "test"}
      {:ok, event_id} = Audit.audit_detection(:monopoly, "sys1", findings)
      {:ok, event} = Audit.get_event(event_id)
      assert event.event_type == :detection
      assert event.metadata.detection_type == :monopoly
    end

    test "includes confidence in metadata when provided" do
      findings = %{result: "found"}

      {:ok, event_id} =
        Audit.audit_detection(:visibility, "sys2", findings, confidence: 0.85)

      {:ok, event} = Audit.get_event(event_id)
      assert event.metadata.confidence == 0.85
    end
  end

  # ---------------------------------------------------------------------------
  # audit_research_operation/3
  # ---------------------------------------------------------------------------

  describe "audit_research_operation/3" do
    test "returns {:ok, event_id}" do
      assert {:ok, event_id} =
               Audit.audit_research_operation(:analysis, %{scope: "test"})

      assert is_binary(event_id)
    end

    test "stores event with research_operation type" do
      {:ok, event_id} = Audit.audit_research_operation(:modeling, %{depth: :deep})
      {:ok, event} = Audit.get_event(event_id)
      assert event.event_type == :research_operation
      assert event.metadata.operation == :modeling
    end

    test "records optional researcher" do
      {:ok, event_id} =
        Audit.audit_research_operation(:detection, %{focus: :all}, researcher: "Dr. Test")

      {:ok, event} = Audit.get_event(event_id)
      assert event.actor == "Dr. Test"
    end
  end

  # ---------------------------------------------------------------------------
  # get_event/1
  # ---------------------------------------------------------------------------

  describe "get_event/1" do
    test "returns {:error, :not_found} for missing event" do
      assert {:error, :not_found} = Audit.get_event("nonexistent_id")
    end
  end

  # ---------------------------------------------------------------------------
  # get_events/1
  # ---------------------------------------------------------------------------

  describe "get_events/1" do
    test "returns empty list when no events" do
      assert [] = Audit.get_events()
    end

    test "returns events sorted by timestamp descending" do
      Audit.audit_research_operation(:op1, %{order: 1})
      Process.sleep(5)
      Audit.audit_research_operation(:op2, %{order: 2})

      events = Audit.get_events()
      timestamps = Enum.map(events, & &1.timestamp)
      assert timestamps == Enum.sort(timestamps, {:desc, DateTime})
    end

    test "filters by event_type" do
      Audit.audit_detection(:det1, "t", %{})
      Audit.audit_research_operation(:res1, %{})

      detection_events = Audit.get_events(event_type: :detection)
      assert Enum.all?(detection_events, fn e -> e.event_type == :detection end)
    end

    test "filters by target" do
      Audit.audit_visibility("target_a", %{before: :public, after: :hidden})
      Audit.audit_visibility("target_b", %{before: :public, after: :limited})

      events = Audit.get_events(target: "target_a")
      assert Enum.all?(events, fn e -> e.target == "target_a" end)
    end

    test "respects limit" do
      for i <- 1..5, do: Audit.audit_research_operation(:op, %{i: i})
      events = Audit.get_events(limit: 2)
      assert length(events) == 2
    end

    test "filters by time range with :since" do
      Audit.audit_research_operation(:old, %{})
      cutoff = DateTime.utc_now()
      Process.sleep(10)
      Audit.audit_research_operation(:new, %{})

      events = Audit.get_events(since: cutoff)
      assert length(events) >= 1
      assert Enum.all?(events, fn e -> DateTime.compare(e.timestamp, cutoff) in [:gt, :eq] end)
    end
  end

  # ---------------------------------------------------------------------------
  # verify_integrity/1
  # ---------------------------------------------------------------------------

  describe "verify_integrity/1" do
    test "returns :ok for unmodified event" do
      {:ok, event_id} = Audit.audit_visibility("int_target", %{before: :public, after: :hidden})
      {:ok, event} = Audit.get_event(event_id)
      assert :ok = Audit.verify_integrity(event)
    end

    test "returns {:error, :checksum_mismatch} for tampered event" do
      {:ok, event_id} = Audit.audit_visibility("tamp_target", %{before: :public, after: :hidden})
      {:ok, event} = Audit.get_event(event_id)

      tampered = Map.put(event, :target, "modified_target")
      assert {:error, :checksum_mismatch} = Audit.verify_integrity(tampered)
    end
  end

  # ---------------------------------------------------------------------------
  # export/1
  # ---------------------------------------------------------------------------

  describe "export/1" do
    test "returns a map with exported_at, event_count, and events" do
      Audit.audit_research_operation(:exp, %{})
      result = Audit.export()

      assert Map.has_key?(result, :exported_at)
      assert Map.has_key?(result, :event_count)
      assert Map.has_key?(result, :events)
      assert is_binary(result.exported_at)
      assert is_integer(result.event_count)
      assert is_list(result.events)
    end

    test "serializes event fields to strings" do
      Audit.audit_research_operation(:ser, %{data: "test"})
      result = Audit.export()
      event = hd(result.events)
      assert is_binary(event.event_type)
      assert is_binary(event.timestamp)
    end
  end

  # ---------------------------------------------------------------------------
  # stats/0
  # ---------------------------------------------------------------------------

  describe "stats/0" do
    test "returns expected keys" do
      stats = Audit.stats()
      assert Map.has_key?(stats, :total_events)
      assert Map.has_key?(stats, :max_entries)
      assert Map.has_key?(stats, :retention_days)
      assert Map.has_key?(stats, :events_by_type)
      assert Map.has_key?(stats, :memory_bytes)
    end

    test "total_events reflects stored count" do
      Audit.audit_research_operation(:s1, %{})
      Audit.audit_research_operation(:s2, %{})
      stats = Audit.stats()
      assert stats.total_events >= 2
    end

    test "events_by_type groups correctly" do
      Audit.audit_detection(:d, "t", %{})
      Audit.audit_research_operation(:r, %{})
      stats = Audit.stats()
      assert is_map(stats.events_by_type)
    end
  end
end
