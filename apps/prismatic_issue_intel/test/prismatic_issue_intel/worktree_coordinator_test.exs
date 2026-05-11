defmodule PrismaticIssueIntel.WorktreeCoordinatorTest do
  use ExUnit.Case, async: true

  alias PrismaticIssueIntel.Issue.Coordination
  alias PrismaticIssueIntel.WorktreeCoordinator

  setup do
    state_dir =
      Path.join(
        System.tmp_dir!(),
        "wt_coord_test_#{:erlang.unique_integer([:positive])}"
      )

    File.mkdir_p!(state_dir)
    on_exit(fn -> File.rm_rf!(state_dir) end)
    {:ok, state_dir: state_dir}
  end

  describe "analyze/2 with no active worktrees" do
    test "returns Coordination with empty overlap and risk 0", %{state_dir: dir} do
      modules = [%{module: "MyApp.Foo", file: "apps/my_app/lib/foo.ex", confidence: :high}]

      result = WorktreeCoordinator.analyze(modules, wt_state_dir: dir)

      assert %Coordination{} = result
      assert result.overlapping_worktrees == []
      assert result.wt_risk_score == 0
      assert result.recommended_isolation == :none
    end
  end

  describe "analyze/2 with overlapping worktrees" do
    test "detects overlap when other worktree claims same path", %{state_dir: dir} do
      File.write!(
        Path.join(dir, "other-wt.json"),
        Jason.encode!(%{
          id: "claude-other-task",
          claimed_paths: ["apps/my_app/lib"]
        })
      )

      modules = [%{module: "MyApp.Foo", file: "apps/my_app/lib/foo.ex", confidence: :high}]
      result = WorktreeCoordinator.analyze(modules, wt_state_dir: dir)

      assert "claude-other-task" in result.overlapping_worktrees
      assert result.wt_risk_score >= 25
      assert result.recommended_isolation in [:relaxed, :strict]
    end

    test "excludes self when current_wt_id matches", %{state_dir: dir} do
      File.write!(
        Path.join(dir, "self.json"),
        Jason.encode!(%{
          id: "claude-self",
          claimed_paths: ["apps/my_app/lib"]
        })
      )

      modules = [%{module: "MyApp.Foo", file: "apps/my_app/lib/foo.ex", confidence: :high}]

      result =
        WorktreeCoordinator.analyze(modules,
          wt_state_dir: dir,
          current_wt_id: "claude-self"
        )

      assert result.overlapping_worktrees == []
      assert result.wt_risk_score == 0
    end
  end

  describe "high_conflict_files detection" do
    test "flags router.ex as high-conflict" do
      modules = [
        %{module: "MyAppWeb.Router", file: "apps/my_app/lib/router.ex", confidence: :high}
      ]

      result = WorktreeCoordinator.analyze(modules, wt_state_dir: "/nonexistent")

      assert Enum.any?(result.high_conflict_files, &String.contains?(&1, "router.ex"))
      assert result.wt_risk_score >= 15
    end

    test "no high-conflict for ordinary modules" do
      modules = [%{module: "MyApp.Foo", file: "apps/my_app/lib/foo.ex", confidence: :high}]
      result = WorktreeCoordinator.analyze(modules, wt_state_dir: "/nonexistent")

      assert result.high_conflict_files == []
    end
  end

  describe "read_active_worktrees/1" do
    test "skips malformed JSON files (operational tolerance)", %{state_dir: dir} do
      File.write!(Path.join(dir, "good.json"), Jason.encode!(%{id: "good", claimed_paths: []}))
      File.write!(Path.join(dir, "bad.json"), "{ this is not valid")

      records = WorktreeCoordinator.read_active_worktrees(dir)

      assert length(records) == 1
      assert hd(records).id == "good"
    end

    test "returns empty list when dir doesn't exist" do
      records = WorktreeCoordinator.read_active_worktrees("/totally/nonexistent/path")
      assert records == []
    end
  end
end
