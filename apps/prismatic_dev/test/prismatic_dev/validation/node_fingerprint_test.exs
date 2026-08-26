defmodule Prismatic.Dev.Validation.NodeFingerprintTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Fingerprint
  alias Prismatic.Dev.GitFixture
  alias Prismatic.Dev.Validation.{Node, NodeFingerprint, Scope}

  doctest NodeFingerprint

  @moduletag :tmp_dir

  @app_mix """
  defmodule Alpha.MixProject do
    use Mix.Project
    def project, do: [app: :alpha, version: "0.1.0", deps: []]
  end
  """

  defp repo!(tmp) do
    GitFixture.init_main!(Path.join(tmp, "repo"), %{
      "mix.exs" => "defmodule Root do\nend\n",
      "mix.lock" => "%{}\n",
      "apps/alpha/mix.exs" => @app_mix,
      "apps/alpha/lib/a.ex" => "defmodule A do\nend\n",
      "apps/beta/mix.exs" => String.replace(@app_mix, "alpha", "beta"),
      "apps/beta/lib/b.ex" => "defmodule B do\nend\n",
      "docs/guide.md" => "# guide\n"
    })
  end

  defp node(id, inputs) do
    %Node{
      id: id,
      description: Atom.to_string(id),
      profile: :fast,
      command: {:mix, ["help"]},
      class: :blocking,
      fingerprint_inputs: inputs
    }
  end

  defp key(repo, node, mode \\ :staged) do
    {:ok, scope} = Scope.resolve(repo, mode: mode)
    fp = Fingerprint.compute(repo, :dev)
    {:ok, key} = NodeFingerprint.compute(node, scope, fp, repo)
    key
  end

  defp stage!(repo, path, content) do
    full = Path.join(repo, path)
    File.mkdir_p!(Path.dirname(full))
    File.write!(full, content)
    GitFixture.git!(repo, ["add", "-A", "--", path])
  end

  describe "stability" do
    test "the same state yields the same 64-hex key twice", %{tmp_dir: tmp} do
      repo = repo!(tmp)
      stage!(repo, "apps/alpha/lib/a.ex", "defmodule A do\n  def x, do: 1\nend\n")
      n = node(:files, [:changed_files, :toolchain])
      k1 = key(repo, n)
      assert k1 =~ ~r/^[a-f0-9]{64}$/
      assert k1 == key(repo, n)
    end

    test "touching mtime changes nothing", %{tmp_dir: tmp} do
      repo = repo!(tmp)
      stage!(repo, "apps/alpha/lib/a.ex", "defmodule A do\n  def x, do: 1\nend\n")
      n = node(:files, [:changed_files, :source_tree, :affected_apps])
      k1 = key(repo, n)
      File.touch!(Path.join(repo, "apps/alpha/lib/a.ex"), {{2031, 1, 1}, {0, 0, 0}})
      assert key(repo, n) == k1
    end
  end

  describe "sensitivity" do
    test "changing a staged file's content changes the key", %{tmp_dir: tmp} do
      repo = repo!(tmp)
      stage!(repo, "apps/alpha/lib/a.ex", "defmodule A do\n  def x, do: 1\nend\n")
      n = node(:files, [:changed_files])
      k1 = key(repo, n)
      stage!(repo, "apps/alpha/lib/a.ex", "defmodule A do\n  def x, do: 2\nend\n")
      refute key(repo, n) == k1
    end

    test "renaming a changed file changes the key even with identical bytes", %{tmp_dir: tmp} do
      repo = repo!(tmp)
      stage!(repo, "apps/alpha/lib/new.ex", "defmodule New do\nend\n")
      n = node(:files, [:changed_files])
      k1 = key(repo, n)
      GitFixture.git!(repo, ["mv", "apps/alpha/lib/new.ex", "apps/alpha/lib/renamed.ex"])
      refute key(repo, n) == k1
    end

    test "node id and impl_version are part of the key", %{tmp_dir: tmp} do
      repo = repo!(tmp)
      n = node(:x, [:repository])
      assert key(repo, n) != key(repo, %{n | id: :y})
      assert key(repo, n) != key(repo, %{n | impl_version: "2"})
    end

    test "a changed-file key ignores unrelated tree changes; a repository key does not",
         %{tmp_dir: tmp} do
      repo = repo!(tmp)
      stage!(repo, "apps/alpha/lib/a.ex", "defmodule A do\n  def x, do: 1\nend\n")
      files = node(:files, [:changed_files])
      global = node(:global, [:repository])
      kf = key(repo, files)
      kg = key(repo, global)

      stage!(repo, "docs/guide.md", "# guide v2\n")
      assert key(repo, files) != kf, "the docs file joined the changed set"
      assert key(repo, global) != kg

      GitFixture.git!(repo, ["commit", "-q", "-m", "both"])
      stage!(repo, "apps/alpha/lib/a.ex", "defmodule A do\n  def x, do: 3\nend\n")
      kf2 = key(repo, files)
      kg2 = key(repo, global)
      stage!(repo, "docs/guide.md", "# guide v3\n")
      GitFixture.git!(repo, ["commit", "-q", "-m", "docs only", "--", "docs/guide.md"])
      # alpha edit still staged; docs moved under HEAD.
      assert key(repo, files) == kf2
      refute key(repo, global) == kg2
    end
  end

  describe "affected apps" do
    test "keys follow the affected app's subtree and ignore other apps", %{tmp_dir: tmp} do
      repo = repo!(tmp)
      stage!(repo, "apps/alpha/lib/a.ex", "defmodule A do\n  def x, do: 1\nend\n")
      n = node(:apps, [:affected_apps])
      k1 = key(repo, n)

      {:ok, scope} = Scope.resolve(repo, mode: :staged)
      assert scope.affected_apps == ["alpha"]
      {:ok, ctx} = NodeFingerprint.context(scope, Fingerprint.compute(repo, :dev), repo)
      assert Map.keys(ctx.app_trees) == ["alpha"]

      # Commit, then edit beta only: alpha's subtree is unchanged but it is no
      # longer affected, so the key must differ (different app set).
      GitFixture.git!(repo, ["commit", "-q", "-m", "alpha"])
      stage!(repo, "apps/beta/lib/b.ex", "defmodule B do\n  def y, do: 2\nend\n")
      refute key(repo, n) == k1
    end

    test "an empty affected set is keyed on the whole apps/ subtree", %{tmp_dir: tmp} do
      repo = repo!(tmp)
      stage!(repo, "docs/guide.md", "# docs only\n")
      n = node(:apps, [:affected_apps])
      k1 = key(repo, n)
      {:ok, scope} = Scope.resolve(repo, mode: :staged)
      assert scope.affected_apps == []

      GitFixture.git!(repo, ["commit", "-q", "-m", "docs"])
      stage!(repo, "apps/beta/lib/b.ex", "defmodule B do\n  def y, do: 2\nend\n")
      GitFixture.git!(repo, ["commit", "-q", "-m", "beta"])
      stage!(repo, "docs/guide.md", "# docs again\n")
      {:ok, scope} = Scope.resolve(repo, mode: :staged)
      assert scope.affected_apps == []
      refute key(repo, n) == k1, "apps/ content differs between the two docs-only states"
    end
  end

  describe "modes" do
    test "staged keys describe the index; base-mode keys fold in the dirty working tree",
         %{tmp_dir: tmp} do
      repo = repo!(tmp)
      base = GitFixture.git!(repo, ["rev-parse", "HEAD"])
      n = node(:tree, [:source_tree])
      staged_clean = key(repo, n, :staged)
      working_clean = key(repo, n, {:base, base})

      File.write!(Path.join(repo, "apps/alpha/lib/a.ex"), "defmodule A do\n  # dirty\nend\n")
      assert key(repo, n, :staged) == staged_clean, "unstaged edits do not move the index tree"
      refute key(repo, n, {:base, base}) == working_clean

      {:ok, scope} = Scope.resolve(repo, mode: :staged)
      {:ok, ctx} = NodeFingerprint.context(scope, Fingerprint.compute(repo, :dev), repo)
      assert ctx.unstaged == ["apps/alpha/lib/a.ex"]

      {:ok, base_scope} = Scope.resolve(repo, mode: {:base, base})
      {:ok, base_ctx} = NodeFingerprint.context(base_scope, Fingerprint.compute(repo, :dev), repo)

      assert base_ctx.unstaged == ["apps/alpha/lib/a.ex"],
             "working modes must also record unstaged tracked-file edits, not just :staged " <>
               "— Reuse.serve_or_refuse relies on this for the HIT-refusal rule"
    end

    test "merge mode keys :merge_tree on the merge result, which differs from the branch tree",
         %{tmp_dir: tmp} do
      repo = repo!(tmp)
      GitFixture.git!(repo, ["checkout", "-q", "-b", "feature"])
      stage!(repo, "apps/alpha/lib/a.ex", "defmodule A do\n  def f, do: :f\nend\n")
      GitFixture.git!(repo, ["commit", "-q", "-m", "feature"])
      GitFixture.git!(repo, ["checkout", "-q", "main"])
      stage!(repo, "apps/beta/lib/b.ex", "defmodule B do\n  def m, do: :m\nend\n")
      GitFixture.git!(repo, ["commit", "-q", "-m", "main"])
      GitFixture.git!(repo, ["checkout", "-q", "feature"])

      merge_node = node(:merge_result, [:merge_tree, :base_sha])
      branch_node = node(:merge_result, [:source_tree, :base_sha])

      {:ok, scope} = Scope.resolve(repo, mode: {:merge, "main"})
      # Diff from the BASE tree to the merge tree: what the merge adds on top
      # of `main` — the branch side only, never main's own commits.
      assert scope.changed_files == ["apps/alpha/lib/a.ex"]
      {:ok, ctx} = NodeFingerprint.context(scope, Fingerprint.compute(repo, :dev), repo)
      assert ctx.merge_tree != ctx.tree
      refute NodeFingerprint.compute(merge_node, ctx) == NodeFingerprint.compute(branch_node, ctx)

      # Base-mode context has no merge tree at all.
      {:ok, base_scope} = Scope.resolve(repo, mode: {:base, "main"})
      {:ok, base_ctx} = NodeFingerprint.context(base_scope, Fingerprint.compute(repo, :dev), repo)
      assert base_ctx.merge_tree == nil

      refute NodeFingerprint.compute(merge_node, base_ctx) ==
               NodeFingerprint.compute(merge_node, ctx)
    end
  end

  test "reads_working_tree?/1 recognises tree-shaped inputs" do
    assert NodeFingerprint.reads_working_tree?(node(:a, [:source_tree, :toolchain]))
    assert NodeFingerprint.reads_working_tree?(node(:a, [:changed_files]))
    refute NodeFingerprint.reads_working_tree?(node(:a, [:dependencies, :toolchain]))
    refute NodeFingerprint.reads_working_tree?(node(:a, [:merge_tree, :base_sha]))
  end
end
