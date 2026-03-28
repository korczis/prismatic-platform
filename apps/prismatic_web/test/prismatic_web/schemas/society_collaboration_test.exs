defmodule PrismaticWeb.Schemas.SocietyCollaborationTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Schemas.SocietyCollaboration

  test "module is loaded" do
    assert Code.ensure_loaded?(SocietyCollaboration)
  end

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{
        society_id: Ecto.UUID.generate(),
        collaboration_type: "task_sharing",
        status: "active",
        participants: ["agent-1", "agent-2"],
        started_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      changeset = SocietyCollaboration.changeset(%SocietyCollaboration{}, attrs)
      assert changeset.valid?
    end

    test "invalid changeset missing required fields" do
      changeset = SocietyCollaboration.changeset(%SocietyCollaboration{}, %{})
      refute changeset.valid?
      assert %{society_id: ["can't be blank"]} = errors_on(changeset)
    end

    test "rejects invalid collaboration_type" do
      attrs = %{
        society_id: Ecto.UUID.generate(),
        collaboration_type: "invalid_type",
        status: "active",
        participants: ["agent-1"],
        started_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      changeset = SocietyCollaboration.changeset(%SocietyCollaboration{}, attrs)
      refute changeset.valid?
      assert %{collaboration_type: ["is invalid"]} = errors_on(changeset)
    end
  end

  describe "active?/1" do
    test "returns true for active collaboration" do
      collab = %SocietyCollaboration{status: "active"}
      assert SocietyCollaboration.active?(collab)
    end

    test "returns true for paused collaboration" do
      collab = %SocietyCollaboration{status: "paused"}
      assert SocietyCollaboration.active?(collab)
    end

    test "returns false for completed collaboration" do
      collab = %SocietyCollaboration{status: "completed"}
      refute SocietyCollaboration.active?(collab)
    end
  end

  describe "get_collaboration_stats/1" do
    test "returns stats map" do
      collab = %SocietyCollaboration{
        collaboration_type: "task_sharing",
        status: "active",
        participants: ["agent-1", "agent-2", "agent-3"],
        interaction_count: 15,
        decision_count: 3,
        consensus_score: nil,
        efficiency_score: nil,
        started_at: nil,
        ended_at: nil,
        last_interaction_at: nil
      }

      stats = SocietyCollaboration.get_collaboration_stats(collab)
      assert stats.participants_count == 3
      assert stats.interaction_count == 15
      assert stats.decision_count == 3
    end
  end

  describe "get_recent_communications/2" do
    test "returns last N entries from communication log" do
      collab = %SocietyCollaboration{
        communication_log: [
          %{"msg" => "first"},
          %{"msg" => "second"},
          %{"msg" => "third"}
        ]
      }

      recent = SocietyCollaboration.get_recent_communications(collab, 2)
      assert length(recent) == 2
      assert hd(recent)["msg"] == "third"
    end
  end

  describe "get_recent_decisions/2" do
    test "returns last N decisions" do
      collab = %SocietyCollaboration{
        decisions: [
          %{"decision" => "a"},
          %{"decision" => "b"},
          %{"decision" => "c"}
        ]
      }

      recent = SocietyCollaboration.get_recent_decisions(collab, 1)
      assert length(recent) == 1
      assert hd(recent)["decision"] == "c"
    end
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, opts} ->
      Regex.replace(~r"%{(\w+)}", msg, fn _, key ->
        opts |> Keyword.get(String.to_existing_atom(key), key) |> to_string()
      end)
    end)
  end
end
