defmodule Prismatic.Societies.IntegrationTestSocietyAgentAdditionTest do
  use Prismatic.DataCase, async: false

  alias Prismatic.Societies
  alias Prismatic.Societies.IntegrationTestSociety

  setup do
    # Ensure the Integration Test Society exists and is fresh for each test
    {:ok, society} = IntegrationTestSociety.ensure_society()
    %{society: society}
  end

  describe "IntegrationTestSociety agent addition workflow" do
    test "adding an agent with a valid role succeeds", %{society: society} do
      agent_id = "valid-agent-1"
      assert {:ok, member} = Societies.add_member(society, agent_id, :leader)
      assert member.agent_id == agent_id
      assert member.role == :leader
    end

    test "adding an agent with an invalid role fails with a clear error", %{society: society} do
      agent_id = "invalid-role-agent"
      result = Societies.add_member(society, agent_id, :not_a_real_role)
      assert {:error, msg} = result
      assert String.contains?(msg, "Invalid role")
      assert String.contains?(msg, "Allowed roles")
    end

    test "adding the same agent to the same society twice is prevented with a clear error", %{
      society: society
    } do
      agent_id = "duplicate-agent"
      assert {:ok, _member} = Societies.add_member(society, agent_id, :specialist)
      result = Societies.add_member(society, agent_id, :specialist)
      assert {:error, msg} = result
      assert String.contains?(msg, "already a member")
    end

    test "valid, non-duplicate agent additions succeed", %{society: society} do
      agent_id1 = "unique-agent-1"
      agent_id2 = "unique-agent-2"
      assert {:ok, member1} = Societies.add_member(society, agent_id1, :worker)
      assert member1.agent_id == agent_id1
      assert member1.role == :worker
      assert {:ok, member2} = Societies.add_member(society, agent_id2, :advisor)
      assert member2.agent_id == agent_id2
      assert member2.role == :advisor
    end
  end
end

