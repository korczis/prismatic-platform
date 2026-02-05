defmodule AiDrift.RepoTest do
  use AiDrift.DataCase, async: false
  alias AiDrift.Repo
  alias AiDrift.Core.Event

  describe "Repo integration" do
    test "can connect to database" do
      # Simple query to verify database connection
      result = Repo.query("SELECT 1 as value")
      assert {:ok, %{rows: [[1]], columns: ["value"]}} = result
    end

    test "can insert and retrieve an event" do
      event_data = %{
        event_type: "inference",
        system_id: "test-system",
        tenant_id: "test-tenant",
        timestamp: DateTime.utc_now() |> DateTime.truncate(:microsecond),
        payload: %{test: "data"},
        confidence: 0.95
      }

      # Insert event
      {:ok, inserted} =
        %Event{}
        |> Event.changeset(event_data)
        |> Repo.insert()

      assert inserted.id
      assert inserted.event_type == "inference"
      assert inserted.confidence == 0.95

      # Retrieve event
      retrieved = Repo.get(Event, inserted.id)
      assert retrieved.id == inserted.id
      assert retrieved.system_id == "test-system"

      # Clean up
      Repo.delete(retrieved)
    end
  end
end
