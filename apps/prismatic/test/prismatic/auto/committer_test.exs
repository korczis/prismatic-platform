defmodule Prismatic.Auto.CommitterTest do
  use ExUnit.Case, async: true

  alias Prismatic.Auto.{Committer, WorkItem}

  describe "format_commit_message/2" do
    test "formats with type and scope" do
      item = %WorkItem{
        id: "x",
        gitlab_iid: 42,
        title: "Fix bug",
        status: :committing
      }

      msg =
        Committer.format_commit_message(item, %{
          type: "fix",
          scope: "auth",
          message: "resolve token race condition"
        })

      assert msg =~ "fix(auth): resolve token race condition"
      assert msg =~ "Refs: #42"
      assert msg =~ "Co-Authored-By: Claude"
    end

    test "formats without scope" do
      item = %WorkItem{
        id: "x",
        gitlab_iid: 10,
        title: "Add feature",
        status: :committing
      }

      msg =
        Committer.format_commit_message(item, %{
          type: "feat",
          message: "add new dashboard"
        })

      assert msg =~ "feat: add new dashboard"
      assert msg =~ "Refs: #10"
    end

    test "uses Closes keyword when close option is true" do
      item = %WorkItem{
        id: "x",
        gitlab_iid: 55,
        title: "Fix issue",
        status: :committing
      }

      msg =
        Committer.format_commit_message(item, %{
          type: "fix",
          scope: "web",
          message: "fix login form",
          close: true
        })

      assert msg =~ "Closes: #55"
      refute msg =~ "Refs: #55"
    end

    test "uses defaults when no options provided" do
      item = %WorkItem{
        id: "x",
        gitlab_iid: 1,
        title: "Test",
        status: :committing
      }

      msg = Committer.format_commit_message(item, %{})

      assert msg =~ "feat: autonomous implementation"
      assert msg =~ "Refs: #1"
    end
  end
end