defmodule Prismatic.Societies.IntegrationTest do
  @moduledoc """
  Integration test for societies system.

  Tests the complete workflow:
  1. Initialize a society (TechTeam)
  2. Submit development tasks
  3. Execute tasks with agent coordination
  4. Verify artifacts and results
  5. Check performance metrics
  """

  use Prismatic.DataCase, async: false

  alias Prismatic.Repo
  alias Prismatic.Societies.TechTeam
  alias Prismatic.Societies.Orchestrator

  alias Prismatic.Societies.Schema.{
    Society,
    SocietyMember,
    SocietyTask,
    SocietyRun,
    SocietyArtifact
  }

  setup_all do
    # Configure LLM to use mock provider for tests
    Prismatic.LLMTestConfig.setup_test_config()
    on_exit(fn -> Prismatic.LLMTestConfig.reset_test_config() end)
    :ok
  end

  describe "TechTeam society initialization" do
    test "initializes society with default members" do
      {:ok, society} = TechTeam.initialize()

      assert society.type == :tech_team
      assert society.status == :active
      assert society.name == "Technical Team"

      # Verify society capabilities
      assert "code_generation" in society.capabilities
      assert "testing" in society.capabilities
      assert "documentation" in society.capabilities

      # Verify society goals
      assert "Deliver high-quality code" in society.goals

      # Load members
      members = Repo.all(Ecto.Query.from(m in SocietyMember, where: m.society_id == ^society.id))

      assert length(members) == 6

      # Verify leader exists
      leader = Enum.find(members, &(&1.role == :leader))
      assert leader.agent_id == "tech-leader"
      assert "planning" in leader.capabilities
      assert "coordination" in leader.capabilities

      # Verify specialist exists
      specialist = Enum.find(members, &(&1.role == :specialist))
      assert specialist.agent_id == "architect"
      assert "architecture" in specialist.capabilities

      # Verify workers exist
      workers = Enum.filter(members, &(&1.role == :worker))
      assert length(workers) == 3

      # Verify advisor exists
      advisor = Enum.find(members, &(&1.role == :advisor))
      assert advisor.agent_id == "reviewer"
      assert "code_review" in advisor.capabilities
    end

    test "returns existing society on second initialization" do
      {:ok, society1} = TechTeam.initialize()
      {:ok, society2} = TechTeam.initialize()

      assert society1.id == society2.id
    end
  end

  describe "TechTeam task execution" do
    setup do
      {:ok, society} = TechTeam.initialize()
      %{society: society}
    end

    test "executes simple development task end-to-end", %{society: society} do
      # Create task
      task_attrs = %{
        society_id: society.id,
        title: "Add user authentication",
        description: "Implement user authentication with JWT tokens",
        status: :pending,
        priority: :high,
        requirements: %{
          "capabilities" => ["backend", "elixir"],
          "estimated_hours" => 8
        }
      }

      {:ok, task} =
        %SocietyTask{}
        |> SocietyTask.changeset(task_attrs)
        |> Repo.insert()

      # Execute task
      {:ok, result} = TechTeam.execute_task(task)

      # Verify analysis
      assert result.analysis.complexity in [:low, :medium, :high]
      assert is_list(result.analysis.capabilities)
      assert is_integer(result.analysis.estimated_hours)
      assert is_binary(result.analysis.llm_analysis)

      # Verify plan
      assert result.plan.milestones
      assert length(result.plan.milestones) == 4
      assert result.plan.testing_strategy
      assert is_binary(result.plan.llm_plan)

      # Verify agent assignments
      assert result.assignments.selected_members
      assert result.assignments.primary_provider == :anthropic
      assert result.assignments.fallback_providers == [:openai, :mock]

      # Verify implementation
      assert result.implementation.files_generated
      assert length(result.implementation.files_generated) >= 3
      assert result.implementation.code_stats.total_lines > 0
      assert result.implementation.code_stats.test_coverage >= 0.0

      # Verify validation
      assert result.validation.tests_passing == true
      assert result.validation.coverage >= 0.0
      assert result.validation.linter_issues >= 0

      # Verify artifacts
      assert result.artifacts.artifacts
      assert result.artifacts.count >= 2

      # Reload task and verify updates
      updated_task = Repo.reload!(task)
      assert updated_task.plan
      assert updated_task.assigned_members

      # Verify run was created
      run = Repo.one!(Ecto.Query.from(r in SocietyRun, where: r.task_id == ^task.id))
      assert run.status == :completed
      assert run.run_number == 1
      assert run.duration_ms
      assert run.completed_at
      assert !Enum.empty?(run.execution_log)

      # Verify artifacts in database
      artifacts = Repo.all(Ecto.Query.from(a in SocietyArtifact, where: a.run_id == ^run.id))
      assert length(artifacts) >= 2

      code_artifact = Enum.find(artifacts, &(&1.type == :code))
      assert code_artifact
      assert code_artifact.name == "implementation.ex"
      assert code_artifact.content

      report_artifact = Enum.find(artifacts, &(&1.type == :report))
      assert report_artifact
      assert report_artifact.name == "implementation_report.md"
      assert report_artifact.content
      assert String.contains?(report_artifact.content, "Implementation Report")
    end

    test "handles task execution with multiple runs", %{society: society} do
      # Create task
      {:ok, task} =
        %SocietyTask{}
        |> SocietyTask.changeset(%{
          society_id: society.id,
          title: "Refactor payment module",
          description: "Clean up payment processing code",
          status: :pending,
          priority: :normal,
          requirements: %{
            "capabilities" => ["backend", "elixir"]
          }
        })
        |> Repo.insert()

      # Execute task twice (simulate retry)
      {:ok, _result1} = TechTeam.execute_task(task)
      {:ok, _result2} = TechTeam.execute_task(task)

      # Verify both runs exist
      runs =
        Repo.all(
          Ecto.Query.from(r in SocietyRun, where: r.task_id == ^task.id, order_by: r.run_number)
        )

      assert length(runs) == 2

      assert Enum.at(runs, 0).run_number == 1
      assert Enum.at(runs, 1).run_number == 2

      # Both runs should have artifacts
      artifacts_run1 =
        Repo.all(Ecto.Query.from(a in SocietyArtifact, where: a.run_id == ^Enum.at(runs, 0).id))

      artifacts_run2 =
        Repo.all(Ecto.Query.from(a in SocietyArtifact, where: a.run_id == ^Enum.at(runs, 1).id))

      assert length(artifacts_run1) >= 2
      assert length(artifacts_run2) >= 2
    end

    test "tracks execution logs throughout workflow", %{society: society} do
      {:ok, task} =
        %SocietyTask{}
        |> SocietyTask.changeset(%{
          society_id: society.id,
          title: "Add API rate limiting",
          description: "Implement rate limiting for API endpoints",
          status: :pending,
          priority: :high,
          requirements: %{
            "capabilities" => ["backend", "phoenix"]
          }
        })
        |> Repo.insert()

      {:ok, _result} = TechTeam.execute_task(task)

      run = Repo.one!(Ecto.Query.from(r in SocietyRun, where: r.task_id == ^task.id))

      # Verify execution log has all workflow steps
      log_steps = Enum.map(run.execution_log, & &1["step"])

      assert "analyze_backlog" in log_steps
      assert "create_plan" in log_steps
      assert "select_agents" in log_steps
      assert "execute_implementation" in log_steps
      assert "validate" in log_steps
      assert "generate_artifacts" in log_steps

      # Verify each step has started and completed status
      analyze_logs = Enum.filter(run.execution_log, &(&1["step"] == "analyze_backlog"))
      assert Enum.any?(analyze_logs, &(&1["status"] == "started"))
      assert Enum.any?(analyze_logs, &(&1["status"] == "completed"))
    end
  end

  describe "Orchestrator integration" do
    setup do
      {:ok, _society} = TechTeam.initialize()
      {:ok, _pid} = Orchestrator.start_link([])
      :ok
    end

    test "submits and executes task through orchestrator" do
      task_params = %{
        title: "Implement caching layer",
        description: "Add Redis caching to improve performance",
        priority: :high,
        requirements: %{
          "capabilities" => ["backend", "elixir"]
        }
      }

      {:ok, task_id} = Orchestrator.submit_task(:tech_team, task_params)

      assert is_binary(task_id)

      # Verify task was created
      task = Repo.get!(SocietyTask, task_id)
      assert task.title == "Implement caching layer"
      assert task.status == :pending

      # Execute task
      {:ok, _result} = Orchestrator.execute_next_task()

      # Verify task completed
      updated_task = Repo.reload!(task)
      assert updated_task.completed_at

      # Verify run exists
      run = Repo.one!(Ecto.Query.from(r in SocietyRun, where: r.task_id == ^task.id))
      assert run.status == :completed
    end

    test "handles multiple tasks in queue" do
      # Submit multiple tasks
      tasks = [
        %{
          title: "Task 1",
          description: "First task",
          priority: :high,
          requirements: %{"capabilities" => ["backend"]}
        },
        %{
          title: "Task 2",
          description: "Second task",
          priority: :normal,
          requirements: %{"capabilities" => ["testing"]}
        },
        %{
          title: "Task 3",
          description: "Third task",
          priority: :low,
          requirements: %{"capabilities" => ["frontend"]}
        }
      ]

      task_ids =
        Enum.map(tasks, fn task_params ->
          {:ok, task_id} = Orchestrator.submit_task(:tech_team, task_params)
          task_id
        end)

      assert length(task_ids) == 3

      # All tasks should be pending
      pending_tasks = Repo.all(Ecto.Query.from(t in SocietyTask, where: t.id in ^task_ids))
      assert Enum.all?(pending_tasks, &(&1.status == :pending))

      # Execute all tasks
      Enum.each(task_ids, fn _task_id ->
        {:ok, _result} = Orchestrator.execute_next_task()
      end)

      # Verify all have runs
      runs = Repo.all(Ecto.Query.from(r in SocietyRun, where: r.task_id in ^task_ids))
      assert length(runs) == 3
      assert Enum.all?(runs, &(&1.status == :completed))
    end
  end

  describe "Society performance metrics" do
    setup do
      {:ok, society} = TechTeam.initialize()
      %{society: society}
    end

    test "updates society metrics after task completion", %{society: society} do
      # Create and execute task
      {:ok, task} =
        %SocietyTask{}
        |> SocietyTask.changeset(%{
          society_id: society.id,
          title: "Add logging",
          description: "Implement comprehensive logging",
          status: :pending,
          priority: :normal,
          requirements: %{
            "capabilities" => ["backend"]
          }
        })
        |> Repo.insert()

      {:ok, _result} = TechTeam.execute_task(task)

      # Update society metrics (in real implementation, this would be automatic)
      run = Repo.one!(Ecto.Query.from(r in SocietyRun, where: r.task_id == ^task.id))

      updated_society =
        society
        |> Society.metrics_changeset(%{
          total_tasks: 1,
          completed_tasks: 1,
          failed_tasks: 0,
          avg_completion_time_ms: run.duration_ms,
          last_active_at: DateTime.truncate(DateTime.utc_now(), :second)
        })
        |> Repo.update!()

      assert updated_society.total_tasks == 1
      assert updated_society.completed_tasks == 1
      assert updated_society.failed_tasks == 0
      assert updated_society.avg_completion_time_ms == run.duration_ms
      assert updated_society.last_active_at
    end
  end

  describe "Member performance tracking" do
    setup do
      {:ok, society} = TechTeam.initialize()
      members = Repo.all(Ecto.Query.from(m in SocietyMember, where: m.society_id == ^society.id))
      %{society: society, members: members}
    end

    test "tracks member contributions", %{society: society, members: members} do
      # Create task
      {:ok, task} =
        %SocietyTask{}
        |> SocietyTask.changeset(%{
          society_id: society.id,
          title: "Optimize backend performance",
          description: "Improve backend performance",
          status: :pending,
          priority: :high,
          requirements: %{
            "capabilities" => ["backend", "elixir"]
          }
        })
        |> Repo.insert()

      {:ok, result} = TechTeam.execute_task(task)

      # Update member metrics
      selected_member_id = hd(result.assignments.selected_members)
      member = Enum.find(members, &(&1.agent_id == selected_member_id))

      updated_member =
        member
        |> SocietyMember.changeset(%{
          tasks_completed: member.tasks_completed + 1,
          contribution_score: 0.85,
          last_active_at: DateTime.truncate(DateTime.utc_now(), :second)
        })
        |> Repo.update!()

      assert updated_member.tasks_completed == 1
      assert updated_member.contribution_score == 0.85
      assert updated_member.last_active_at
    end
  end
end
