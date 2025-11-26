defmodule Prismatic.Societies.DecisionEngineTest do
  use ExUnit.Case, async: true

  alias Prismatic.Societies.DecisionEngine
  alias Prismatic.Societies.Schema.{SocietyMember, SocietyTask}

  # Helper function to create test tasks
  defp create_task(attrs \\ %{}) do
    defaults = %{
      id: Ecto.UUID.generate(),
      society_id: Ecto.UUID.generate(),
      title: "Test Task",
      description: "Test task description",
      status: :pending,
      priority: :normal,
      requirements: %{},
      assigned_members: [],
      dependencies: [],
      progress_percentage: 0,
      inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
      updated_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    # Convert attrs to map if it's a keyword list
    attrs_map = if is_list(attrs), do: Enum.into(attrs, %{}), else: attrs
    struct(SocietyTask, Map.merge(defaults, attrs_map))
  end

  # Helper function to create test members
  defp create_member(attrs \\ %{}) do
    defaults = %{
      id: Ecto.UUID.generate(),
      society_id: Ecto.UUID.generate(),
      agent_id: "agent-#{:rand.uniform(1000)}",
      role: :worker,
      status: :active,
      capabilities: [],
      configuration: %{},
      tasks_completed: 0,
      tasks_failed: 0,
      contribution_score: 50.0,
      joined_at: DateTime.truncate(DateTime.utc_now(), :second),
      inserted_at: DateTime.truncate(DateTime.utc_now(), :second),
      updated_at: DateTime.truncate(DateTime.utc_now(), :second)
    }

    # Convert attrs to map if it's a keyword list
    attrs_map = if is_list(attrs), do: Enum.into(attrs, %{}), else: attrs
    struct(SocietyMember, Map.merge(defaults, attrs_map))
  end

  describe "assign_task with :priority policy" do
    test "selects members with highest contribution scores" do
      task = create_task(priority: :normal)

      members = [
        create_member(agent_id: "agent-001", contribution_score: 90.0),
        create_member(agent_id: "agent-002", contribution_score: 75.0),
        create_member(agent_id: "agent-003", contribution_score: 50.0)
      ]

      assert {:ok, decision} = DecisionEngine.assign_task(task, members, :priority)

      # Should select top contributor for normal priority task (team size = 1)
      assert decision.selected_members == ["agent-001"]
      assert decision.confidence == 0.7
      assert decision.reasoning =~ "contribution scores"
      assert is_map(decision.execution_plan)
      assert is_map(decision.risk_assessment)
    end

    test "selects multiple members for high priority tasks" do
      task = create_task(priority: :high)

      members = [
        create_member(agent_id: "agent-001", contribution_score: 90.0),
        create_member(agent_id: "agent-002", contribution_score: 75.0),
        create_member(agent_id: "agent-003", contribution_score: 50.0)
      ]

      assert {:ok, decision} = DecisionEngine.assign_task(task, members, :priority)

      # High priority = team size of 2
      assert length(decision.selected_members) == 2
      assert "agent-001" in decision.selected_members
      assert "agent-002" in decision.selected_members
    end

    test "selects 3 members for critical priority tasks" do
      task = create_task(priority: :critical)

      members = [
        create_member(agent_id: "agent-001", contribution_score: 90.0),
        create_member(agent_id: "agent-002", contribution_score: 75.0),
        create_member(agent_id: "agent-003", contribution_score: 50.0),
        create_member(agent_id: "agent-004", contribution_score: 25.0)
      ]

      assert {:ok, decision} = DecisionEngine.assign_task(task, members, :priority)

      # Critical priority = team size of 3
      assert length(decision.selected_members) == 3
    end
  end

  describe "assign_task with :capability policy" do
    test "selects members with matching capabilities" do
      task =
        create_task(
          requirements: %{
            "capabilities" => ["elixir", "testing"]
          }
        )

      members = [
        create_member(agent_id: "agent-001", capabilities: ["elixir", "testing", "devops"]),
        create_member(agent_id: "agent-002", capabilities: ["python", "ml"]),
        create_member(agent_id: "agent-003", capabilities: ["elixir", "testing"])
      ]

      assert {:ok, decision} = DecisionEngine.assign_task(task, members, :capability)

      # Should select members with required capabilities
      assert decision.selected_members in [["agent-001"], ["agent-003"]]
      assert decision.confidence > 0.5
      assert decision.reasoning =~ "capabilities"
    end

    test "returns error when no members have matching capabilities" do
      task =
        create_task(
          requirements: %{
            "capabilities" => ["rust", "blockchain"]
          }
        )

      members = [
        create_member(agent_id: "agent-001", capabilities: ["elixir", "testing"]),
        create_member(agent_id: "agent-002", capabilities: ["python", "ml"])
      ]

      assert {:error, :no_matching_capabilities} =
               DecisionEngine.assign_task(task, members, :capability)
    end

    test "works with no required capabilities" do
      task = create_task(requirements: %{})

      members = [
        create_member(agent_id: "agent-001", capabilities: []),
        create_member(agent_id: "agent-002", capabilities: [])
      ]

      assert {:ok, decision} = DecisionEngine.assign_task(task, members, :capability)

      # Should select any member when no capabilities required
      assert length(decision.selected_members) == 1
    end
  end

  describe "assign_task with :load_balanced policy" do
    test "selects members with lowest task completion count" do
      task = create_task(priority: :normal)

      members = [
        create_member(agent_id: "agent-001", tasks_completed: 10),
        create_member(agent_id: "agent-002", tasks_completed: 5),
        create_member(agent_id: "agent-003", tasks_completed: 15)
      ]

      assert {:ok, decision} = DecisionEngine.assign_task(task, members, :load_balanced)

      # Should select member with lowest task count
      assert decision.selected_members == ["agent-002"]
      assert decision.confidence == 0.6
      assert decision.reasoning =~ "Load balanced"
    end

    test "distributes to multiple members for high priority tasks" do
      task = create_task(priority: :high)

      members = [
        create_member(agent_id: "agent-001", tasks_completed: 10),
        create_member(agent_id: "agent-002", tasks_completed: 5),
        create_member(agent_id: "agent-003", tasks_completed: 7)
      ]

      assert {:ok, decision} = DecisionEngine.assign_task(task, members, :load_balanced)

      # Should select 2 members with lowest counts
      assert length(decision.selected_members) == 2
      assert "agent-002" in decision.selected_members
      assert "agent-003" in decision.selected_members
    end
  end

  describe "assign_task with :risk_based policy" do
    test "selects experienced members for high-risk (critical priority) tasks" do
      task = create_task(priority: :critical, description: "Very complex critical task")

      members = [
        create_member(agent_id: "leader-001", role: :leader),
        create_member(agent_id: "specialist-001", role: :specialist),
        create_member(agent_id: "worker-001", role: :worker),
        create_member(agent_id: "worker-002", role: :worker)
      ]

      assert {:ok, decision} = DecisionEngine.assign_task(task, members, :risk_based)

      # Should prefer leaders and specialists for high risk
      assert decision.risk_assessment.level == :high
      assert decision.confidence == 0.95

      assert "leader-001" in decision.selected_members or
               "specialist-001" in decision.selected_members
    end

    test "uses balanced selection for medium-risk (high priority) tasks" do
      task = create_task(priority: :high, description: "Moderately complex task")

      members = [
        create_member(agent_id: "agent-001", role: :leader),
        create_member(agent_id: "agent-002", role: :worker),
        create_member(agent_id: "agent-003", role: :worker)
      ]

      assert {:ok, decision} = DecisionEngine.assign_task(task, members, :risk_based)

      assert decision.risk_assessment.level == :medium
      assert decision.confidence == 0.75
      # High priority = 2 members
      assert length(decision.selected_members) == 2
    end

    test "uses any members for low-risk tasks" do
      task = create_task(priority: :normal, description: "Simple task")

      members = [
        create_member(agent_id: "agent-001"),
        create_member(agent_id: "agent-002"),
        create_member(agent_id: "agent-003")
      ]

      assert {:ok, decision} = DecisionEngine.assign_task(task, members, :risk_based)

      assert decision.risk_assessment.level == :low
      assert decision.confidence == 0.6
      # Normal priority = 1 member
      assert length(decision.selected_members) == 1
    end
  end

  describe "assign_task with :voting policy" do
    test "performs voting among leaders and specialists" do
      task = create_task(priority: :normal)

      members = [
        create_member(agent_id: "leader-001", role: :leader),
        create_member(agent_id: "specialist-001", role: :specialist),
        create_member(agent_id: "worker-001", role: :worker),
        create_member(agent_id: "worker-002", role: :worker)
      ]

      assert {:ok, decision} = DecisionEngine.assign_task(task, members, :voting)

      assert decision.confidence == 0.8
      assert decision.reasoning =~ "Consensus voting"
      assert Map.has_key?(decision, :voting_results)
      assert is_list(decision.voting_results)
      # Normal priority = 1 member
      assert length(decision.selected_members) == 1
    end

    test "works when no leaders/specialists are present" do
      task = create_task(priority: :normal)

      members = [
        create_member(agent_id: "worker-001", role: :worker),
        create_member(agent_id: "worker-002", role: :worker),
        create_member(agent_id: "worker-003", role: :worker)
      ]

      # No voters (leaders/specialists), so voting results will be empty
      assert {:ok, decision} = DecisionEngine.assign_task(task, members, :voting)

      assert is_list(decision.voting_results)
      # Still makes a decision even without voters
      assert is_list(decision.selected_members)
    end
  end

  describe "assign_task with :round_robin policy" do
    test "assigns tasks in round-robin fashion" do
      task = create_task(priority: :normal)

      members = [
        create_member(agent_id: "agent-001"),
        create_member(agent_id: "agent-002"),
        create_member(agent_id: "agent-003")
      ]

      assert {:ok, decision} = DecisionEngine.assign_task(task, members, :round_robin)

      # Round-robin just takes first N members (where N = team size)
      assert length(decision.selected_members) == 1
      assert decision.confidence == 0.5
      assert decision.reasoning =~ "Round-robin"
    end

    test "assigns to multiple members for high priority" do
      task = create_task(priority: :high)

      members = [
        create_member(agent_id: "agent-001"),
        create_member(agent_id: "agent-002"),
        create_member(agent_id: "agent-003")
      ]

      assert {:ok, decision} = DecisionEngine.assign_task(task, members, :round_robin)

      # High priority = 2 members
      assert length(decision.selected_members) == 2
    end
  end

  describe "error handling" do
    test "returns error when no members are available" do
      task = create_task()
      members = []

      assert {:error, :no_available_members} =
               DecisionEngine.assign_task(task, members, :priority)

      assert {:error, :no_available_members} =
               DecisionEngine.assign_task(task, members, :capability)

      assert {:error, :no_available_members} =
               DecisionEngine.assign_task(task, members, :load_balanced)
    end

    test "handles default policy (capability) when policy not specified" do
      task = create_task(requirements: %{})

      members = [
        create_member(agent_id: "agent-001", capabilities: ["elixir"])
      ]

      # Default policy is :capability
      assert {:ok, decision} = DecisionEngine.assign_task(task, members)

      assert is_list(decision.selected_members)
      assert is_map(decision.execution_plan)
    end

    test "execution plan includes required fields" do
      task = create_task(priority: :normal)
      members = [create_member(agent_id: "agent-001")]

      assert {:ok, decision} = DecisionEngine.assign_task(task, members, :priority)

      # Verify execution plan structure
      plan = decision.execution_plan
      assert Map.has_key?(plan, :task_id)
      assert Map.has_key?(plan, :assigned_to)
      assert Map.has_key?(plan, :estimated_duration_ms)
      assert Map.has_key?(plan, :steps)
      assert Map.has_key?(plan, :checkpoints)
      assert is_list(plan.steps)
      assert is_list(plan.checkpoints)
    end

    test "risk assessment includes required fields" do
      task = create_task(priority: :critical)
      members = [create_member(agent_id: "agent-001")]

      assert {:ok, decision} = DecisionEngine.assign_task(task, members, :priority)

      # Verify risk assessment structure
      risk = decision.risk_assessment
      assert Map.has_key?(risk, :level)
      assert Map.has_key?(risk, :factors)
      assert Map.has_key?(risk, :mitigation)
      assert risk.level in [:low, :medium, :high]
      assert is_list(risk.factors)
      assert is_binary(risk.mitigation)
    end
  end
end
