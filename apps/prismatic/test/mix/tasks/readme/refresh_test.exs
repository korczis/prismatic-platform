defmodule Mix.Tasks.Readme.RefreshTest do
  @moduledoc """
  Regression coverage for the Mix.Tasks.Readme.Refresh task (TACH doctrine).

  All tests run in DRY-RUN mode (no --apply), so no README files are mutated.
  Output is captured via Mix.Shell.Process and drained from the process mailbox,
  mirroring the pattern established in nmnd_test.exs.

  The task resolves app directories relative to cwd ("apps/<name>"), so each
  test that exercises `--app` must run from the umbrella root. We derive the
  umbrella root from Mix.Project.config()[:build_path] ("../../_build"), which
  is reliable regardless of the ExUnit process cwd.
  """
  use ExUnit.Case, async: false

  # Derive the umbrella root deterministically from the build_path config entry.
  # build_path = "../../_build" (relative to apps/prismatic); expanding it and
  # taking the parent gives the umbrella root.
  defp umbrella_root do
    Path.dirname(Path.expand(Mix.Project.config()[:build_path]))
  end

  setup do
    previous_shell = Mix.shell()
    Mix.shell(Mix.Shell.Process)
    original_cwd = File.cwd!()

    on_exit(fn ->
      Mix.shell(previous_shell)
      # Restore cwd in case any test changed it.
      File.cd!(original_cwd)
    end)

    :ok
  end

  # Drain every {:mix_shell, :info, [msg]} the task emitted into a flat list.
  defp run_refresh(args) do
    Mix.Task.rerun("readme.refresh", args)
    collect_messages([])
  end

  defp collect_messages(acc) do
    receive do
      {:mix_shell, :info, [message]} -> collect_messages([message | acc])
      {:mix_shell, :error, [_message]} -> collect_messages(acc)
    after
      0 -> Enum.reverse(acc)
    end
  end

  # ── Task definition ──────────────────────────────────────────────────────────

  describe "task definition" do
    test "is a registered Mix task exposing run/1" do
      assert Mix.Tasks.Readme.Refresh.__info__(:module) == Mix.Tasks.Readme.Refresh
      assert function_exported?(Mix.Tasks.Readme.Refresh, :run, 1)
    end
  end

  # ── Dry-run mode (default) ───────────────────────────────────────────────────

  describe "run/1 dry-run (default — no --apply)" do
    test "reports DRY-RUN header without crashing" do
      File.cd!(umbrella_root())
      messages = run_refresh(["--app", "prismatic_tooling"])

      assert Enum.any?(messages, &String.contains?(&1, "DRY-RUN")),
             "expected DRY-RUN header in output, got: #{inspect(messages)}"
    end

    test "prints a Summary section" do
      File.cd!(umbrella_root())
      messages = run_refresh(["--app", "prismatic_tooling"])

      assert Enum.any?(messages, &String.contains?(&1, "Summary")),
             "expected Summary in output, got: #{inspect(messages)}"
    end

    test "summary line contains expected status counters" do
      File.cd!(umbrella_root())
      messages = run_refresh(["--app", "prismatic_tooling"])

      summary_line =
        Enum.find(messages, fn msg ->
          String.contains?(msg, "Would update") or
            String.contains?(msg, "Up-to-date") or
            String.contains?(msg, "Skipped")
        end)

      assert summary_line,
             "expected summary line with Would update/Up-to-date/Skipped, got: #{inspect(messages)}"
    end

    test "does NOT write README.md (dry-run leaves file unchanged)" do
      root = umbrella_root()
      File.cd!(root)
      readme_path = Path.join(root, "apps/prismatic_tooling/README.md")

      original_content =
        case File.read(readme_path) do
          {:ok, content} -> content
          {:error, _} -> nil
        end

      _messages = run_refresh(["--app", "prismatic_tooling"])

      after_content =
        case File.read(readme_path) do
          {:ok, content} -> content
          {:error, _} -> nil
        end

      assert original_content == after_content,
             "README.md was mutated during dry-run (no --apply)"
    end

    test "emits the app name in the table row" do
      File.cd!(umbrella_root())
      messages = run_refresh(["--app", "prismatic_tooling"])

      assert Enum.any?(messages, &String.contains?(&1, "prismatic_tooling")),
             "expected prismatic_tooling in output table, got: #{inspect(messages)}"
    end
  end

  # ── Flag parsing ─────────────────────────────────────────────────────────────

  describe "run/1 flag parsing" do
    test "parses --app alias -a without raising BadMapError" do
      # Keyword-access regression: opts[:app] must work (not Map.get).
      File.cd!(umbrella_root())
      messages = run_refresh(["-a", "prismatic_tooling"])

      assert Enum.any?(messages, &String.contains?(&1, "DRY-RUN")),
             "expected DRY-RUN header using short -a alias, got: #{inspect(messages)}"
    end

    test "raises Mix error for nonexistent app" do
      File.cd!(umbrella_root())

      assert_raise Mix.Error, fn ->
        Mix.Task.rerun("readme.refresh", ["--app", "nonexistent_app_xyz_12345"])
      end
    end
  end
end
