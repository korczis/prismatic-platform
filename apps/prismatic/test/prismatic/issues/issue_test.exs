defmodule Prismatic.Issues.IssueTest do
  use ExUnit.Case, async: true

  alias Prismatic.Issues.Issue

  describe "new/1" do
    test "creates issue with defaults" do
      issue = Issue.new(%{title: "Test issue"})

      assert issue.title == "Test issue"
      assert issue.status == :created
      assert issue.priority == :p2
      assert issue.labels == []
      assert issue.progress_percent == 0
    end

    test "creates issue with all fields" do
      issue =
        Issue.new(%{
          title: "Complex issue",
          description: "A detailed description",
          hierarchical_id: "L1.2.3",
          priority: :p1,
          labels: [:implementation, :testing],
          estimated_minutes: 60
        })

      assert issue.title == "Complex issue"
      assert issue.hierarchical_id == "L1.2.3"
      assert issue.priority == :p1
      assert issue.labels == [:implementation, :testing]
      assert issue.estimated_minutes == 60
    end
  end

  describe "transition/2" do
    test "creates transitions from created to todo" do
      issue = Issue.new(%{title: "Test"})
      assert issue.status == :created

      {:ok, issue} = Issue.transition(issue, :create)
      assert issue.status == :todo
    end

    test "starts issue from todo" do
      issue = Issue.new(%{title: "Test"})
      {:ok, issue} = Issue.transition(issue, :create)
      {:ok, issue} = Issue.transition(issue, :start)

      assert issue.status == :in_progress
      assert issue.started_at != nil
    end

    test "completes issue from in_progress" do
      issue = Issue.new(%{title: "Test"})
      {:ok, issue} = Issue.transition(issue, :create)
      {:ok, issue} = Issue.transition(issue, :start)
      {:ok, issue} = Issue.transition(issue, :complete)

      assert issue.status == :done
      assert issue.completed_at != nil
    end

    test "blocks issue" do
      issue = Issue.new(%{title: "Test"})
      {:ok, issue} = Issue.transition(issue, :create)
      {:ok, issue} = Issue.transition(issue, :start)
      {:ok, issue} = Issue.transition(issue, :block)

      assert issue.status == :blocked
    end

    test "unblocks issue" do
      issue = Issue.new(%{title: "Test"})
      {:ok, issue} = Issue.transition(issue, :create)
      {:ok, issue} = Issue.transition(issue, :start)
      {:ok, issue} = Issue.transition(issue, :block)
      {:ok, issue} = Issue.transition(issue, :unblock)

      assert issue.status == :ready
    end

    test "cancels from any state" do
      issue = Issue.new(%{title: "Test"})
      {:ok, issue} = Issue.transition(issue, :create)
      {:ok, issue} = Issue.transition(issue, :start)
      {:ok, issue} = Issue.transition(issue, :cancel)

      assert issue.status == :cancelled
    end

    test "reopens cancelled issue" do
      issue = Issue.new(%{title: "Test"})
      {:ok, issue} = Issue.transition(issue, :create)
      {:ok, issue} = Issue.transition(issue, :cancel)
      {:ok, issue} = Issue.transition(issue, :reopen)

      assert issue.status == :todo
    end

    test "rejects invalid transition" do
      issue = Issue.new(%{title: "Test"})
      {:ok, issue} = Issue.transition(issue, :create)

      # Can't complete from todo directly
      {:error, :invalid_transition} = Issue.transition(issue, :complete)
    end
  end

  describe "can_transition?/2" do
    test "returns true for valid transitions" do
      issue = %Issue{status: :todo}
      assert Issue.can_transition?(issue, :in_progress)
      assert Issue.can_transition?(issue, :blocked)
      assert Issue.can_transition?(issue, :cancelled)
    end

    test "returns false for invalid transitions" do
      issue = %Issue{status: :todo}
      refute Issue.can_transition?(issue, :done)
      refute Issue.can_transition?(issue, :review)
    end
  end

  describe "valid_transitions/1" do
    test "returns valid next states" do
      issue = %Issue{status: :in_progress}
      transitions = Issue.valid_transitions(issue)

      assert :review in transitions
      assert :blocked in transitions
      assert :done in transitions
      assert :cancelled in transitions
    end
  end

  describe "terminal?/1" do
    test "returns true for done" do
      assert Issue.terminal?(%Issue{status: :done})
    end

    test "returns true for cancelled" do
      assert Issue.terminal?(%Issue{status: :cancelled})
    end

    test "returns false for other statuses" do
      refute Issue.terminal?(%Issue{status: :in_progress})
      refute Issue.terminal?(%Issue{status: :todo})
    end
  end

  describe "active?/1" do
    test "returns true for in_progress" do
      assert Issue.active?(%Issue{status: :in_progress})
    end

    test "returns true for review" do
      assert Issue.active?(%Issue{status: :review})
    end

    test "returns false for other statuses" do
      refute Issue.active?(%Issue{status: :todo})
      refute Issue.active?(%Issue{status: :done})
    end
  end

  describe "blocked?/1" do
    test "returns true for blocked status" do
      assert Issue.blocked?(%Issue{status: :blocked, blocked_by: []})
    end

    test "returns true when has blockers" do
      assert Issue.blocked?(%Issue{status: :in_progress, blocked_by: ["uuid-1"]})
    end

    test "returns false when not blocked" do
      refute Issue.blocked?(%Issue{status: :in_progress, blocked_by: []})
    end
  end

  describe "update_progress/2" do
    test "updates progress percentage" do
      issue = %Issue{status: :in_progress, progress_percent: 0}
      {:ok, issue} = Issue.update_progress(issue, 50)

      assert issue.progress_percent == 50
    end

    test "auto-completes at 100%" do
      issue = %Issue{status: :in_progress, progress_percent: 90}
      {:ok, issue} = Issue.update_progress(issue, 100)

      assert issue.status == :done
      assert issue.progress_percent == 100
    end

    test "auto-starts from todo" do
      issue = %Issue{status: :todo, progress_percent: 0}
      {:ok, issue} = Issue.update_progress(issue, 25)

      assert issue.status == :in_progress
      assert issue.progress_percent == 25
    end

    test "rejects invalid progress" do
      issue = %Issue{status: :in_progress}

      assert {:error, :invalid_progress} = Issue.update_progress(issue, -1)
      assert {:error, :invalid_progress} = Issue.update_progress(issue, 101)
    end
  end

  describe "add_time/2" do
    test "adds time to actual_minutes" do
      issue = %Issue{actual_minutes: 30}
      issue = Issue.add_time(issue, 15)

      assert issue.actual_minutes == 45
    end

    test "handles nil actual_minutes" do
      issue = %Issue{actual_minutes: nil}
      issue = Issue.add_time(issue, 10)

      assert issue.actual_minutes == 10
    end
  end

  describe "valid_hierarchical_id?/1" do
    test "validates correct formats" do
      assert Issue.valid_hierarchical_id?("L1")
      assert Issue.valid_hierarchical_id?("L1.2")
      assert Issue.valid_hierarchical_id?("L1.2.3")
      assert Issue.valid_hierarchical_id?("L10.20.30")
    end

    test "rejects invalid formats" do
      refute Issue.valid_hierarchical_id?("1.2.3")
      refute Issue.valid_hierarchical_id?("L1.2.a")
      refute Issue.valid_hierarchical_id?("L")
      refute Issue.valid_hierarchical_id?("")
      refute Issue.valid_hierarchical_id?(nil)
    end
  end

  describe "extract_level/1" do
    test "extracts level from hierarchical ID" do
      assert Issue.extract_level("L1.2.3") == 1
      assert Issue.extract_level("L2.3.1") == 2
      assert Issue.extract_level("L3") == 3
    end

    test "returns nil for invalid ID" do
      assert Issue.extract_level("invalid") == nil
      assert Issue.extract_level(nil) == nil
    end
  end
end
