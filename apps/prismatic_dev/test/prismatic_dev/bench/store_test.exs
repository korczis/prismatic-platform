defmodule Prismatic.Dev.Bench.StoreTest do
  use ExUnit.Case, async: true

  alias Prismatic.Dev.Bench.Record
  alias Prismatic.Dev.Bench.Store

  doctest Store

  defp fake_cmd(_, _), do: {"", 127}

  defp record(scenario, duration, pass?) do
    Record.new(%{
      scenario: scenario,
      repo_sha: "abc",
      duration_ms: duration,
      assertion: %{pass: pass?, message: if(pass?, do: "ok", else: "nope")},
      cmd: &fake_cmd/2
    })
  end

  describe "write/3 and read_all/1" do
    @tag :tmp_dir
    test "writes under <repo>/tmp/bench and reads back", %{tmp_dir: tmp} do
      record = record("C", 42, true)

      assert {:ok, path} = Store.write(record, tmp)
      assert Path.dirname(path) == Path.join([tmp, "tmp", "bench"])
      assert Path.basename(path) == Store.file_name(record)
      assert String.ends_with?(path, "-C.json")
      refute Path.basename(path) =~ ":"

      File.write!(Path.join([tmp, "tmp", "bench", "garbage.json"]), "{")

      {records, skipped} = tmp |> Store.dir() |> Store.read_all()
      assert [%{"scenario" => "C", "duration_ms" => 42}] = records
      assert [skipped_path] = skipped
      assert String.ends_with?(skipped_path, "garbage.json")
    end

    @tag :tmp_dir
    test "honours a directory override", %{tmp_dir: tmp} do
      other = Path.join(tmp, "elsewhere")
      assert {:ok, path} = Store.write(record("B", 1, true), tmp, dir: other)
      assert Path.dirname(path) == other
    end

    test "reports an unwritable directory" do
      assert {:error, message} = Store.write(record("B", 1, true), "/dev/null/not-a-dir")
      assert message =~ "cannot create"
    end
  end

  describe "summarize/1" do
    test "aggregates structs per scenario with nearest-rank percentiles" do
      records = [
        record("C", 30, true),
        record("C", 10, true),
        record("C", 20, false),
        record("B", 5, true)
      ]

      assert Store.summarize(records) == [
               %{scenario: "B", median: 5, p95: 5, n: 1, pass: 1},
               %{scenario: "C", median: 20, p95: 30, n: 3, pass: 2}
             ]
    end

    test "format_table renders one row per scenario" do
      table = Store.format_table([%{scenario: "C", median: 20, p95: 30, n: 3, pass: 2}])
      assert table =~ "scenario  median_ms  p95_ms  n  pass"
      assert table =~ ~r/^C\s+20\s+30\s+3\s+2$/m
    end

    test "empty input yields no rows" do
      assert Store.summarize([]) == []
      assert Store.format_table([]) =~ "scenario"
    end
  end
end
