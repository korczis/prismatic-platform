defmodule Mix.Tasks.Mcp.CleanupOrphansTest do
  use ExUnit.Case, async: false

  import ExUnit.CaptureIO

  describe "run/1" do
    test "default invocation is dry-run (no kill)" do
      tmp = System.tmp_dir!() |> Path.join("cleanup_orphans_default_#{:erlang.unique_integer()}")
      File.mkdir_p!(tmp)
      on_exit(fn -> File.rm_rf!(tmp) end)

      output =
        capture_io(fn ->
          Mix.Tasks.Mcp.CleanupOrphans.run(["--project-root", tmp])
        end)

      assert output =~ "DRY-RUN"
    end

    test "--dry-run flag produces dry-run banner" do
      tmp = System.tmp_dir!() |> Path.join("cleanup_orphans_dryrun_#{:erlang.unique_integer()}")
      File.mkdir_p!(tmp)
      on_exit(fn -> File.rm_rf!(tmp) end)

      output =
        capture_io(fn ->
          Mix.Tasks.Mcp.CleanupOrphans.run(["--dry-run", "--project-root", tmp])
        end)

      assert output =~ "DRY-RUN"
    end

    test "--kill flag flips to LIVE mode but only for matching repo" do
      # Use a tmp dir that has no matching processes — so LIVE mode is harmless.
      tmp = System.tmp_dir!() |> Path.join("cleanup_orphans_live_#{:erlang.unique_integer()}")
      File.mkdir_p!(tmp)
      on_exit(fn -> File.rm_rf!(tmp) end)

      output =
        capture_io(fn ->
          Mix.Tasks.Mcp.CleanupOrphans.run(["--kill", "--project-root", tmp])
        end)

      assert output =~ "LIVE"
      # Empty candidate set means clean success message
      assert output =~ "No orphan" or output =~ "Killed: 0"
    end

    test "--json flag emits JSON-encoded result" do
      tmp = System.tmp_dir!() |> Path.join("cleanup_orphans_json_#{:erlang.unique_integer()}")
      File.mkdir_p!(tmp)
      on_exit(fn -> File.rm_rf!(tmp) end)

      output =
        capture_io(fn ->
          Mix.Tasks.Mcp.CleanupOrphans.run(["--json", "--project-root", tmp])
        end)

      # Verify JSON parses and has expected keys
      json_block =
        output
        |> String.split("\n")
        |> Enum.drop_while(&(not String.starts_with?(&1, "{")))
        |> Enum.join("\n")

      assert {:ok, decoded} = Jason.decode(json_block)
      assert Map.has_key?(decoded, "candidates")
      assert Map.has_key?(decoded, "killed")
    end
  end
end
