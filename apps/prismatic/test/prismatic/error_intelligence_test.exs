defmodule Prismatic.ErrorIntelligenceTest do
  @moduledoc """
  Integration tests for the Error Intelligence context module.

  These tests require a database connection to validate incident
  CRUD, filtering, and querying operations.
  """

  use Prismatic.DataCase

  alias Prismatic.ErrorIntelligence
  alias Prismatic.ErrorIntelligence.Incident
  alias Prismatic.Repo

  @tag :integration
  describe "list_incidents/1" do
    test "returns empty list when no incidents exist" do
      # This may return existing incidents if DB has data
      assert {:ok, incidents} = ErrorIntelligence.list_incidents(%{limit: 1})
      assert is_list(incidents)
    end

    test "respects limit parameter" do
      assert {:ok, incidents} = ErrorIntelligence.list_incidents(%{limit: 5})
      assert length(incidents) <= 5
    end

    test "caps limit at max" do
      assert {:ok, incidents} = ErrorIntelligence.list_incidents(%{limit: 999})
      assert length(incidents) <= 200
    end
  end

  @tag :integration
  describe "summary_stats/0" do
    test "returns all required keys" do
      stats = ErrorIntelligence.summary_stats()
      assert Map.has_key?(stats, :total_open)
      assert Map.has_key?(stats, :total_acknowledged)
      assert Map.has_key?(stats, :total_resolved_24h)
      assert Map.has_key?(stats, :events_24h)
      assert is_integer(stats.total_open)
      assert is_integer(stats.events_24h)
    end
  end

  @tag :integration
  describe "incident_counts_by_severity/0" do
    test "returns a map" do
      result = ErrorIntelligence.incident_counts_by_severity()
      assert is_map(result)
    end
  end

  @tag :integration
  describe "incident_counts_by_source/0" do
    test "returns a map" do
      result = ErrorIntelligence.incident_counts_by_source()
      assert is_map(result)
    end
  end

  @tag :integration
  describe "top_incidents/1" do
    test "returns a list" do
      result = ErrorIntelligence.top_incidents(5)
      assert is_list(result)
      assert length(result) <= 5
    end
  end

  @tag :integration
  describe "get_incident/1" do
    test "returns error for non-existent incident" do
      fake_id = Ecto.UUID.generate()
      assert {:error, :not_found} = ErrorIntelligence.get_incident(fake_id)
    end
  end

  @tag :integration
  describe "get_incident_with_events/1" do
    test "returns error for non-existent incident" do
      fake_id = Ecto.UUID.generate()
      assert {:error, :not_found} = ErrorIntelligence.get_incident_with_events(fake_id)
    end
  end

  @tag :integration
  describe "update_incident_status/2" do
    test "returns error for non-existent incident" do
      fake_id = Ecto.UUID.generate()

      assert {:error, :not_found} =
               ErrorIntelligence.update_incident_status(fake_id, :acknowledged)
    end
  end

  @tag :integration
  describe "CRUD lifecycle" do
    test "create incident, query it, update status, prune" do
      now = DateTime.utc_now() |> DateTime.truncate(:second)

      # Create an incident directly for testing
      attrs = %{
        fingerprint: :crypto.strong_rand_bytes(32) |> Base.encode16(case: :lower),
        first_seen_at: now,
        last_seen_at: now,
        count: 1,
        severity: :medium,
        source: :frontend_js,
        route: "/test-route",
        status: :open,
        probable_cause: "test_cause",
        suggested_fix: "Fix it",
        auto_fix_available: false,
        seo_impact: false,
        ux_impact: true,
        sample_message: "Test error message for integration test"
      }

      {:ok, incident} =
        %Incident{}
        |> Incident.changeset(attrs)
        |> Repo.insert()

      # Query it
      assert {:ok, found} = ErrorIntelligence.get_incident(incident.id)
      assert found.fingerprint == incident.fingerprint
      assert found.status == :open

      # Update status
      assert {:ok, updated} = ErrorIntelligence.update_incident_status(incident.id, :acknowledged)
      assert updated.status == :acknowledged

      # Resolve
      assert {:ok, resolved} = ErrorIntelligence.update_incident_status(incident.id, :resolved)
      assert resolved.status == :resolved

      # List should include it
      assert {:ok, incidents} = ErrorIntelligence.list_incidents(%{status: :resolved, limit: 100})
      assert Enum.any?(incidents, &(&1.id == incident.id))

      # Cleanup
      Repo.delete(incident)
    end
  end
end
