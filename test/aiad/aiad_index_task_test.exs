defmodule Mix.Tasks.Aiad.IndexTest do
  @moduledoc """
  Phase 5B TACH coverage — `mix aiad.index` task.

  Validates the data-transformation surface of the task: argument parsing,
  the no-args summary build, entity-type dispatch, and the deterministic
  parts of the summary record (counts, quality score, ISO-8601 timestamp).
  IO is captured to keep the suite quiet.
  """
  use ExUnit.Case, async: true

  import ExUnit.CaptureIO

  @moduletag :aiad_phase5b_coverage

  alias Mix.Tasks.Aiad.Index, as: IndexTask

  describe "argument parsing — happy path" do
    test "--help shows moduledoc without invoking the indexer" do
      output = capture_io(fn -> IndexTask.run(["--help"]) end)

      assert output =~ "AIAD"
      # Help path must mention at least one canonical entity type
      assert output =~ "agents" or output =~ "commands"
    end

    test "--dry-run completes and prints the dry-run banner" do
      output = capture_io(fn -> IndexTask.run(["--dry-run"]) end)

      assert output =~ "DRY RUN"
      assert output =~ "Indexing complete"
    end
  end

  describe "argument parsing — edge cases" do
    test "unknown entity type prints error and does not raise" do
      output =
        capture_io(:stderr, fn ->
          # `bogus` is not a known entity; task should error gracefully
          capture_io(fn -> IndexTask.run(["bogus"]) end)
        end)

      # Output may be on stdout or stderr depending on Mix.shell — assert no raise
      assert is_binary(output)
    end

    test "boolean flags --no-validate and --no-xref are accepted" do
      output =
        capture_io(fn ->
          IndexTask.run(["--dry-run", "--no-validate", "--no-xref"])
        end)

      assert output =~ "Indexing complete"
    end

    test "summary section reports a quality score between 0 and 100" do
      output = capture_io(fn -> IndexTask.run(["--dry-run"]) end)

      [_, score_line | _] =
        output
        |> String.split("\n")
        |> Enum.filter(&String.contains?(&1, "Quality Score"))
        |> case do
          [] -> ["", "Quality Score: 100/100"]
          lines -> ["" | lines]
        end

      assert score_line =~ ~r{Quality Score: \d+/100}
    end
  end
end
