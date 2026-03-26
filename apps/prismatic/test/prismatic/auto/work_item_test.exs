defmodule Prismatic.Auto.WorkItemTest do
  use ExUnit.Case, async: true

  alias Prismatic.Auto.WorkItem

  describe "new/1" do
    test "creates a work item with required fields" do
      item = WorkItem.new(%{gitlab_iid: 42, title: "Fix login bug"})

      assert item.gitlab_iid == 42
      assert item.title == "Fix login bug"
      assert item.status == :queued
      assert item.priority == :medium
      assert item.progress_log == []
      assert is_binary(item.id)
    end

    test "creates a work item with all optional fields" do
      item =
        WorkItem.new(%{
          gitlab_iid: 99,
          title: "Add feature",
          gitlab_url: "https://gitlab.com/issue/99",
          description: "Detailed description",
          priority: :critical,
          labels: ["enhancement", "priority::critical"],
          assignee: "korczis"
        })

      assert item.priority == :critical
      assert item.labels == ["enhancement", "priority::critical"]
      assert item.assignee == "korczis"
      assert item.gitlab_url == "https://gitlab.com/issue/99"
    end

    test "raises on missing required fields" do
      assert_raise KeyError, fn ->
        WorkItem.new(%{title: "No IID"})
      end
    end
  end

  describe "transition/2" do
    test "valid transitions follow the state machine" do
      item = WorkItem.new(%{gitlab_iid: 1, title: "Test"})
      assert item.status == :queued

      {:ok, item} = WorkItem.transition(item, :picked)
      assert item.status == :picked
      assert item.started_at != nil

      {:ok, item} = WorkItem.transition(item, :analyzing)
      assert item.status == :analyzing

      {:ok, item} = WorkItem.transition(item, :implementing)
      assert item.status == :implementing

      {:ok, item} = WorkItem.transition(item, :testing)
      assert item.status == :testing

      {:ok, item} = WorkItem.transition(item, :committing)
      assert item.status == :committing

      {:ok, item} = WorkItem.transition(item, :syncing)
      assert item.status == :syncing

      {:ok, item} = WorkItem.transition(item, :completed)
      assert item.status == :completed
      assert item.completed_at != nil
    end

    test "rejects invalid transitions" do
      item = WorkItem.new(%{gitlab_iid: 1, title: "Test"})

      assert {:error, msg} = WorkItem.transition(item, :completed)
      assert msg =~ "Invalid transition"
    end

    test "can transition to :failed from any active state" do
      for start_status <- [:picked, :analyzing, :implementing, :testing, :committing, :syncing] do
        item = WorkItem.new(%{gitlab_iid: 1, title: "Test"})

        # Walk to the target state
        {:ok, item} = WorkItem.transition(item, :picked)

        item =
          Enum.reduce_while(
            [:analyzing, :implementing, :testing, :committing, :syncing],
            item,
            fn status, acc ->
              if acc.status == start_status do
                {:halt, acc}
              else
                {:ok, new} = WorkItem.transition(acc, status)
                {:cont, new}
              end
            end
          )

        {:ok, failed} = WorkItem.transition(item, :failed)
        assert failed.status == :failed
        assert failed.completed_at != nil
      end
    end

    test "can transition to :skipped from early states" do
      item = WorkItem.new(%{gitlab_iid: 1, title: "Test"})

      {:ok, skipped} = WorkItem.transition(item, :skipped)
      assert skipped.status == :skipped
    end

    test "adds log entries on transition" do
      item = WorkItem.new(%{gitlab_iid: 1, title: "Test"})
      {:ok, item} = WorkItem.transition(item, :picked)

      assert length(item.progress_log) == 1
      [{_ts, msg}] = item.progress_log
      assert msg =~ "queued -> picked"
    end
  end

  describe "fail/2" do
    test "transitions to failed with error message" do
      item = WorkItem.new(%{gitlab_iid: 1, title: "Test"})
      {:ok, item} = WorkItem.transition(item, :picked)

      {:ok, failed} = WorkItem.fail(item, "Compilation error")

      assert failed.status == :failed
      assert failed.error == "Compilation error"
    end

    test "fails for terminal states" do
      item = WorkItem.new(%{gitlab_iid: 1, title: "Test"})
      {:ok, item} = WorkItem.transition(item, :picked)
      {:ok, item} = WorkItem.transition(item, :analyzing)
      {:ok, item} = WorkItem.transition(item, :implementing)
      {:ok, item} = WorkItem.transition(item, :testing)
      {:ok, item} = WorkItem.transition(item, :committing)
      {:ok, item} = WorkItem.transition(item, :syncing)
      {:ok, item} = WorkItem.transition(item, :completed)

      assert {:error, _} = WorkItem.fail(item, "Too late")
    end
  end

  describe "log/2" do
    test "adds a log entry" do
      item = WorkItem.new(%{gitlab_iid: 1, title: "Test"})
      item = WorkItem.log(item, "Starting work")

      assert length(item.progress_log) == 1
      [{ts, msg}] = item.progress_log
      assert msg == "Starting work"
      assert %DateTime{} = ts
    end

    test "prepends new entries" do
      item = WorkItem.new(%{gitlab_iid: 1, title: "Test"})
      item = WorkItem.log(item, "First")
      item = WorkItem.log(item, "Second")

      assert length(item.progress_log) == 2
      [{_, msg1}, {_, msg2}] = item.progress_log
      assert msg1 == "Second"
      assert msg2 == "First"
    end
  end

  describe "compare_priority/2" do
    test "critical < high < medium < low" do
      critical = WorkItem.new(%{gitlab_iid: 1, title: "A", priority: :critical})
      high = WorkItem.new(%{gitlab_iid: 2, title: "B", priority: :high})
      medium = WorkItem.new(%{gitlab_iid: 3, title: "C", priority: :medium})
      low = WorkItem.new(%{gitlab_iid: 4, title: "D", priority: :low})

      assert WorkItem.compare_priority(critical, high) == :lt
      assert WorkItem.compare_priority(high, medium) == :lt
      assert WorkItem.compare_priority(medium, low) == :lt
      assert WorkItem.compare_priority(critical, low) == :lt
    end

    test "same priority returns :eq" do
      a = WorkItem.new(%{gitlab_iid: 1, title: "A", priority: :high})
      b = WorkItem.new(%{gitlab_iid: 2, title: "B", priority: :high})

      assert WorkItem.compare_priority(a, b) == :eq
    end
  end

  describe "terminal?/1" do
    test "completed, failed, skipped are terminal" do
      for status <- [:completed, :failed, :skipped] do
        item = %WorkItem{
          id: "x",
          gitlab_iid: 1,
          title: "T",
          status: status
        }

        assert WorkItem.terminal?(item)
      end
    end

    test "active states are not terminal" do
      for status <- [:queued, :picked, :analyzing, :implementing, :testing, :committing, :syncing] do
        item = %WorkItem{
          id: "x",
          gitlab_iid: 1,
          title: "T",
          status: status
        }

        refute WorkItem.terminal?(item)
      end
    end
  end

  describe "duration/1" do
    test "returns seconds between start and completion" do
      item = %WorkItem{
        id: "x",
        gitlab_iid: 1,
        title: "T",
        status: :completed,
        started_at: ~U[2026-01-01 00:00:00Z],
        completed_at: ~U[2026-01-01 00:05:00Z]
      }

      assert WorkItem.duration(item) == 300
    end

    test "returns nil when not completed" do
      item = WorkItem.new(%{gitlab_iid: 1, title: "T"})
      assert WorkItem.duration(item) == nil
    end
  end
end
