defmodule Prismatic.Dev.Validation.ReuseTest do
  # async: false — PRISMATIC_CACHE_ROOT is process-global (CacheCase).
  use Prismatic.Dev.CacheCase, async: false

  alias Prismatic.Dev.Cache.ResultCache
  alias Prismatic.Dev.GitFixture
  alias Prismatic.Dev.Validation
  alias Prismatic.Dev.Validation.{Node, Reuse}

  doctest Reuse

  # In-process node commands — hermetic, nothing real runs.
  def ok_probe(_repo_root), do: :ok
  def fail_probe(_repo_root), do: {:error, "boom"}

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
      "docs/guide.md" => "# guide\n"
    })
  end

  defp stage!(repo, path, content) do
    full = Path.join(repo, path)
    File.mkdir_p!(Path.dirname(full))
    File.write!(full, content)
    GitFixture.git!(repo, ["add", "-A", "--", path])
  end

  defp fun_node(id, target, attrs \\ []) do
    struct!(
      %Node{
        id: id,
        description: Atom.to_string(id),
        profile: :fast,
        command: {:fun, __MODULE__, target},
        class: :blocking,
        fingerprint_inputs: [:source_tree, :toolchain],
        absorbed_from: ["fixture"]
      },
      attrs
    )
  end

  # A FAST-shaped fake graph: whole-tree node, changed-file node, app node.
  defp fake_nodes do
    [
      fun_node(:fmt, :ok_probe, fingerprint_inputs: [:source_tree, :toolchain]),
      fun_node(:files, :ok_probe,
        requires: [:fmt],
        fingerprint_inputs: [:changed_files, :toolchain]
      ),
      fun_node(:apps, :ok_probe,
        requires: [:fmt],
        fingerprint_inputs: [:affected_apps, :dependencies]
      )
    ]
  end

  defp opts(repo, extra) do
    Keyword.merge(
      [repo_root: repo, nodes: fake_nodes(), write_evidence: false, io: fn _ -> :ok end],
      extra
    )
  end

  defp decisions(repo, extra) do
    {:ok, _entries, _scope, reuse} = Validation.plan_with_reuse(:fast, opts(repo, extra))
    Map.new(reuse.decisions, fn {id, d} -> {id, elem(d, 0)} end)
  end

  describe "trust contexts" do
    @tag :tmp_dir
    test "a developer PASS is LOCAL_VALIDATED: hits precommit/prepush/merge, not ci/release",
         %{tmp_dir: tmp} do
      repo = repo!(tmp)
      stage!(repo, "apps/alpha/lib/a.ex", "defmodule A do\n  def x, do: 1\nend\n")

      {:ok, evidence} = Validation.run(:fast, opts(repo, context: "developer"))
      assert evidence.exit_status == 0
      assert evidence.nodes_reused == []

      {:ok, record} = ResultCache.latest("fmt")
      assert record.producer.validation_level == "LOCAL_VALIDATED"
      assert record.producer.context == "developer"
      assert record.result == :pass

      for ctx <- ~w(developer precommit prepush merge local-ci) do
        assert decisions(repo, context: ctx) == %{fmt: :hit, files: :hit, apps: :hit},
               "context #{ctx} must be served from a LOCAL_VALIDATED record"
      end

      for ctx <- ~w(ci gitlab-ci release) do
        assert decisions(repo, context: ctx) == %{fmt: :run, files: :run, apps: :run}
        {:ok, _, _, reuse} = Validation.plan_with_reuse(:fast, opts(repo, context: ctx))
        assert {:run, reason} = Reuse.decision(reuse, :fmt)
        assert reason =~ "below required"
      end
    end

    @tag :tmp_dir
    test "a CI PASS satisfies ci and below; an unknown context disables lookups",
         %{tmp_dir: tmp} do
      repo = repo!(tmp)
      {:ok, _} = Validation.run(:fast, opts(repo, context: "gitlab-ci"))
      {:ok, record} = ResultCache.latest("fmt")
      assert record.producer.validation_level == "CI_VALIDATED"

      assert decisions(repo, context: "ci") == %{fmt: :hit, files: :hit, apps: :hit}
      assert decisions(repo, context: "precommit") == %{fmt: :hit, files: :hit, apps: :hit}
      assert decisions(repo, context: "release") == %{fmt: :run, files: :run, apps: :run}

      {:ok, _, _, reuse} = Validation.plan_with_reuse(:fast, opts(repo, context: "mystery"))
      assert {:run, reason} = Reuse.decision(reuse, :fmt)
      assert reason =~ "unknown context"
    end

    test "the table covers every documented context" do
      assert Map.keys(Reuse.contexts()) |> Enum.sort() ==
               ~w(ci developer gitlab-ci local-ci merge precommit prepush release)

      assert Reuse.required_level("developer") == "LOCAL_UNVERIFIED"
      assert Reuse.required_level("merge") == "LOCAL_VALIDATED"
      assert Reuse.producer_level("precommit") == "LOCAL_VALIDATED"
      assert Reuse.producer_level("gitlab-ci") == "CI_VALIDATED"
    end
  end

  describe "never reused" do
    @tag :tmp_dir
    test "git-policy nodes run every time, even with a matching PASS on disk",
         %{tmp_dir: tmp} do
      repo = repo!(tmp)

      policy =
        fun_node(:commit_msg, :ok_probe, class: :git_policy, fingerprint_inputs: [:repository])

      nodes = [policy | fake_nodes()]
      run_opts = opts(repo, nodes: nodes, context: "precommit")

      {:ok, first} = Validation.run(:fast, run_opts)
      assert first.exit_status == 0
      assert ResultCache.latest("commit_msg") == :none, "git-policy results are never recorded"

      # Even a hand-planted PASS under the node's exact key is ignored.
      {:ok, _, _, reuse} = Validation.plan_with_reuse(:fast, run_opts)

      {:ok, _} =
        ResultCache.put(%{
          node: "commit_msg",
          node_impl_version: policy.impl_version,
          input_fingerprint: Map.fetch!(reuse.keys, :commit_msg),
          producer: %{context: "precommit", validation_level: "LOCAL_VALIDATED"},
          result: :pass
        })

      {:ok, _, _, reuse} = Validation.plan_with_reuse(:fast, run_opts)
      assert {:run, reason} = Reuse.decision(reuse, :commit_msg)
      assert reason =~ "git-policy"
      assert Reuse.hit_ids(reuse) |> Enum.sort() == [:apps, :files, :fmt]
    end

    @tag :tmp_dir
    test "a cached FAIL never hits and is reported with a reproduction command",
         %{tmp_dir: tmp} do
      repo = repo!(tmp)
      nodes = [fun_node(:fmt, :fail_probe) | tl(fake_nodes())]
      {:ok, evidence} = Validation.run(:fast, opts(repo, nodes: nodes, context: "precommit"))
      assert evidence.exit_status == 1
      {:ok, record} = ResultCache.latest("fmt")
      assert record.result == :fail

      {:ok, _, _, reuse} = Validation.plan_with_reuse(:fast, opts(repo, nodes: nodes))
      assert {:cached_failure, ^record, reason} = Reuse.decision(reuse, :fmt)
      assert reason =~ "CACHED FAILURE"
      assert reason =~ "mix dev.validate fast --only fmt --no-reuse"

      lines = Agent.start_link(fn -> [] end) |> elem(1)
      io = fn line -> Agent.update(lines, &[line | &1]) end
      {:ok, again} = Validation.run(:fast, opts(repo, nodes: nodes, io: io))
      assert again.nodes_reused == []
      assert Enum.any?(Agent.get(lines, & &1), &(&1 =~ "[RUN ] fmt — CACHED FAILURE"))
    end
  end

  describe "hit refusal" do
    @tag :tmp_dir
    test "an unstaged modification to a tracked file turns a HIT into a RUN", %{tmp_dir: tmp} do
      repo = repo!(tmp)
      stage!(repo, "apps/alpha/lib/a.ex", "defmodule A do\n  def x, do: 1\nend\n")
      {:ok, _} = Validation.run(:fast, opts(repo, context: "precommit"))
      assert decisions(repo, context: "precommit") == %{fmt: :hit, files: :hit, apps: :hit}

      # Unstaged edit of a tracked file: the index (and every key) is unchanged,
      # but format_check-like nodes would grade the working tree.
      File.write!(Path.join(repo, "docs/guide.md"), "# guide, edited but not staged\n")
      {:ok, _, _, reuse} = Validation.plan_with_reuse(:fast, opts(repo, context: "precommit"))
      assert {:run, reason} = Reuse.decision(reuse, :fmt)
      assert reason =~ "hit refused"
      assert reason =~ "docs/guide.md"
      assert {:run, _} = Reuse.decision(reuse, :files)
      assert {:run, _} = Reuse.decision(reuse, :apps)

      # Staging it changes the tree — a RUN for a different reason, and after
      # that run the next plan is all HITs again.
      GitFixture.git!(repo, ["add", "docs/guide.md"])
      {:ok, _, _, reuse} = Validation.plan_with_reuse(:fast, opts(repo, context: "precommit"))
      assert {:run, reason} = Reuse.decision(reuse, :fmt)
      assert reason =~ "source tree changed"
      assert {:run, reason} = Reuse.decision(reuse, :files)
      assert reason =~ "input file changed: docs/guide.md"

      {:ok, _} = Validation.run(:fast, opts(repo, context: "precommit"))
      assert decisions(repo, context: "precommit") == %{fmt: :hit, files: :hit, apps: :hit}
    end

    @tag :tmp_dir
    test "the same refusal applies in working mode, not just :staged", %{tmp_dir: tmp} do
      repo = repo!(tmp)
      base = GitFixture.git!(repo, ["rev-parse", "HEAD"])
      stage!(repo, "apps/alpha/lib/a.ex", "defmodule A do\n  def x, do: 1\nend\n")
      GitFixture.git!(repo, ["commit", "-q", "-m", "alpha"])

      base_opts = opts(repo, context: "precommit", mode: {:base, base})
      {:ok, _} = Validation.run(:fast, base_opts)

      {:ok, _, _, reuse} = Reuse.plan(:fast, base_opts)

      assert Map.new(reuse.decisions, fn {id, d} -> {id, elem(d, 0)} end) ==
               %{fmt: :hit, files: :hit, apps: :hit}

      # Unstaged edit of a tracked file, working mode. `fmt` reads
      # :source_tree, which folds `working_diff_hash/1` (repo-wide) into its
      # own key, so it self-protects: any dirty file, anywhere, is already a
      # cache miss for it via a *different* reason ("source tree changed").
      # `files` reads only :changed_files (no dirty_hash component at all —
      # see NodeFingerprint moduledoc) and is the exact node the refusal rule
      # exists for: its key does not move, so without the fix a stale HIT
      # would be served for a node that reads the (now dirty) working tree.
      File.write!(Path.join(repo, "docs/guide.md"), "# guide, edited but not staged\n")
      {:ok, _, _, reuse} = Reuse.plan(:fast, base_opts)
      assert {:run, reason} = Reuse.decision(reuse, :files)
      assert reason =~ "hit refused"
      assert reason =~ "docs/guide.md"
      assert reason =~ "describes HEAD"
    end
  end

  describe "no-op proof (§33)" do
    @tag :tmp_dir
    test "a second identical plan shows every node as HIT; with lookups disabled every node RUNs",
         %{tmp_dir: tmp} do
      repo = repo!(tmp)
      stage!(repo, "apps/alpha/lib/a.ex", "defmodule A do\n  def x, do: 1\nend\n")

      lines = Agent.start_link(fn -> [] end) |> elem(1)
      io = fn line -> Agent.update(lines, &[line | &1]) end

      {:ok, first} = Validation.run(:fast, opts(repo, io: io))
      assert first.exit_status == 0
      assert first.totals.passed == 3 and first.totals.reused == 0
      assert is_binary(first.tree_sha) and is_binary(first.head_sha)
      assert first.fingerprint_key =~ ~r/^[a-f0-9]{64}$/

      {:ok, second} = Validation.run(:fast, opts(repo, io: io))
      assert second.exit_status == 0
      assert second.totals == %{first.totals | passed: 0, reused: 3}
      assert Enum.sort(second.nodes_reused) == [:apps, :files, :fmt]
      assert Enum.all?(second.results, &(&1.status == :reused and is_binary(&1.fingerprint_key)))
      assert second.tree_sha == first.tree_sha

      printed = Agent.get(lines, & &1)
      assert Enum.count(printed, &String.starts_with?(&1, "[HIT ] ")) == 3

      assert Enum.any?(
               printed,
               &(&1 =~ ~r/^\[HIT \] fmt — cached PASS \(LOCAL_VALIDATED, developer/)
             )

      # Mutation: the same plan with lookups disabled must be all RUN.
      {:ok, _, _, disabled} = Validation.plan_with_reuse(:fast, opts(repo, reuse: false))
      assert Reuse.hit_ids(disabled) == []
      assert {:run, "reuse disabled (--no-reuse)"} = Reuse.decision(disabled, :fmt)

      {:ok, third} = Validation.run(:fast, opts(repo, reuse: false))
      assert third.totals.reused == 0 and third.totals.passed == 3
    end
  end

  describe "miss explanation" do
    @tag :tmp_dir
    test "names the changed input component, file or app", %{tmp_dir: tmp} do
      repo = repo!(tmp)
      stage!(repo, "apps/alpha/lib/a.ex", "defmodule A do\n  def x, do: 1\nend\n")
      {:ok, _} = Validation.run(:fast, opts(repo, []))

      stage!(repo, "apps/alpha/lib/a.ex", "defmodule A do\n  def x, do: 2\nend\n")
      {:ok, _, _, reuse} = Validation.plan_with_reuse(:fast, opts(repo, []))
      assert {:run, "input file changed: apps/alpha/lib/a.ex"} = Reuse.decision(reuse, :files)
      assert {:run, "affected app changed: alpha"} = Reuse.decision(reuse, :apps)
      assert {:run, "source tree changed"} = Reuse.decision(reuse, :fmt)

      bumped = Enum.map(fake_nodes(), &%{&1 | impl_version: "9"})
      {:ok, _, _, reuse} = Validation.plan_with_reuse(:fast, opts(repo, nodes: bumped))
      assert {:run, reason} = Reuse.decision(reuse, :fmt)
      assert reason =~ "impl_version 1 → 9"

      {:ok, _, _, reuse} =
        Validation.plan_with_reuse(:fast, opts(repo, nodes: [fun_node(:fresh, :ok_probe)]))

      assert {:run, "no prior result for this node"} = Reuse.decision(reuse, :fresh)
    end
  end

  describe "merge tree (§32)" do
    @tag :tmp_dir
    test "merge_tree/2 delegates to git merge-tree and differs from the branch tree",
         %{tmp_dir: tmp} do
      repo = repo!(tmp)
      GitFixture.git!(repo, ["checkout", "-q", "-b", "feature"])
      stage!(repo, "apps/alpha/lib/a.ex", "defmodule A do\n  def f, do: :f\nend\n")
      GitFixture.git!(repo, ["commit", "-q", "-m", "feature"])
      GitFixture.git!(repo, ["checkout", "-q", "main"])
      stage!(repo, "docs/guide.md", "# main\n")
      GitFixture.git!(repo, ["commit", "-q", "-m", "main"])
      GitFixture.git!(repo, ["checkout", "-q", "feature"])

      {:ok, merge} = Reuse.merge_tree(repo, "main")
      head_tree = GitFixture.git!(repo, ["rev-parse", "HEAD^{tree}"])
      refute merge == head_tree

      merge_node =
        fun_node(:merge_result, :ok_probe, fingerprint_inputs: [:merge_tree, :base_sha])

      {:ok, _, scope, reuse} =
        Validation.plan_with_reuse(
          :fast,
          opts(repo, nodes: [merge_node], mode: {:merge, "main"}, context: "prepush")
        )

      assert scope.changed_files == ["apps/alpha/lib/a.ex"]
      assert reuse.ctx.merge_tree == merge
      merge_key = Map.fetch!(reuse.keys, :merge_result)

      {:ok, _, _, branch} =
        Validation.plan_with_reuse(
          :fast,
          opts(repo, nodes: [merge_node], mode: {:base, "main"}, context: "prepush")
        )

      refute Map.fetch!(branch.keys, :merge_result) == merge_key

      # Evidence carries the merge tree at the top level.
      {:ok, evidence} =
        Validation.run(
          :fast,
          opts(repo, nodes: [merge_node], mode: {:merge, "main"}, context: "prepush")
        )

      assert evidence.merge_tree_sha == merge
    end
  end
end
