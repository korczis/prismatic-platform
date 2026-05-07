defmodule PrismaticCompliance.IncidentContextTest do
  use ExUnit.Case, async: true

  alias PrismaticCompliance.IncidentContext
  alias PrismaticCompliance.SharedTypes.{Incident, IncidentAction, IncidentSeverity, IncidentState}

  setup do
    server_name = :"test_incident_context_#{System.unique_integer()}"
    {:ok, pid} = IncidentContext.start_link(name: server_name, auto_cleanup_hours: 1)
    %{incident_context: pid, server_name: server_name}
  end

  describe "IncidentContext startup and configuration" do
    test "starts with default configuration", %{incident_context: ctx} do
      assert Process.alive?(ctx)
    end

    test "starts with custom configuration" do
      custom_name = :"custom_incident_#{System.unique_integer()}"
      {:ok, pid} = IncidentContext.start_link(
        name: custom_name,
        max_incidents: 500,
        auto_cleanup_hours: 48
      )

      assert Process.alive?(pid)
    end
  end

  describe "Incident creation" do
    test "creates incident with basic attributes", %{incident_context: ctx} do
      attrs = %{
        title: "Test Incident",
        description: "This is a test incident",
        severity: :high,
        source: "manual",
        created_by: "test_user"
      }

      assert {:ok, incident} = IncidentContext.create_incident(ctx, attrs)

      assert incident.title == "Test Incident"
      assert incident.description == "This is a test incident"
      assert incident.severity == :high
      assert incident.source == "manual"
      assert incident.state == :open
      assert %DateTime{} = incident.created_at
      assert %DateTime{} = incident.updated_at
      assert is_nil(incident.resolved_at)
      assert is_nil(incident.assignee)
      assert String.starts_with?(incident.id, "INC-")

      # Should have creation action
      assert length(incident.actions) == 1
      [action] = incident.actions
      assert action.action_type == :created
      assert action.performed_by == "test_user"
      assert action.description == "Incident created"
    end

    test "creates incident with minimal attributes", %{incident_context: ctx} do
      assert {:ok, incident} = IncidentContext.create_incident(ctx, %{})

      assert incident.title == "Untitled Incident"
      assert incident.description == ""
      assert incident.severity == :medium
      assert incident.source == "manual"
      assert incident.state == :open
      assert is_nil(incident.assignee)

      # Should have creation action
      assert length(incident.actions) == 1
      [action] = incident.actions
      assert action.action_type == :created
      assert action.performed_by == "system"
    end

    test "handles creation errors gracefully", %{incident_context: ctx} do
      # Stop the server to simulate error
      GenServer.stop(ctx)

      # Should handle dead process
      catch_exit do
        IncidentContext.create_incident(ctx, %{title: "Test"})
      end
    end
  end

  describe "Incident retrieval" do
    test "retrieves existing incident by ID", %{incident_context: ctx} do
      attrs = %{title: "Test Incident", severity: :medium}
      {:ok, created_incident} = IncidentContext.create_incident(ctx, attrs)

      assert {:ok, retrieved_incident} = IncidentContext.get_incident(ctx, created_incident.id)
      assert retrieved_incident.id == created_incident.id
      assert retrieved_incident.title == "Test Incident"
      assert retrieved_incident.severity == :medium
    end

    test "returns error for non-existent incident", %{incident_context: ctx} do
      assert {:error, :not_found} = IncidentContext.get_incident(ctx, "nonexistent-id")
    end
  end

  describe "Incident state updates" do
    test "updates incident state with action", %{incident_context: ctx} do
      # Create incident
      attrs = %{title: "Test Incident", severity: :medium}
      {:ok, incident} = IncidentContext.create_incident(ctx, attrs)

      # Update state
      action_attrs = %{
        action_type: :state_changed,
        description: "Moving to investigating",
        performed_by: "investigator"
      }

      assert {:ok, updated_incident} = IncidentContext.update_incident(ctx, incident.id, :investigating, action_attrs)

      assert updated_incident.id == incident.id
      assert updated_incident.state == :investigating
      assert DateTime.compare(updated_incident.updated_at, incident.updated_at) == :gt
      assert is_nil(updated_incident.resolved_at)

      # Should have 2 actions now (creation + update)
      assert length(updated_incident.actions) == 2
      [latest_action | _] = updated_incident.actions
      assert latest_action.action_type == :state_changed
      assert latest_action.description == "Moving to investigating"
      assert latest_action.performed_by == "investigator"
      assert latest_action.metadata.previous_state == :open
      assert latest_action.metadata.new_state == :investigating
    end

    test "sets resolved_at when state changes to resolved", %{incident_context: ctx} do
      # Create incident
      attrs = %{title: "Test Incident"}
      {:ok, incident} = IncidentContext.create_incident(ctx, attrs)

      # Resolve incident
      action_attrs = %{
        action_type: :resolved,
        description: "Issue fixed",
        performed_by: "resolver"
      }

      assert {:ok, resolved_incident} = IncidentContext.update_incident(ctx, incident.id, :resolved, action_attrs)

      assert resolved_incident.state == :resolved
      assert %DateTime{} = resolved_incident.resolved_at
      assert DateTime.compare(resolved_incident.resolved_at, incident.created_at) == :gt

      # Should preserve resolved_at if state changes again from resolved
      assert {:ok, updated_incident} = IncidentContext.update_incident(ctx, incident.id, :closed, %{})
      assert updated_incident.resolved_at == resolved_incident.resolved_at
    end

    test "returns error for non-existent incident update", %{incident_context: ctx} do
      assert {:error, :not_found} = IncidentContext.update_incident(ctx, "nonexistent", :investigating, %{})
    end
  end

  describe "Incident assignment" do
    test "assigns incident to user", %{incident_context: ctx} do
      # Create incident
      {:ok, incident} = IncidentContext.create_incident(ctx, %{title: "Test Incident"})

      # Assign incident
      assert {:ok, assigned_incident} = IncidentContext.assign_incident(ctx, incident.id, "john.doe")

      assert assigned_incident.assignee == "john.doe"
      assert DateTime.compare(assigned_incident.updated_at, incident.updated_at) == :gt

      # Should have assignment action
      assert length(assigned_incident.actions) == 2  # creation + assignment
      [assignment_action | _] = assigned_incident.actions
      assert assignment_action.action_type == :assigned
      assert assignment_action.description == "Incident assigned to john.doe"
      assert assignment_action.metadata.previous_assignee == nil
      assert assignment_action.metadata.new_assignee == "john.doe"
    end

    test "reassigns incident to different user", %{incident_context: ctx} do
      # Create and assign incident
      {:ok, incident} = IncidentContext.create_incident(ctx, %{title: "Test Incident", assignee: "initial.user"})

      # Reassign incident
      assert {:ok, reassigned_incident} = IncidentContext.assign_incident(ctx, incident.id, "new.user")

      assert reassigned_incident.assignee == "new.user"

      # Should have creation + assignment actions
      assert length(reassigned_incident.actions) == 2
      [assignment_action | _] = reassigned_incident.actions
      assert assignment_action.metadata.previous_assignee == "initial.user"
      assert assignment_action.metadata.new_assignee == "new.user"
    end

    test "returns error for non-existent incident assignment", %{incident_context: ctx} do
      assert {:error, :not_found} = IncidentContext.assign_incident(ctx, "nonexistent", "user")
    end
  end

  describe "Adding notes" do
    test "adds note to incident", %{incident_context: ctx} do
      # Create incident
      {:ok, incident} = IncidentContext.create_incident(ctx, %{title: "Test Incident"})

      # Add note
      note = "This is a troubleshooting note"
      assert {:ok, updated_incident} = IncidentContext.add_note(ctx, incident.id, note)

      assert DateTime.compare(updated_incident.updated_at, incident.updated_at) == :gt

      # Should have note action
      assert length(updated_incident.actions) == 2  # creation + note
      [note_action | _] = updated_incident.actions
      assert note_action.action_type == :note_added
      assert note_action.description == note
      assert note_action.performed_by == "system"
    end

    test "returns error for non-existent incident note", %{incident_context: ctx} do
      assert {:error, :not_found} = IncidentContext.add_note(ctx, "nonexistent", "note")
    end
  end

  describe "Listing incidents" do
    setup %{incident_context: ctx} do
      # Create test incidents with different attributes
      incidents = [
        %{title: "Critical Issue", severity: :critical, assignee: "alice", source: "monitoring"},
        %{title: "Medium Issue", severity: :medium, assignee: "bob", source: "manual"},
        %{title: "Low Issue", severity: :low, source: "api"},
        %{title: "High Issue", severity: :high, assignee: "alice", source: "monitoring"}
      ]

      created_incidents = Enum.map(incidents, fn attrs ->
        {:ok, incident} = IncidentContext.create_incident(ctx, attrs)
        incident
      end)

      %{created_incidents: created_incidents}
    end

    test "lists all incidents with no filters", %{incident_context: ctx} do
      assert {:ok, incidents} = IncidentContext.list_incidents(ctx)
      assert length(incidents) == 4
    end

    test "filters incidents by state", %{incident_context: ctx, created_incidents: [incident | _]} do
      # Update one incident to investigating
      IncidentContext.update_incident(ctx, incident.id, :investigating, %{})

      assert {:ok, open_incidents} = IncidentContext.list_incidents(ctx, state: :open)
      assert length(open_incidents) == 3

      assert {:ok, investigating_incidents} = IncidentContext.list_incidents(ctx, state: :investigating)
      assert length(investigating_incidents) == 1
    end

    test "filters incidents by severity", %{incident_context: ctx} do
      assert {:ok, critical_incidents} = IncidentContext.list_incidents(ctx, severity: :critical)
      assert length(critical_incidents) == 1
      assert hd(critical_incidents).title == "Critical Issue"

      assert {:ok, medium_incidents} = IncidentContext.list_incidents(ctx, severity: :medium)
      assert length(medium_incidents) == 1
      assert hd(medium_incidents).title == "Medium Issue"
    end

    test "filters incidents by assignee", %{incident_context: ctx} do
      assert {:ok, alice_incidents} = IncidentContext.list_incidents(ctx, assignee: "alice")
      assert length(alice_incidents) == 2
      titles = Enum.map(alice_incidents, & &1.title) |> Enum.sort()
      assert titles == ["Critical Issue", "High Issue"]

      assert {:ok, bob_incidents} = IncidentContext.list_incidents(ctx, assignee: "bob")
      assert length(bob_incidents) == 1
      assert hd(bob_incidents).title == "Medium Issue"
    end

    test "filters incidents by source", %{incident_context: ctx} do
      assert {:ok, monitoring_incidents} = IncidentContext.list_incidents(ctx, source: "monitoring")
      assert length(monitoring_incidents) == 2

      assert {:ok, manual_incidents} = IncidentContext.list_incidents(ctx, source: "manual")
      assert length(manual_incidents) == 1
      assert hd(manual_incidents).title == "Medium Issue"
    end

    test "sorts incidents by created_at descending (default)", %{incident_context: ctx} do
      assert {:ok, incidents} = IncidentContext.list_incidents(ctx)

      # Should be sorted by created_at descending (newest first)
      timestamps = Enum.map(incidents, & &1.created_at)
      assert timestamps == Enum.sort(timestamps, {:desc, DateTime})
    end

    test "sorts incidents by severity", %{incident_context: ctx} do
      assert {:ok, incidents} = IncidentContext.list_incidents(ctx, sort_by: :severity, sort_order: :desc)

      # Should be sorted: critical, high, medium, low
      severities = Enum.map(incidents, & &1.severity)
      assert severities == [:critical, :high, :medium, :low]
    end

    test "limits and paginates incidents", %{incident_context: ctx} do
      assert {:ok, page1} = IncidentContext.list_incidents(ctx, limit: 2, offset: 0)
      assert length(page1) == 2

      assert {:ok, page2} = IncidentContext.list_incidents(ctx, limit: 2, offset: 2)
      assert length(page2) == 2

      assert {:ok, page3} = IncidentContext.list_incidents(ctx, limit: 2, offset: 4)
      assert Enum.empty?(page3)  # No more incidents
    end

    test "applies multiple filters", %{incident_context: ctx} do
      # Filter by severity + assignee
      assert {:ok, filtered} = IncidentContext.list_incidents(ctx,
        severity: :critical,
        assignee: "alice"
      )
      assert length(filtered) == 1
      assert hd(filtered).title == "Critical Issue"
    end
  end

  describe "Incident cleanup" do
    test "cleans up old resolved incidents", %{incident_context: ctx} do
      # Create incidents
      {:ok, incident1} = IncidentContext.create_incident(ctx, %{title: "Incident 1"})
      {:ok, incident2} = IncidentContext.create_incident(ctx, %{title: "Incident 2"})

      # Resolve one incident
      IncidentContext.update_incident(ctx, incident1.id, :resolved, %{})

      # Initially all incidents should be present
      {:ok, all_incidents} = IncidentContext.list_incidents(ctx)
      assert length(all_incidents) == 2

      # Cleanup should not remove recently resolved incidents (within 1 hour)
      assert {:ok, {0, 2}} = IncidentContext.cleanup_incidents(ctx)

      {:ok, remaining_incidents} = IncidentContext.list_incidents(ctx)
      assert length(remaining_incidents) == 2
    end

    test "preserves non-resolved incidents during cleanup", %{incident_context: ctx} do
      # Create incidents in different states
      {:ok, open_incident} = IncidentContext.create_incident(ctx, %{title: "Open Incident"})
      {:ok, investigating_incident} = IncidentContext.create_incident(ctx, %{title: "Investigating Incident"})
      IncidentContext.update_incident(ctx, investigating_incident.id, :investigating, %{})

      # Cleanup should not affect non-resolved incidents
      assert {:ok, {0, 2}} = IncidentContext.cleanup_incidents(ctx)

      {:ok, remaining_incidents} = IncidentContext.list_incidents(ctx)
      assert length(remaining_incidents) == 2
    end

    test "handles cleanup errors gracefully", %{incident_context: ctx} do
      # Should complete without error even with no incidents
      assert {:ok, {0, 0}} = IncidentContext.cleanup_incidents(ctx)
    end
  end

  describe "Date range filtering" do
    test "filters incidents by creation date range", %{incident_context: ctx} do
      # Create incident
      {:ok, _incident} = IncidentContext.create_incident(ctx, %{title: "Test Incident"})

      now = DateTime.utc_now()
      one_hour_ago = DateTime.add(now, -1, :hour)
      one_hour_later = DateTime.add(now, 1, :hour)

      # Should find incident created within range
      assert {:ok, found_incidents} = IncidentContext.list_incidents(ctx,
        created_after: one_hour_ago,
        created_before: one_hour_later
      )
      assert length(found_incidents) == 1

      # Should not find incident outside range
      assert {:ok, not_found} = IncidentContext.list_incidents(ctx,
        created_after: one_hour_later,
        created_before: DateTime.add(now, 2, :hour)
      )
      assert Enum.empty?(not_found)
    end
  end

  describe "Error handling and edge cases" do
    test "handles concurrent access gracefully", %{incident_context: ctx} do
      # Create incidents from multiple processes
      tasks = for i <- 1..5 do
        Task.async(fn ->
          IncidentContext.create_incident(ctx, %{title: "Concurrent Incident #{i}"})
        end)
      end

      results = Task.await_many(tasks, 5000)

      # All incidents should be created successfully
      assert Enum.all?(results, fn
        {:ok, %Incident{}} -> true
        _ -> false
      end)

      # Should have 5 incidents
      {:ok, incidents} = IncidentContext.list_incidents(ctx)
      assert length(incidents) == 5
    end

    test "handles invalid state transitions gracefully", %{incident_context: ctx} do
      # Create incident
      {:ok, incident} = IncidentContext.create_incident(ctx, %{title: "Test"})

      # Any state transition should work (no validation yet)
      assert {:ok, _updated} = IncidentContext.update_incident(ctx, incident.id, :closed, %{})
    end

    test "generates unique incident IDs", %{incident_context: ctx} do
      # Create multiple incidents quickly
      incidents = for i <- 1..10 do
        {:ok, incident} = IncidentContext.create_incident(ctx, %{title: "Test #{i}"})
        incident
      end

      # All IDs should be unique
      ids = Enum.map(incidents, & &1.id)
      assert length(Enum.uniq(ids)) == 10

      # All should start with INC- and contain date
      date_prefix = DateTime.utc_now() |> DateTime.to_date() |> Date.to_string() |> String.replace("-", "")
      assert Enum.all?(ids, &String.starts_with?(&1, "INC-#{date_prefix}"))
    end

    test "handles GenServer call failures gracefully", %{incident_context: ctx} do
      # Stop the GenServer
      GenServer.stop(ctx)

      # Calls should fail gracefully (not crash)
      catch_exit do
        IncidentContext.list_incidents(ctx)
      end

      catch_exit do
        IncidentContext.get_incident(ctx, "any-id")
      end
    end
  end
end
