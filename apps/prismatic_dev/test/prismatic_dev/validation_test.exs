defmodule Prismatic.Dev.ValidationTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Validation

  doctest Validation

  describe "parse_profile/1" do
    test "accepts the four canonical profiles" do
      assert Validation.parse_profile("fast") == {:ok, :fast}
      assert Validation.parse_profile("standard") == {:ok, :standard}
      assert Validation.parse_profile("merge") == {:ok, :merge}
      assert Validation.parse_profile("full") == {:ok, :full}
    end

    test "rejects unknown names with a usage hint" do
      assert {:error, message} = Validation.parse_profile("quick")
      assert message =~ "expected fast|standard|merge|full"
    end
  end

  describe "plan/2" do
    @tag :tmp_dir
    test "returns deterministic entries and scope for explicit change sets", %{tmp_dir: tmp} do
      opts = [repo_root: tmp, changed_files: ["docs/a.md"]]
      {:ok, first, scope} = Validation.plan(:fast, opts)
      {:ok, second, _scope} = Validation.plan(:fast, opts)

      assert Enum.map(first, fn {n, d, _} -> {n.id, d} end) ==
               Enum.map(second, fn {n, d, _} -> {n.id, d} end)

      assert scope.changed_files == ["docs/a.md"]
    end

    test "rejects unknown profiles" do
      assert {:error, message} = Validation.plan(:quick, repo_root: ".", changed_files: [])
      assert message =~ "unknown profile"
    end
  end

  describe "run/2" do
    @tag :tmp_dir
    test "executes a fully-skipped plan hermetically and reports evidence", %{tmp_dir: tmp} do
      # `only:` with an id outside the fast profile skips every node — the run
      # exercises plan → execute → evidence without spawning any subprocess.
      {:ok, evidence} =
        Validation.run(:fast,
          repo_root: tmp,
          changed_files: [],
          only: [:merge_result],
          io: fn _ -> :ok end,
          write_evidence: false
        )

      assert evidence.exit_status == 0
      assert evidence.totals.skipped == length(evidence.results)
      assert evidence.profile == :fast
      refute Map.has_key?(evidence, :evidence_path)
    end
  end
end
