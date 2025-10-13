defmodule PrismaticWeb.Ops.AuditStoreExportTest do
  use PrismaticWeb.DataCase, async: true

  alias PrismaticWeb.Ops.AuditEvent
  alias PrismaticWeb.Ops.AuditStore

  describe "CSV export" do
    test "exports events to CSV format" do
      # Create test events
      {:ok, event1} = create_test_event("command.executed", %{command: "test1"})
      {:ok, event2} = create_test_event("command.failed", %{command: "test2", error: "timeout"})

      # Export as CSV
      filters = []
      assert {:ok, csv_data, "text/csv"} = AuditStore.export_audit_events(filters, :csv)

      # Verify CSV structure
      lines = String.split(csv_data, "\n")
      # Header + 2 events
      assert length(lines) >= 3

      # Verify header
      [header | data_lines] = lines
      assert String.contains?(header, "id")
      assert String.contains?(header, "event_type")
      assert String.contains?(header, "metadata")

      # Verify data rows contain event info
      csv_string = Enum.join(data_lines, " ")
      assert String.contains?(csv_string, event1.id)
      assert String.contains?(csv_string, event2.id)
      assert String.contains?(csv_string, "command.executed")
      assert String.contains?(csv_string, "command.failed")
    end

    test "escapes special characters in CSV" do
      # Create event with special characters in metadata
      metadata = %{
        description: "Test with, comma and \"quotes\"",
        multiline: "Line 1\nLine 2"
      }

      {:ok, event} = create_test_event("command.executed", metadata)

      filters = []
      assert {:ok, csv_data, "text/csv"} = AuditStore.export_audit_events(filters, :csv)

      # Verify proper escaping
      # Escaped quotes
      assert String.contains?(csv_data, "\"\"")
      lines = String.split(csv_data, "\n")
      # Header + at least 1 event
      assert length(lines) >= 2
    end

    test "includes all required fields" do
      {:ok, event} = create_test_event("command.executed", %{test: "data"})

      filters = []
      assert {:ok, csv_data, "text/csv"} = AuditStore.export_audit_events(filters, :csv)

      # Verify all required fields in header
      [header | _] = String.split(csv_data, "\n")
      assert String.contains?(header, "id")
      assert String.contains?(header, "event_type")
      assert String.contains?(header, "actor_id")
      assert String.contains?(header, "correlation_id")
      assert String.contains?(header, "signature")
      assert String.contains?(header, "node")
      assert String.contains?(header, "process_id")
      assert String.contains?(header, "metadata")
      assert String.contains?(header, "inserted_at")
    end

    test "handles empty events list" do
      # Clear any existing events and export empty list
      filters = [start_date: DateTime.add(DateTime.utc_now(), 1, :day)]
      assert {:ok, csv_data, "text/csv"} = AuditStore.export_audit_events(filters, :csv)

      # Should still have header
      lines = String.split(csv_data, "\n")
      assert length(lines) >= 1
      [header | _] = lines
      assert String.contains?(header, "id")
    end
  end

  describe "XML export" do
    test "exports events to valid XML" do
      {:ok, event1} = create_test_event("command.executed", %{command: "test1"})
      {:ok, event2} = create_test_event("security.authentication_failed", %{reason: "invalid_token"})

      filters = []
      assert {:ok, xml_data, "application/xml"} = AuditStore.export_audit_events(filters, :xml)

      # Verify XML structure
      assert String.starts_with?(xml_data, ~s(<?xml version="1.0" encoding="UTF-8"?>))
      assert String.contains?(xml_data, "<audit_events>")
      assert String.contains?(xml_data, "</audit_events>")
      assert String.contains?(xml_data, "<event>")
      assert String.contains?(xml_data, "</event>")

      # Verify event data
      assert String.contains?(xml_data, event1.id)
      assert String.contains?(xml_data, event2.id)
      assert String.contains?(xml_data, "command.executed")
      assert String.contains?(xml_data, "security.authentication_failed")
    end

    test "escapes XML special characters" do
      metadata = %{
        description: "Test with <tags> & \"quotes\" and 'apostrophes'",
        code: "<script>alert('xss')</script>"
      }

      {:ok, _event} = create_test_event("command.executed", metadata)

      filters = []
      assert {:ok, xml_data, "application/xml"} = AuditStore.export_audit_events(filters, :xml)

      # Verify proper XML escaping
      assert String.contains?(xml_data, "&lt;")
      assert String.contains?(xml_data, "&gt;")
      assert String.contains?(xml_data, "&amp;")
      assert String.contains?(xml_data, "&quot;")
      assert String.contains?(xml_data, "&apos;")

      # Should not contain unescaped special characters
      refute String.contains?(xml_data, "<script>")
    end

    test "includes all required fields" do
      {:ok, _event} = create_test_event("command.executed", %{test: "data"})

      filters = []
      assert {:ok, xml_data, "application/xml"} = AuditStore.export_audit_events(filters, :xml)

      # Verify all required fields
      assert String.contains?(xml_data, "<id>")
      assert String.contains?(xml_data, "<event_type>")
      assert String.contains?(xml_data, "<correlation_id>")
      assert String.contains?(xml_data, "<signature>")
      assert String.contains?(xml_data, "<metadata>")
      assert String.contains?(xml_data, "<inserted_at>")
    end

    test "handles optional fields" do
      # Create event with optional fields
      {:ok, event} = create_test_event_with_actor("command.executed", %{test: "data"}, "actor-123")

      filters = []
      assert {:ok, xml_data, "application/xml"} = AuditStore.export_audit_events(filters, :xml)

      # Verify optional actor_id is included
      assert String.contains?(xml_data, "<actor_id>")
      assert String.contains?(xml_data, "actor-123")
    end
  end

  describe "export_audit_events/2" do
    test "returns correct content type for each format" do
      {:ok, _event} = create_test_event("command.executed", %{test: "data"})

      assert {:ok, _data, "application/json"} = AuditStore.export_audit_events([], :json)
      assert {:ok, _data, "text/csv"} = AuditStore.export_audit_events([], :csv)
      assert {:ok, _data, "application/xml"} = AuditStore.export_audit_events([], :xml)
    end

    test "filters events by date range" do
      # Create events at different times
      past = DateTime.add(DateTime.utc_now(), -7, :day)
      recent = DateTime.add(DateTime.utc_now(), -1, :day)

      {:ok, old_event} = create_test_event_at("command.executed", %{time: "old"}, past)
      {:ok, new_event} = create_test_event_at("command.executed", %{time: "new"}, recent)

      # Filter to only recent events
      cutoff = DateTime.add(DateTime.utc_now(), -2, :day)
      filters = [start_date: cutoff]

      assert {:ok, json_data, _} = AuditStore.export_audit_events(filters, :json)
      events = Jason.decode!(json_data)

      # Should only include new event
      event_ids = Enum.map(events, & &1["id"])
      assert new_event.id in event_ids
      refute old_event.id in event_ids
    end

    test "returns error for invalid format" do
      assert {:error, "Unsupported export format"} =
               AuditStore.export_audit_events([], :invalid_format)
    end
  end

  # Helper functions

  defp create_test_event(event_type, metadata) do
    attrs = %{
      event_type: event_type,
      metadata: metadata,
      correlation_id: Ecto.UUID.generate(),
      signature: generate_test_signature(),
      node: "test@localhost",
      process_id: inspect(self())
    }

    %AuditEvent{}
    |> AuditEvent.changeset(attrs)
    |> Repo.insert()
  end

  defp create_test_event_with_actor(event_type, metadata, actor_id) do
    attrs = %{
      event_type: event_type,
      metadata: metadata,
      actor_id: actor_id,
      correlation_id: Ecto.UUID.generate(),
      signature: generate_test_signature(),
      node: "test@localhost",
      process_id: inspect(self())
    }

    %AuditEvent{}
    |> AuditEvent.changeset(attrs)
    |> Repo.insert()
  end

  defp create_test_event_at(event_type, metadata, timestamp) do
    attrs = %{
      event_type: event_type,
      metadata: metadata,
      correlation_id: Ecto.UUID.generate(),
      signature: generate_test_signature(),
      node: "test@localhost",
      process_id: inspect(self()),
      inserted_at: timestamp
    }

    %AuditEvent{}
    |> AuditEvent.changeset(attrs)
    |> Repo.insert()
  end

  defp generate_test_signature do
    32 |> :crypto.strong_rand_bytes() |> Base.encode64()
  end
end
