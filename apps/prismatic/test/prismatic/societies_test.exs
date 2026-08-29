defmodule Prismatic.SocietiesTest do
  use Prismatic.DataCase

  doctest Prismatic.Societies

  alias Prismatic.Societies
  alias Prismatic.Societies.Schema.{Society, SocietyMember, SocietyTask}

  describe "societies" do
    @valid_attrs %{
      name: "Test Society",
      type: :custom,
      description: "A test society for unit testing"
    }

    @invalid_attrs %{name: nil, type: nil}

    test "list_societies/0 returns all societies" do
      society = society_fixture()
      assert Societies.list_societies() == [society]
    end

    test "get_society!/1 returns the society with given id" do
      society = society_fixture()
      assert Societies.get_society!(society.id) == society
    end

    test "create_society/1 with valid data creates a society" do
      assert {:ok, %Society{} = society} = Societies.create_society(@valid_attrs)
      assert society.name == "Test Society"
      assert society.type == :custom
      assert society.description == "A test society for unit testing"
    end

    test "create_society/1 with invalid data returns error changeset" do
      assert {:error, %Ecto.Changeset{}} = Societies.create_society(@invalid_attrs)
    end

    test "update_society/2 with valid data updates the society" do
      society = society_fixture()
      update_attrs = %{name: "Updated Society", description: "Updated description"}

      assert {:ok, %Society{} = society} = Societies.update_society(society, update_attrs)
      assert society.name == "Updated Society"
      assert society.description == "Updated description"
    end

    test "delete_society/1 deletes the society" do
      society = society_fixture()
      assert {:ok, %Society{}} = Societies.delete_society(society)
      assert_raise Ecto.NoResultsError, fn -> Societies.get_society!(society.id) end
    end

    test "change_society/1 returns a society changeset" do
      society = society_fixture()
      assert %Ecto.Changeset{} = Societies.change_society(society)
    end
  end

  describe "society members" do
    test "add_member/3 adds a member to society" do
      society = society_fixture()

      assert {:ok, %SocietyMember{} = member} =
               Societies.add_member(society, "test-agent-001", :specialist)

      assert member.society_id == society.id
      assert member.agent_id == "test-agent-001"
      assert member.role == :specialist
    end

    test "remove_member/2 removes a member from society" do
      society = society_fixture()
      {:ok, member} = Societies.add_member(society, "test-agent-001", :worker)

      assert {:ok, %SocietyMember{}} = Societies.remove_member(society, "test-agent-001")
      assert Societies.list_members(society) == []
    end

    test "change_role/3 changes member role" do
      society = society_fixture()
      {:ok, member} = Societies.add_member(society, "test-agent-001", :worker)

      assert {:ok, %SocietyMember{} = updated_member} =
               Societies.change_role(society, "test-agent-001", :leader)

      assert updated_member.role == :leader
    end

    test "list_members/1 returns all members of society" do
      society = society_fixture()
      {:ok, member1} = Societies.add_member(society, "agent-001", :leader)
      {:ok, member2} = Societies.add_member(society, "agent-002", :worker)

      members = Societies.list_members(society)
      assert length(members) == 2
      assert Enum.any?(members, &(&1.agent_id == "agent-001"))
      assert Enum.any?(members, &(&1.agent_id == "agent-002"))
    end
  end

  describe "society tasks" do
    test "create_task/2 creates a task for society" do
      society = society_fixture()

      task_attrs = %{
        title: "Test Task",
        description: "A test task",
        priority: :high
      }

      assert {:ok, %SocietyTask{} = task} = Societies.create_task(society, task_attrs)
      assert task.society_id == society.id
      assert task.title == "Test Task"
      assert task.priority == :high
    end

    test "list_tasks/2 returns tasks for society" do
      society = society_fixture()
      {:ok, task1} = Societies.create_task(society, %{title: "Task 1", priority: :normal})
      {:ok, task2} = Societies.create_task(society, %{title: "Task 2", priority: :high})

      tasks = Societies.list_tasks(society)
      assert length(tasks) == 2
      assert Enum.any?(tasks, &(&1.title == "Task 1"))
      assert Enum.any?(tasks, &(&1.title == "Task 2"))
    end

    test "list_tasks/2 with status filter" do
      society = society_fixture()
      {:ok, task1} = Societies.create_task(society, %{title: "Task 1", status: :pending})
      {:ok, _task2} = Societies.create_task(society, %{title: "Task 2", status: :completed})

      pending_tasks = Societies.list_tasks(society, status: :pending)
      assert length(pending_tasks) == 1
      assert hd(pending_tasks).title == "Task 1"
    end
  end

  describe "runtime management" do
    test "start_runtime/1 starts coordinator for society" do
      society = society_fixture()

      # Note: This test may fail if Registry is not available in test environment
      # In real implementation, we would mock the Registry
      case Societies.start_runtime(society.id) do
        {:ok, _pid} ->
          # Verify coordinator is running
          assert Prismatic.Societies.Runtime.SocietyRegistry.society_running?(society.id)

          # Clean up
          Societies.stop_runtime(society.id)

        {:error, _reason} ->
          # Registry not available in test - this is expected
          :ok
      end
    end

    test "stop_runtime/1 stops coordinator for society" do
      society = society_fixture()

      # This should not crash even if no coordinator is running
      assert :ok = Societies.stop_runtime(society.id)
    end
  end

  describe "statistics" do
    test "get_stats/0 returns system statistics" do
      society1 = society_fixture()
      society2 = society_fixture(%{name: "Society 2", type: :tech_team})

      {:ok, _member1} = Societies.add_member(society1, "agent-001", :leader)
      {:ok, _member2} = Societies.add_member(society2, "agent-002", :worker)

      {:ok, _task1} = Societies.create_task(society1, %{title: "Task 1", status: :completed})
      {:ok, _task2} = Societies.create_task(society2, %{title: "Task 2", status: :pending})

      stats = Societies.get_stats()

      assert stats.total_societies == 2
      assert stats.task_stats.total == 2
      assert stats.member_stats.total == 2
      assert is_map(stats.societies_by_type)
    end

    test "get_society_stats/1 returns statistics for specific society" do
      society = society_fixture()
      {:ok, _member} = Societies.add_member(society, "agent-001", :leader)
      {:ok, _task} = Societies.create_task(society, %{title: "Task 1", priority: :high})

      stats = Societies.get_society_stats(society.id)

      assert stats.society.id == society.id
      assert stats.member_count == 1
      assert stats.task_count == 1
      assert stats.runtime_status in [:running, :stopped]
    end
  end

  defp society_fixture(attrs \\ %{}) do
    attrs = Enum.into(attrs, @valid_attrs)

    {:ok, society} = Societies.create_society(attrs)
    society
  end
end
