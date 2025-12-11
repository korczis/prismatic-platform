defmodule Prismatic.Issues.IntegrationTest do
  use ExUnit.Case, async: false

  alias Prismatic.Issues
  alias Prismatic.Issues.Tracker

  setup do
    # Start the tracker for each test
    case Tracker.start_link([]) do
      {:ok, _pid} -> :ok
      {:error, {:already_started, _pid}} -> :ok
    end

    :ok
  end

  describe "full issue lifecycle" do
    test "creates and tracks issue through complete workflow" do
      # Create an issue - it automatically transitions to :todo
      {:ok, issue} =
        Issues.create_issue(%{
          title: "Test Issue",
          description: "Test description",
          priority: :p1,
          labels: [:testing, :integration]
        })

      assert issue.title == "Test Issue"
      # create_issue automatically transitions to :todo
      assert issue.status == :todo

      # Start working
      {:ok, issue} = Issues.start_issue(issue.id)
      assert issue.status == :in_progress
      assert issue.started_at != nil

      # Update progress
      {:ok, issue} = Issues.update_progress(issue.id, 50)
      assert issue.progress_percent == 50

      # Complete
      {:ok, issue} = Issues.complete_issue(issue.id)
      assert issue.status == :done
      assert issue.completed_at != nil
    end

    test "handles blocking workflow" do
      {:ok, issue} = Issues.create_issue(%{title: "Blockable issue"})
      # Issue is already in :todo state after creation
      assert issue.status == :todo

      # Start work
      {:ok, issue} = Issues.start_issue(issue.id)
      assert issue.status == :in_progress

      # Block the issue
      {:ok, issue} = Issues.transition_issue(issue.id, :block)
      assert issue.status == :blocked

      # Unblock
      {:ok, issue} = Issues.transition_issue(issue.id, :unblock)
      assert issue.status == :ready

      # Resume work (from ready state, use :start_from_ready event)
      {:ok, issue} = Issues.transition_issue(issue.id, :start_from_ready)
      assert issue.status == :in_progress
    end

    test "handles cancellation and reopening" do
      {:ok, issue} = Issues.create_issue(%{title: "Cancelable issue"})
      # Issue is already in :todo state
      assert issue.status == :todo

      # Cancel directly from :todo
      {:ok, issue} = Issues.transition_issue(issue.id, :cancel)
      assert issue.status == :cancelled

      # Reopen
      {:ok, issue} = Issues.transition_issue(issue.id, :reopen)
      assert issue.status == :todo
    end
  end

  describe "extraction and tracking" do
    test "extracts issues from text and tracks them" do
      text = """
      ## L1 Main Task
      This is the main task description.

      ### L1.1 Subtask One
      First subtask with details.

      ### L1.2 Subtask Two
      Second subtask with details.
      """

      # Use :pattern mode to avoid LLM dependency
      {:ok, issues} = Issues.extract(text, mode: :pattern)

      assert length(issues) == 3

      # Verify hierarchical IDs
      hierarchical_ids = Enum.map(issues, & &1.hierarchical_id) |> Enum.sort()
      assert hierarchical_ids == ["L1", "L1.1", "L1.2"]

      # All extracted issues start in :todo state
      for issue <- issues do
        assert issue.status == :todo
      end

      # Verify we can get them back by hierarchical ID
      {:ok, l1_issue} = Issues.get_issue("L1")
      assert l1_issue.title =~ "Main Task"
    end
  end

  describe "filtering and querying" do
    test "filters issues by status" do
      {:ok, issue1} = Issues.create_issue(%{title: "Issue 1 - filterable"})
      {:ok, issue2} = Issues.create_issue(%{title: "Issue 2 - filterable"})

      # Both start as :todo
      assert issue1.status == :todo
      assert issue2.status == :todo

      # Start working on issue1
      {:ok, _} = Issues.start_issue(issue1.id)

      # Filter by status
      todo_issues = Issues.list_issues(status: :todo)
      in_progress_issues = Issues.list_issues(status: :in_progress)

      assert Enum.any?(todo_issues, &(&1.id == issue2.id))
      assert Enum.any?(in_progress_issues, &(&1.id == issue1.id))
    end

    test "filters issues by priority" do
      {:ok, p1_issue} = Issues.create_issue(%{title: "P1 Issue - priority test", priority: :p1})
      {:ok, p3_issue} = Issues.create_issue(%{title: "P3 Issue - priority test", priority: :p3})

      p1_issues = Issues.list_issues(priority: :p1)
      p3_issues = Issues.list_issues(priority: :p3)

      assert Enum.any?(p1_issues, &(&1.id == p1_issue.id))
      assert Enum.any?(p3_issues, &(&1.id == p3_issue.id))
    end

    test "filters issues by labels" do
      # Use valid labels from @standard_labels
      {:ok, bug_issue} =
        Issues.create_issue(%{
          title: "Bug Issue - labels test",
          labels: [:bugfix, :security]
        })

      {:ok, feature_issue} =
        Issues.create_issue(%{
          title: "Feature Issue - labels test",
          labels: [:feature, :frontend]
        })

      bugfix_issues = Issues.list_issues(labels: ~w(bugfix)a)
      feature_issues = Issues.list_issues(labels: ~w(feature)a)

      assert Enum.any?(bugfix_issues, &(&1.id == bug_issue.id))
      assert Enum.any?(feature_issues, &(&1.id == feature_issue.id))
    end
  end

  describe "statistics" do
    test "returns correct stats" do
      {:ok, _} = Issues.create_issue(%{title: "Stat test 1"})
      {:ok, _} = Issues.create_issue(%{title: "Stat test 2"})

      stats = Issues.stats()

      assert is_map(stats)
      assert stats.total >= 2
      assert is_map(stats.by_status)
      assert is_map(stats.by_priority)
    end
  end

  describe "progress tracking" do
    test "auto-starts issue when progress is set from todo" do
      {:ok, issue} = Issues.create_issue(%{title: "Progress test"})
      assert issue.status == :todo

      # Setting progress auto-starts the issue
      {:ok, issue} = Issues.update_progress(issue.id, 25)
      assert issue.status == :in_progress
      assert issue.progress_percent == 25
    end

    test "auto-completes issue at 100% progress" do
      {:ok, issue} = Issues.create_issue(%{title: "Auto-complete test"})
      {:ok, issue} = Issues.start_issue(issue.id)

      # Progress to 100% auto-completes
      {:ok, issue} = Issues.update_progress(issue.id, 100)
      assert issue.status == :done
      assert issue.progress_percent == 100
    end
  end
end
