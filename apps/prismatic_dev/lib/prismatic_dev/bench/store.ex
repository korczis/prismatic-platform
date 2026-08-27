defmodule Prismatic.Dev.Bench.Store do
  @moduledoc """
  Persistence and summary of benchmark records.

  Records are written to `<repo_root>/tmp/bench/<iso-ts>-<scenario>.json`
  (`tmp/` is gitignored at the repository root; never tracked). `read_all/1`
  loads every record of a directory and `summarize/1` reduces records to the
  BEFORE/AFTER comparison rows — one per scenario with `median`, `p95`
  (nearest-rank) of `duration_ms` and the sample count `n`.
  """

  alias Prismatic.Dev.Bench.Record

  @typedoc "One comparison-table row."
  @type row :: %{
          scenario: String.t(),
          median: non_neg_integer(),
          p95: non_neg_integer(),
          n: pos_integer(),
          pass: non_neg_integer()
        }

  @doc "Default record directory for a repo root."
  @spec dir(String.t()) :: String.t()
  def dir(repo_root), do: Path.join([repo_root, "tmp", "bench"])

  @doc """
  File name for a record: `<started_at with ':' and '.' replaced>-<scenario>.json`.

  ## Examples

      iex> Prismatic.Dev.Bench.Store.file_name(%{started_at: "2026-08-20T18:00:00Z", scenario: "C"})
      "2026-08-20T18-00-00Z-C.json"
  """
  @spec file_name(%{started_at: String.t(), scenario: String.t()}) :: String.t()
  def file_name(%{started_at: started_at, scenario: scenario}) do
    stamp = String.replace(started_at, ~r/[:.]/, "-")
    "#{stamp}-#{scenario}.json"
  end

  @doc """
  Write a record under `dir` (default: `dir(repo_root)`). Returns the path.
  """
  @spec write(Record.t(), String.t(), keyword()) :: {:ok, String.t()} | {:error, String.t()}
  def write(%Record{} = record, repo_root, opts \\ []) do
    target_dir = Keyword.get(opts, :dir, dir(repo_root))
    path = Path.join(target_dir, file_name(record))

    with :ok <- mkdir(target_dir),
         :ok <- File.write(path, Record.encode(record)) |> wrap("cannot write #{path}") do
      {:ok, path}
    end
  end

  @doc """
  Decode every `*.json` record in `dir`; undecodable files are skipped and
  reported in the second element.
  """
  @spec read_all(String.t()) :: {[map()], [String.t()]}
  def read_all(dir) do
    dir
    |> Path.join("*.json")
    |> Path.wildcard()
    |> Enum.sort()
    |> Enum.reduce({[], []}, fn path, {records, skipped} ->
      with {:ok, body} <- File.read(path),
           {:ok, record} <- Record.decode(body) do
        {[record | records], skipped}
      else
        _ -> {records, [path | skipped]}
      end
    end)
    |> then(fn {records, skipped} -> {Enum.reverse(records), Enum.reverse(skipped)} end)
  end

  @doc """
  Comparison rows per scenario, sorted by scenario. Accepts `Record` structs
  or decoded (string-keyed) maps.

  ## Examples

      iex> rows = Prismatic.Dev.Bench.Store.summarize([
      ...>   %{"scenario" => "C", "duration_ms" => 10, "assertion" => %{"pass" => true}},
      ...>   %{"scenario" => "C", "duration_ms" => 30, "assertion" => %{"pass" => true}},
      ...>   %{"scenario" => "C", "duration_ms" => 20, "assertion" => %{"pass" => false}},
      ...>   %{"scenario" => "B", "duration_ms" => 5, "assertion" => nil}
      ...> ])
      iex> rows
      [
        %{scenario: "B", median: 5, p95: 5, n: 1, pass: 0},
        %{scenario: "C", median: 20, p95: 30, n: 3, pass: 2}
      ]
  """
  @spec summarize([Record.t() | map()]) :: [row()]
  def summarize(records) do
    records
    |> Enum.map(&normalize/1)
    |> Enum.group_by(& &1.scenario)
    |> Enum.map(fn {scenario, rows} ->
      durations = rows |> Enum.map(& &1.duration_ms) |> Enum.sort()

      %{
        scenario: scenario,
        median: percentile(durations, 50),
        p95: percentile(durations, 95),
        n: length(durations),
        pass: Enum.count(rows, & &1.pass)
      }
    end)
    |> Enum.sort_by(& &1.scenario)
  end

  @doc """
  Render summary rows as a fixed-width text table (iodata → binary).
  """
  @spec format_table([row()]) :: String.t()
  def format_table(rows) do
    header = ["scenario  median_ms  p95_ms  n  pass\n", "--------  ---------  ------  -  ----\n"]

    body =
      Enum.map(rows, fn row ->
        [
          String.pad_trailing(row.scenario, 8),
          "  ",
          String.pad_leading(Integer.to_string(row.median), 9),
          "  ",
          String.pad_leading(Integer.to_string(row.p95), 6),
          "  ",
          Integer.to_string(row.n),
          "  ",
          Integer.to_string(row.pass),
          "\n"
        ]
      end)

    IO.iodata_to_binary([header, body])
  end

  @doc """
  Nearest-rank percentile of a sorted integer list.

  ## Examples

      iex> Prismatic.Dev.Bench.Store.percentile([1, 2, 3, 4, 5], 50)
      3
      iex> Prismatic.Dev.Bench.Store.percentile([1, 2, 3, 4, 5], 95)
      5
      iex> Prismatic.Dev.Bench.Store.percentile([], 50)
      0
  """
  @spec percentile([non_neg_integer()], 1..100) :: non_neg_integer()
  def percentile([], _p), do: 0

  def percentile(sorted, p) when is_list(sorted) and p >= 1 and p <= 100 do
    n = length(sorted)
    rank = max(1, ceil(p / 100 * n))
    Enum.at(sorted, rank - 1)
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp normalize(%Record{} = record) do
    %{
      scenario: record.scenario,
      duration_ms: record.duration_ms || 0,
      pass: match?(%{pass: true}, record.assertion)
    }
  end

  defp normalize(%{} = map) do
    %{
      scenario: Map.get(map, "scenario") || Map.get(map, :scenario),
      duration_ms: Map.get(map, "duration_ms") || Map.get(map, :duration_ms) || 0,
      pass: pass?(Map.get(map, "assertion") || Map.get(map, :assertion))
    }
  end

  defp pass?(%{"pass" => true}), do: true
  defp pass?(%{pass: true}), do: true
  defp pass?(_), do: false

  defp mkdir(dir), do: dir |> File.mkdir_p() |> wrap("cannot create #{dir}")

  defp wrap(:ok, _label), do: :ok
  defp wrap({:error, posix}, label), do: {:error, "#{label}: #{inspect(posix)}"}
end
