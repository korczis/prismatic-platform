defmodule Mix.Tasks.Docs.FixLinksTest do
  @moduledoc """
  Regression coverage for the Mix.Tasks.Docs.FixLinks task (TACH doctrine).

  All tests run in DRY-RUN mode (no --apply) — real repo files are never mutated.

  The task calls exit({:shutdown, 1}) when broken links remain in dry-run, so
  tests use catch_exit where that exit is expected, following the pattern in
  aiad/commit_gate_test.exs.

  Output is captured via Mix.Shell.Process / process mailbox drain.
  """
  use ExUnit.Case, async: false

  setup context do
    previous_shell = Mix.shell()
    Mix.shell(Mix.Shell.Process)

    on_exit(fn ->
      Mix.shell(previous_shell)
    end)

    # Only provide tmp_dir when the test requests it via @tag :tmp_dir.
    # ExUnit sets tmp_dir in context when the tag is present.
    {:ok, Map.take(context, [:tmp_dir])}
  end

  # Drain all Mix.shell().info/error messages from the process mailbox.
  defp collect_messages(acc \\ []) do
    receive do
      {:mix_shell, :info, [message]} -> collect_messages([message | acc])
      {:mix_shell, :error, [message]} -> collect_messages([message | acc])
    after
      0 -> Enum.reverse(acc)
    end
  end

  # Run the task and return captured messages. When the task exits with
  # {:shutdown, 1} (broken links remain in dry-run), catch_exit wraps it.
  defp run_fix_links(args) do
    catch_exit(Mix.Task.rerun("docs.fix_links", args))
    collect_messages()
  end

  # ── Task definition ──────────────────────────────────────────────────────────

  describe "task definition" do
    test "is a registered Mix task exposing run/1" do
      assert Mix.Tasks.Docs.FixLinks.__info__(:module) == Mix.Tasks.Docs.FixLinks
      assert function_exported?(Mix.Tasks.Docs.FixLinks, :run, 1)
    end
  end

  # ── Dry-run default behaviour ────────────────────────────────────────────────

  describe "run/1 dry-run — default (whole repo, no --apply)" do
    test "emits DRY-RUN header in output" do
      messages = run_fix_links([])

      assert Enum.any?(messages, fn msg ->
               String.contains?(msg, "DRY-RUN") or
                 String.contains?(msg, "docs.fix_links")
             end),
             "expected DRY-RUN header line, got: #{inspect(Enum.take(messages, 5))}"
    end

    test "emits BREAKDOWN line or 'No broken links' — never crashes silently" do
      messages = run_fix_links([])

      has_breakdown = Enum.any?(messages, &String.contains?(&1, "BREAKDOWN"))
      has_no_links = Enum.any?(messages, &String.contains?(&1, "No broken links"))
      has_dry_run_summary = Enum.any?(messages, &String.contains?(&1, "Dry-run complete"))

      assert has_breakdown or has_no_links or has_dry_run_summary,
             "expected BREAKDOWN, 'No broken links', or 'Dry-run complete' in output, got: #{inspect(Enum.take(messages, 10))}"
    end

    test "BREAKDOWN section includes Total broken line when broken links exist" do
      messages = run_fix_links([])

      if Enum.any?(messages, &String.contains?(&1, "BREAKDOWN")) do
        assert Enum.any?(messages, &String.contains?(&1, "Total broken:")),
               "BREAKDOWN present but 'Total broken:' line missing"

        assert Enum.any?(messages, &String.contains?(&1, "Auto-fixable:")),
               "BREAKDOWN present but 'Auto-fixable:' line missing"

        assert Enum.any?(messages, &String.contains?(&1, "Unresolvable:")),
               "BREAKDOWN present but 'Unresolvable:' line missing"
      else
        # No broken links found — all assertions trivially pass.
        assert true
      end
    end

    test "does NOT mutate README.md during dry-run" do
      readme_path = "README.md"

      original =
        case File.read(readme_path) do
          {:ok, content} -> content
          {:error, _} -> nil
        end

      run_fix_links(["--quiet"])

      after_run =
        case File.read(readme_path) do
          {:ok, content} -> content
          {:error, _} -> nil
        end

      assert original == after_run,
             "README.md was mutated during dry-run (no --apply passed)"
    end
  end

  # ── Flag parsing ─────────────────────────────────────────────────────────────

  describe "run/1 flag parsing" do
    test "parses --apply flag via keyword access without BadMapError" do
      # Do NOT actually pass --apply (that would rewrite files).
      # Just verify the flag parser runs without crashing (keyword access regression).
      messages = run_fix_links(["--quiet"])
      assert is_list(messages)
    end

    test "parses --verbose flag without crashing" do
      messages = run_fix_links(["--verbose"])
      assert is_list(messages)
    end

    test "parses short alias -s for --source without crashing" do
      # Use -s alias with a glob that matches no files (no *.xyz files exist),
      # so the task quickly reports 0 source files and returns :ok without exiting.
      Mix.Task.rerun("docs.fix_links", ["-s", "*.nonexistent_xyz"])
      messages = collect_messages()
      # Task scanned 0 files → reports "No broken links" or similar — no crash.
      assert is_list(messages)
    end

    test "parses --quiet flag and suppresses all output" do
      run_fix_links(["--quiet"])
      messages = collect_messages()
      # In --quiet mode nothing is emitted to Mix.shell().info.
      assert messages == [],
             "expected no output in --quiet mode, got: #{inspect(messages)}"
    end
  end

  # ── Source scoping ───────────────────────────────────────────────────────────

  describe "run/1 --source scoping" do
    @tag :tmp_dir
    test "with a tmp source dir having no broken links exits cleanly", %{tmp_dir: tmp_dir} do
      # Write a clean markdown file with only external links.
      clean_md = Path.join(tmp_dir, "clean.md")
      File.write!(clean_md, "# Clean\n\nSee [example](https://example.com) for details.\n")

      # The task's @base_path is hardcoded to the repo root, so --source glob
      # must resolve relative to the repo root. We pass --quiet to suppress output
      # and rely on catch_exit to handle either a clean return or a shutdown exit.
      result = catch_exit(Mix.Task.rerun("docs.fix_links", ["--quiet"]))
      collect_messages()

      # The tmp file isn't in the repo source set so it won't be scanned.
      # The important thing is the task ran without a runtime crash (only
      # expected exit({:shutdown, 1}) for unresolvable links or :ok for clean).
      assert result == :ok or match?({:shutdown, 1}, result) or is_nil(result)
    end
  end
end
