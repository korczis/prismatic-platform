defmodule Prismatic.Auto.ExecutorTest do
  use ExUnit.Case, async: true

  alias Prismatic.Auto.{Executor, WorkItem}

  describe "analyze/2" do
    test "analyzes a bug fix issue" do
      item =
        WorkItem.new(%{
          gitlab_iid: 42,
          title: "Fix login page crash",
          description: "The login page crashes when email is empty",
          labels: ["bug", "priority::high"]
        })

      {:ok, analyzed} = Executor.analyze(item, %{})

      assert analyzed.analysis != nil
      assert analyzed.analysis.issue_type == :bug_fix
      assert analyzed.analysis.suggested_type == "fix"
      assert analyzed.analysis.estimated_complexity in [:simple, :moderate, :complex, :critical]
      assert length(analyzed.progress_log) > 0
    end

    test "analyzes a feature request" do
      item =
        WorkItem.new(%{
          gitlab_iid: 99,
          title: "Add new dashboard for metrics",
          description: "We need a comprehensive dashboard that shows...",
          labels: ["feature", "enhancement"]
        })

      {:ok, analyzed} = Executor.analyze(item, %{})

      assert analyzed.analysis.issue_type == :feature
      assert analyzed.analysis.suggested_type == "feat"
    end

    test "analyzes a documentation issue" do
      item =
        WorkItem.new(%{
          gitlab_iid: 10,
          title: "Update API documentation",
          labels: ["documentation"]
        })

      {:ok, analyzed} = Executor.analyze(item, %{})

      assert analyzed.analysis.issue_type == :documentation
      assert analyzed.analysis.suggested_type == "docs"
      assert analyzed.analysis.suggested_scope == "docs"
    end

    test "analyzes a refactoring issue" do
      item =
        WorkItem.new(%{
          gitlab_iid: 15,
          title: "Refactor auth module to reduce complexity",
          labels: ["refactor", "code-quality"]
        })

      {:ok, analyzed} = Executor.analyze(item, %{})

      assert analyzed.analysis.issue_type == :refactoring
      assert analyzed.analysis.suggested_type == "refactor"
    end

    test "estimates complexity based on description length" do
      short_item =
        WorkItem.new(%{
          gitlab_iid: 1,
          title: "Small fix",
          description: "Fix typo"
        })

      long_item =
        WorkItem.new(%{
          gitlab_iid: 2,
          title: "Big feature",
          description:
            String.duplicate("This is a complex feature that requires extensive work. ", 20)
        })

      {:ok, short_analyzed} = Executor.analyze(short_item, %{})
      {:ok, long_analyzed} = Executor.analyze(long_item, %{})

      # Short description should be simpler
      assert short_analyzed.analysis.estimated_complexity in [:simple, :moderate]
      # Long description should be more complex
      assert long_analyzed.analysis.estimated_complexity in [:complex, :critical]
    end

    test "suggests scope from labels" do
      osint_item =
        WorkItem.new(%{
          gitlab_iid: 1,
          title: "OSINT improvement",
          labels: ["enhancement", "osint"]
        })

      web_item =
        WorkItem.new(%{
          gitlab_iid: 2,
          title: "Web improvement",
          labels: ["enhancement", "web"]
        })

      {:ok, osint_analyzed} = Executor.analyze(osint_item, %{})
      {:ok, web_analyzed} = Executor.analyze(web_item, %{})

      assert osint_analyzed.analysis.suggested_scope == "osint"
      assert web_analyzed.analysis.suggested_scope == "web"
    end
  end
end
