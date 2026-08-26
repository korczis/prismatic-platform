defmodule Prismatic.Dev.Cache.Materialize do
  @moduledoc """
  Copy a directory tree into place using the cheapest correct strategy.

    * `:clone`   — macOS `cp -c` (clonefile on APFS: O(1) copy-on-write)
    * `:reflink` — Linux `cp --reflink=always` (btrfs/xfs reflinks)
    * `:copy`    — `File.cp_r/2` (always available)

  The strategy is detected by actually trying it on a one-byte probe file in
  the cache `tmp/` dir — the same filesystem the destination lives on — so a
  cache root on a non-APFS volume degrades to `:copy` instead of failing.
  The strategy never affects correctness; it is reported so evidence can
  show which one ran. Symlinks are copied as symlinks, never followed.
  """

  alias Prismatic.Dev.Cache.Layout

  @typedoc "Copy strategy."
  @type strategy :: :clone | :reflink | :copy

  @typedoc "Materialization report."
  @type report :: %{
          strategy: strategy(),
          duration_ms: non_neg_integer(),
          logical_bytes: integer()
        }

  @doc """
  Materialize `src` at `dest` (which must not exist; its parent is created).

  Options: `strategy:` to force one (`:copy` is always valid; `:clone` and
  `:reflink` fall back to `:copy` when the tool refuses).
  """
  @spec materialize(Path.t(), Path.t(), keyword()) :: {:ok, report()} | {:error, term()}
  def materialize(src, dest, opts \\ []) do
    started = System.monotonic_time(:millisecond)

    with :ok <- precheck(src, dest),
         :ok <- File.mkdir_p(Path.dirname(dest)),
         strategy = Keyword.get_lazy(opts, :strategy, fn -> detect(Path.dirname(dest)) end),
         {:ok, used} <- run(strategy, src, dest) do
      {:ok,
       %{
         strategy: used,
         duration_ms: System.monotonic_time(:millisecond) - started,
         logical_bytes: logical_bytes(dest)
       }}
    end
  end

  @doc """
  Detect the best strategy for a destination filesystem by probing
  `probe_dir` (defaults to the cache `tmp/` dir). Results are memoized per
  probe directory for the lifetime of the VM.
  """
  @spec detect(Path.t() | nil) :: strategy()
  def detect(probe_dir \\ nil) do
    dir = probe_dir || Layout.tmp_dir()
    tag = {__MODULE__, :strategy, dir}

    case :persistent_term.get(tag, :unknown) do
      :unknown ->
        strategy = probe(dir)
        :persistent_term.put(tag, strategy)
        strategy

      known ->
        known
    end
  end

  @doc "Probe `dir` without memoization."
  @spec probe(Path.t()) :: strategy()
  def probe(dir) do
    case :os.type() do
      {:unix, :darwin} -> probe_with(dir, :clone)
      {:unix, _} -> probe_with(dir, :reflink)
      _ -> :copy
    end
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp precheck(src, dest) do
    cond do
      not File.dir?(src) -> {:error, {:source_not_a_directory, src}}
      File.exists?(dest) -> {:error, {:destination_exists, dest}}
      true -> :ok
    end
  end

  defp probe_with(dir, strategy) do
    with :ok <- File.mkdir_p(dir),
         probe = Layout.new_tmp_path("probe") |> then(&Path.join(dir, Path.basename(&1))),
         :ok <- File.mkdir_p(probe),
         src = Path.join(probe, "a"),
         :ok <- File.write(src, "x"),
         {:ok, ^strategy} <- run_tool(strategy, src, Path.join(probe, "b")),
         true <- File.read(Path.join(probe, "b")) == {:ok, "x"} do
      _ = File.rm_rf(probe)
      strategy
    else
      _ ->
        cleanup_probes(dir)
        :copy
    end
  end

  defp cleanup_probes(dir) do
    case File.ls(dir) do
      {:ok, names} ->
        names
        |> Enum.filter(&String.starts_with?(&1, "probe-#{System.pid()}-"))
        |> Enum.each(&File.rm_rf(Path.join(dir, &1)))

      {:error, _} ->
        :ok
    end
  end

  defp run(:copy, src, dest), do: copy(src, dest)

  defp run(strategy, src, dest) do
    case run_tool(strategy, src, dest) do
      {:ok, ^strategy} ->
        {:ok, strategy}

      {:error, _} ->
        _ = File.rm_rf(dest)
        copy(src, dest)
    end
  end

  defp copy(src, dest) do
    case File.cp_r(src, dest) do
      {:ok, _} -> {:ok, :copy}
      {:error, posix, path} -> {:error, {:copy, path, posix}}
    end
  end

  defp run_tool(:clone, src, dest), do: cp(["-c", "-R", "-P", "-p", src, dest], :clone)

  defp run_tool(:reflink, src, dest),
    do: cp(["--reflink=always", "-R", "-P", "-p", src, dest], :reflink)

  defp cp(args, strategy) do
    case System.find_executable("cp") do
      nil ->
        {:error, :no_cp}

      cp ->
        case System.cmd(cp, args, stderr_to_stdout: true) do
          {_, 0} -> {:ok, strategy}
          {out, code} -> {:error, {:cp, code, String.trim(out)}}
        end
    end
  end

  defp logical_bytes(dest) do
    dest
    |> walk([])
    |> Enum.sum()
  end

  defp walk(path, acc) do
    case File.lstat(path) do
      {:ok, %File.Stat{type: :directory}} ->
        case File.ls(path) do
          {:ok, names} -> Enum.reduce(names, acc, &walk(Path.join(path, &1), &2))
          {:error, _} -> acc
        end

      {:ok, %File.Stat{type: :regular, size: size}} ->
        [size | acc]

      _ ->
        acc
    end
  end
end
