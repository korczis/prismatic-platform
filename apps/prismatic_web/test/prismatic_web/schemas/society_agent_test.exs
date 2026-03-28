defmodule PrismaticWeb.Schemas.SocietyAgentTest do
  use ExUnit.Case, async: true

  alias PrismaticWeb.Schemas.SocietyAgent

  test "module is loaded" do
    assert Code.ensure_loaded?(SocietyAgent)
  end

  describe "changeset/2" do
    test "valid changeset with required fields" do
      attrs = %{
        society_id: Ecto.UUID.generate(),
        agent_id: "test-agent-001",
        role: "worker",
        status: "active",
        joined_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      changeset = SocietyAgent.changeset(%SocietyAgent{}, attrs)
      assert changeset.valid?
    end

    test "invalid changeset missing required fields" do
      changeset = SocietyAgent.changeset(%SocietyAgent{}, %{})
      refute changeset.valid?
      assert %{society_id: ["can't be blank"]} = errors_on(changeset)
      assert %{agent_id: ["can't be blank"]} = errors_on(changeset)
    end

    test "rejects invalid role" do
      attrs = %{
        society_id: Ecto.UUID.generate(),
        agent_id: "test-agent",
        role: "invalid_role",
        status: "active",
        joined_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      changeset = SocietyAgent.changeset(%SocietyAgent{}, attrs)
      refute changeset.valid?
      assert %{role: ["is invalid"]} = errors_on(changeset)
    end

    test "rejects invalid status" do
      attrs = %{
        society_id: Ecto.UUID.generate(),
        agent_id: "test-agent",
        role: "worker",
        status: "bogus",
        joined_at: DateTime.truncate(DateTime.utc_now(), :second)
      }

      changeset = SocietyAgent.changeset(%SocietyAgent{}, attrs)
      refute changeset.valid?
      assert %{status: ["is invalid"]} = errors_on(changeset)
    end
  end

  describe "has_capabilities?/2" do
    test "returns true when agent has all required capabilities" do
      agent = %SocietyAgent{capabilities: ["osint", "analysis", "reporting"]}
      assert SocietyAgent.has_capabilities?(agent, ["osint", "analysis"])
    end

    test "returns false when agent lacks required capabilities" do
      agent = %SocietyAgent{capabilities: ["osint"]}
      refute SocietyAgent.has_capabilities?(agent, ["osint", "analysis"])
    end

    test "returns true for empty required capabilities" do
      agent = %SocietyAgent{capabilities: ["osint"]}
      assert SocietyAgent.has_capabilities?(agent, [])
    end
  end

  describe "available_for_task?/1" do
    test "returns true for active agent" do
      agent = %SocietyAgent{status: "active"}
      assert SocietyAgent.available_for_task?(agent)
    end

    test "returns false for busy agent" do
      agent = %SocietyAgent{status: "busy"}
      refute SocietyAgent.available_for_task?(agent)
    end
  end

  describe "get_agent_stats/1" do
    test "returns stats with zero tasks" do
      agent = %SocietyAgent{
        tasks_completed: 0,
        tasks_failed: 0,
        contribution_score: nil,
        role: "worker",
        status: "active",
        capabilities: ["osint"],
        joined_at: DateTime.truncate(DateTime.utc_now(), :second),
        last_active_at: nil
      }

      stats = SocietyAgent.get_agent_stats(agent)
      assert stats.total_tasks == 0
      assert stats.success_rate == 0.0
      assert stats.role == "worker"
    end

    test "calculates success rate correctly" do
      agent = %SocietyAgent{
        tasks_completed: 8,
        tasks_failed: 2,
        contribution_score: nil,
        role: "specialist",
        status: "active",
        capabilities: [],
        joined_at: DateTime.truncate(DateTime.utc_now(), :second),
        last_active_at: nil
      }

      stats = SocietyAgent.get_agent_stats(agent)
      assert stats.total_tasks == 10
      assert stats.success_rate == 80.0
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
