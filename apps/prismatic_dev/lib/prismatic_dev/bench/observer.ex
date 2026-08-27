defmodule Prismatic.Dev.Bench.Observer do
  @moduledoc """
  Observe "how many modules did Mix compile" without instrumenting Mix.

  Two independent observers (design §3):

    1. **Output parsing** — `modules_compiled/1` reads `mix compile --verbose`
       style output. It counts `Compiled lib/x.ex` lines when present and
       falls back to summing the `N` of every `Compiling N files (.ex)` line.
    2. **`_build` mtime delta** — `beams_changed_since/2` lists `.beam` files
       under a build directory whose modification time is at or after a
       POSIX timestamp taken before the measured step.

  Both are pure over their inputs (a string, a directory + timestamp) and are
  unit-tested with fixtures; neither runs a subprocess.
  """

  @compiled_line ~r/^Compiled\s+\S+\.(?:ex|erl|heex|eex|leex|yrl|xrl)\s*$/m
  @compiling_line ~r/^Compiling\s+(\d+)\s+files?\s+\(\.(?:ex|erl|yrl|xrl)\)/m

  @typedoc "Breakdown of the output-parsing observer."
  @type breakdown :: %{
          compiled_lines: non_neg_integer(),
          compiling_files: non_neg_integer(),
          count: non_neg_integer()
        }

  @doc """
  Number of modules compiled according to compiler output.

  `Compiled <path>` lines win because they are per file; when an Elixir
  version prints none, the `Compiling N files (.ex)` totals are summed.

  ## Examples

      iex> Prismatic.Dev.Bench.Observer.modules_compiled("==> app\\nCompiling 2 files (.ex)\\nCompiled lib/a.ex\\nCompiled lib/b.ex\\nGenerated app app\\n")
      2
      iex> Prismatic.Dev.Bench.Observer.modules_compiled("==> a\\nCompiling 3 files (.ex)\\n==> b\\nCompiling 4 files (.ex)\\n")
      7
      iex> Prismatic.Dev.Bench.Observer.modules_compiled("==> a\\nGenerated a app\\n")
      0
  """
  @spec modules_compiled(String.t()) :: non_neg_integer()
  def modules_compiled(output) when is_binary(output), do: breakdown(output).count

  @doc """
  Both counters plus the one `modules_compiled/1` reports.

  ## Examples

      iex> Prismatic.Dev.Bench.Observer.breakdown("Compiling 1 file (.ex)\\nCompiled lib/x.ex\\n")
      %{compiled_lines: 1, compiling_files: 1, count: 1}
  """
  @spec breakdown(String.t()) :: breakdown()
  def breakdown(output) when is_binary(output) do
    compiled = @compiled_line |> Regex.scan(output) |> length()

    compiling =
      @compiling_line
      |> Regex.scan(output, capture: :all_but_first)
      |> Enum.reduce(0, fn [n], acc -> acc + String.to_integer(n) end)

    %{
      compiled_lines: compiled,
      compiling_files: compiling,
      count: if(compiled > 0, do: compiled, else: compiling)
    }
  end

  @doc """
  `.beam` files under `build_dir` (recursively) whose mtime is at or after
  `since` (POSIX seconds, e.g. `System.os_time(:second)` captured before the
  measured step). Paths are relative to `build_dir`, sorted. A missing
  directory yields `[]`.
  """
  @spec beams_changed_since(String.t(), integer()) :: [String.t()]
  def beams_changed_since(build_dir, since) when is_binary(build_dir) and is_integer(since) do
    if File.dir?(build_dir) do
      [build_dir, "**", "*.beam"]
      |> Path.join()
      |> Path.wildcard()
      |> Enum.filter(&changed_since?(&1, since))
      |> Enum.map(&Path.relative_to(&1, build_dir))
      |> Enum.sort()
    else
      []
    end
  end

  @doc """
  Convenience: `length(beams_changed_since(build_dir, since))`.
  """
  @spec beams_changed_count(String.t(), integer()) :: non_neg_integer()
  def beams_changed_count(build_dir, since),
    do: build_dir |> beams_changed_since(since) |> length()

  @doc """
  Apps whose Mix compile manifest moved since `since` — directories
  `<build_dir>/lib/<app>/.mix/compile.elixir` with a fresh mtime. Detects
  "checked, nothing compiled" (manifest moved, zero beams).
  """
  @spec apps_checked_since(String.t(), integer()) :: [String.t()]
  def apps_checked_since(build_dir, since) when is_binary(build_dir) and is_integer(since) do
    [build_dir, "lib", "*", ".mix", "compile.elixir"]
    |> Path.join()
    |> Path.wildcard(match_dot: true)
    |> Enum.filter(&changed_since?(&1, since))
    |> Enum.map(fn manifest ->
      manifest |> Path.dirname() |> Path.dirname() |> Path.basename()
    end)
    |> Enum.sort()
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp changed_since?(path, since) do
    case File.stat(path, time: :posix) do
      {:ok, %File.Stat{mtime: mtime}} -> mtime >= since
      {:error, _} -> false
    end
  end
end
