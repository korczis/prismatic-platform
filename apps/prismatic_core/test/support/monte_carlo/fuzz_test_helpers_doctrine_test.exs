defmodule PrismaticCore.MonteCarlo.FuzzTestHelpersDoctrineTest do
  @moduledoc """
  Regression test for a bug found while auditing tranche-3 ZERO doctrine
  remediation: `# ZERO:BARE_RESCUE_OK` markers were added to every bare
  `rescue` in fuzz_test_helpers.ex, but most were placed more than 3 lines
  above their `rescue` keyword - outside `scripts/validate-zero-bare-rescue.sh`'s
  scoped exemption window (rescue_line - 3 .. rescue_line + 3) - so the file
  still counted as 9 violations in a fresh ratchet scan despite every clause
  having an annotation.

  This replicates that script's exact awk detection/exemption algorithm in
  Elixir and asserts the real fixture file now reports zero bare rescues,
  so a future edit that re-drifts a marker out of the window fails CI here
  instead of silently reappearing in the next full-tree scan.
  """

  use ExUnit.Case, async: true

  @fixture_path Path.join([__DIR__, "fuzz_test_helpers.ex"])

  test "every rescue clause in fuzz_test_helpers.ex is typed or has an in-window ZERO:BARE_RESCUE_OK marker" do
    assert count_bare_rescues(@fixture_path) == 0
  end

  test "the marker-window checker itself detects an out-of-window marker (sanity check)" do
    source = """
    defp example(x) do
      x
      # ZERO:BARE_RESCUE_OK - marker placed too far above rescue to count
      #
      #
      #
    rescue
      e -> {:error, e}
    end
    """

    tmp_path = Path.join(System.tmp_dir!(), "zero_marker_window_sanity_#{System.unique_integer([:positive])}.ex")
    File.write!(tmp_path, source)

    try do
      assert count_bare_rescues(tmp_path) == 1
    after
      File.rm(tmp_path)
    end
  end

  defp count_bare_rescues(path) do
    lines =
      path
      |> File.read!()
      |> String.split("\n")
      |> Enum.with_index(1)
      |> Map.new(fn {line, idx} -> {idx, line} end)

    total_lines = map_size(lines)

    {bare_count, _} =
      Enum.reduce(1..total_lines, {0, nil}, fn line_num, {bare_count, rescue_line} ->
        line = Map.fetch!(lines, line_num)

        cond do
          rescue_line == nil and line =~ ~r/rescue\s*$/ ->
            {bare_count, line_num}

          rescue_line != nil and String.trim(line) == "" ->
            {bare_count, nil}

          rescue_line != nil and line =~ ~r/^\s*#/ ->
            {bare_count, rescue_line}

          rescue_line != nil and line =~ ~r/^\s+[a-z_][a-z_0-9]*\s+in\s+/ ->
            {bare_count, nil}

          rescue_line != nil and line =~ ~r/^\s+(_|[a-z][a-z_0-9]*)\s*->/ ->
            exempt? =
              Enum.any?((rescue_line - 3)..(rescue_line + 3), fn i ->
                case Map.get(lines, i) do
                  nil -> false
                  candidate -> candidate =~ "ZERO:RESCUE_OK" or candidate =~ "ZERO:BARE_RESCUE_OK"
                end
              end)

            {if(exempt?, do: bare_count, else: bare_count + 1), nil}

          true ->
            {bare_count, rescue_line}
        end
      end)

    bare_count
  end
end
