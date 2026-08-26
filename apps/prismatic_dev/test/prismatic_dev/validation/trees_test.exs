defmodule Prismatic.Dev.Validation.TreesTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.GitFixture
  alias Prismatic.Dev.Validation.Trees

  @moduletag :tmp_dir

  defp repo!(tmp) do
    GitFixture.init_main!(Path.join(tmp, "repo"), %{
      "README.md" => "fixture\n",
      "apps/alpha/lib/a.ex" => "defmodule A do\nend\n",
      "apps/beta/lib/b.ex" => "defmodule B do\nend\n"
    })
  end

  test "index tree equals HEAD tree in a clean repo and moves with staged edits", %{tmp_dir: tmp} do
    repo = repo!(tmp)
    {:ok, head_tree} = Trees.head_tree(repo)
    {:ok, index_tree} = Trees.index_tree(repo)
    assert head_tree == index_tree

    File.write!(Path.join(repo, "apps/alpha/lib/a.ex"), "defmodule A do\n  # edit\nend\n")
    {:ok, ^index_tree} = Trees.index_tree(repo)
    {:ok, unstaged} = Trees.unstaged_tracked_changes(repo)
    assert unstaged == ["apps/alpha/lib/a.ex"]

    GitFixture.git!(repo, ["add", "apps/alpha/lib/a.ex"])
    {:ok, staged_tree} = Trees.index_tree(repo)
    refute staged_tree == head_tree
    assert {:ok, []} = Trees.unstaged_tracked_changes(repo)
  end

  test "subtree ids isolate apps; an absent path is nil", %{tmp_dir: tmp} do
    repo = repo!(tmp)
    {:ok, tree} = Trees.head_tree(repo)
    {:ok, alpha} = Trees.subtree(repo, tree, "apps/alpha")
    {:ok, beta} = Trees.subtree(repo, tree, "apps/beta")
    assert {:ok, nil} = Trees.subtree(repo, tree, "apps/gamma")

    File.write!(Path.join(repo, "apps/beta/lib/b.ex"), "defmodule B do\n  # edit\nend\n")
    GitFixture.git!(repo, ["add", "-A"])
    {:ok, tree2} = Trees.index_tree(repo)
    assert {:ok, ^alpha} = Trees.subtree(repo, tree2, "apps/alpha")
    assert {:ok, beta2} = Trees.subtree(repo, tree2, "apps/beta")
    refute beta2 == beta
  end

  test "blob ids come from content, not mtime", %{tmp_dir: tmp} do
    repo = repo!(tmp)
    {:ok, tree} = Trees.head_tree(repo)
    path = "apps/alpha/lib/a.ex"
    {:ok, %{^path => oid}} = Trees.blobs_in_tree(repo, tree, [path])
    assert %{^path => ^oid} = Trees.blobs_in_worktree(repo, [path])

    File.touch!(Path.join(repo, path), {{2030, 1, 1}, {0, 0, 0}})
    assert %{^path => ^oid} = Trees.blobs_in_worktree(repo, [path])

    File.write!(Path.join(repo, path), "defmodule A do\n  def x, do: 1\nend\n")
    assert %{^path => other} = Trees.blobs_in_worktree(repo, [path])
    refute other == oid
    assert %{"missing.ex" => nil} = Trees.blobs_in_worktree(repo, ["missing.ex"])
  end

  test "merge_tree returns the merge result and rejects conflicts", %{tmp_dir: tmp} do
    repo = repo!(tmp)
    base = GitFixture.git!(repo, ["rev-parse", "HEAD"])

    GitFixture.git!(repo, ["checkout", "-q", "-b", "feature"])
    File.write!(Path.join(repo, "apps/alpha/lib/a.ex"), "defmodule A do\n  def f, do: :f\nend\n")
    GitFixture.git!(repo, ["commit", "-q", "-am", "feature"])

    GitFixture.git!(repo, ["checkout", "-q", "main"])
    File.write!(Path.join(repo, "apps/beta/lib/b.ex"), "defmodule B do\n  def m, do: :m\nend\n")
    GitFixture.git!(repo, ["commit", "-q", "-am", "main moves"])
    GitFixture.git!(repo, ["checkout", "-q", "feature"])

    {:ok, merge} = Trees.merge_tree(repo, "main")
    {:ok, head_tree} = Trees.head_tree(repo)
    {:ok, main_tree} = Trees.tree_of(repo, "main")
    refute merge in [head_tree, main_tree]

    {:ok, base_tree} = Trees.tree_of(repo, base)

    assert {:ok, ["apps/alpha/lib/a.ex", "apps/beta/lib/b.ex"]} =
             Trees.changed_between(repo, base_tree, merge)

    # Conflict: both sides edit the same line.
    GitFixture.git!(repo, ["checkout", "-q", "main"])
    File.write!(Path.join(repo, "apps/alpha/lib/a.ex"), "defmodule A do\n  def f, do: :g\nend\n")
    GitFixture.git!(repo, ["commit", "-q", "-am", "conflicting"])
    GitFixture.git!(repo, ["checkout", "-q", "feature"])
    assert {:error, message} = Trees.merge_tree(repo, "main")
    assert message =~ "conflicts"
  end

  test "working_diff_hash is nil when clean and scoped by path", %{tmp_dir: tmp} do
    repo = repo!(tmp)
    assert {:ok, nil} = Trees.working_diff_hash(repo)
    File.write!(Path.join(repo, "apps/beta/lib/b.ex"), "defmodule B do\n  # x\nend\n")
    assert {:ok, hash} = Trees.working_diff_hash(repo)
    assert {:ok, ^hash} = Trees.working_diff_hash(repo, ["apps/beta"])
    assert {:ok, nil} = Trees.working_diff_hash(repo, ["apps/alpha"])
  end

  test "git errors are reported, never raised", %{tmp_dir: tmp} do
    repo = repo!(tmp)
    assert {:error, message} = Trees.resolve(repo, "no-such-ref")
    assert message =~ "git rev-parse"
    assert Trees.null_sha() == String.duplicate("0", 40)
  end
end
