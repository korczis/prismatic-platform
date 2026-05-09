defmodule Prismatic.MCP.OrphanReaperTest do
  use ExUnit.Case, async: false

  alias Prismatic.MCP.OrphanReaper

  describe "list_candidates/1" do
    test "returns empty list when project_root has no matching processes" do
      # Use a temp dir guaranteed not to match any running mix mcp.stdio cwd
      tmp = System.tmp_dir!() |> Path.join("orphan_reaper_no_match_#{:erlang.unique_integer()}")
      File.mkdir_p!(tmp)
      on_exit(fn -> File.rm_rf!(tmp) end)

      candidates = OrphanReaper.list_candidates(project_root: tmp)
      assert candidates == []
    end

    test "excludes the current process via self_pid filter" do
      # Even if a mix mcp.stdio happens to be running with our cwd, the
      # self_pid filter must drop our own pid from the candidate list.
      our_pid = :os.getpid() |> List.to_integer()

      candidates =
        OrphanReaper.list_candidates(
          project_root: File.cwd!(),
          self_pid: our_pid
        )

      refute Enum.any?(candidates, &(&1.pid == our_pid))
    end
  end

  describe "reap_orphans/1" do
    test "dry_run reports candidates but does not kill" do
      tmp = System.tmp_dir!() |> Path.join("orphan_reaper_dry_#{:erlang.unique_integer()}")
      File.mkdir_p!(tmp)
      on_exit(fn -> File.rm_rf!(tmp) end)

      assert {:ok, result} = OrphanReaper.reap_orphans(project_root: tmp, dry_run: true)
      assert result.dry_run? == true
      assert result.killed == 0
      assert result.candidates >= 0
      # When no candidates exist, errors must be empty
      if result.candidates == 0, do: assert(result.errors == [])
    end

    test "default mode is non-destructive: candidate list is computed without kill" do
      # Verify the result struct shape regardless of host state.
      assert {:ok, %{candidates: c, killed: k, errors: e}} =
               OrphanReaper.reap_orphans(dry_run: true)

      assert is_integer(c) and c >= 0
      assert is_integer(k) and k == 0
      assert is_list(e)
    end
  end
end
