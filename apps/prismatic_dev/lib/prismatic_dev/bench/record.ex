defmodule Prismatic.Dev.Bench.Record do
  @moduledoc """
  One benchmark run record (EPIC 7, schema `prismatic.dev.bench-run/1`).

  A record captures *what* was measured and *under which conditions* so that
  BEFORE/AFTER comparisons are only ever made between comparable rows:
  repository identity (`repo_sha`, `base_sha`), toolchain facts
  (`Prismatic.Dev.Fingerprint.toolchain/0`), the machine class (cpu count,
  memory bucket, filesystem type, OS, architecture), the observed cache state,
  the 1-minute load at start, and one entry per measured phase.

  Nothing in a record comes from environment variables or secrets: machine
  facts are read from `sysctl`/`/proc/meminfo`, `diskutil`/`stat` and
  `uptime`, all through an injectable command function so tests never spawn
  a subprocess.
  """

  alias Prismatic.Dev.Fingerprint

  @schema "prismatic.dev.bench-run/1"

  @mem_buckets_gb [8, 16, 24, 32, 64]

  @fields [
    :schema,
    :scenario,
    :repo_sha,
    :base_sha,
    :toolchain,
    :fingerprint_key,
    :machine,
    :cache_state,
    :artifact_key,
    :load_1m,
    :started_at,
    :duration_ms,
    :phases,
    :bytes_written,
    :exit_status,
    :assertion,
    :notes
  ]

  @enforce_keys [:scenario, :repo_sha, :toolchain, :fingerprint_key, :machine, :started_at]
  defstruct schema: @schema,
            scenario: nil,
            repo_sha: nil,
            base_sha: nil,
            toolchain: nil,
            fingerprint_key: nil,
            machine: nil,
            cache_state: :unknown,
            artifact_key: nil,
            load_1m: nil,
            started_at: nil,
            duration_ms: 0,
            phases: [],
            bytes_written: nil,
            exit_status: nil,
            assertion: nil,
            notes: []

  @typedoc "Machine class facts."
  @type machine :: %{
          cpu_count: pos_integer(),
          mem_class: String.t(),
          fs_type: String.t(),
          os: String.t(),
          arch: String.t()
        }

  @typedoc "One measured phase."
  @type phase :: %{
          name: String.t(),
          duration_ms: non_neg_integer(),
          exit_status: integer() | nil,
          nodes_executed: [String.t()],
          nodes_reused: [String.t()],
          modules_compiled: non_neg_integer() | nil
        }

  @typedoc "Semantic assertion outcome."
  @type assertion :: %{pass: boolean(), message: String.t()}

  @typedoc "Run record."
  @type t :: %__MODULE__{
          schema: String.t(),
          scenario: String.t(),
          repo_sha: String.t(),
          base_sha: String.t() | nil,
          toolchain: map(),
          fingerprint_key: String.t() | nil,
          machine: machine(),
          cache_state: atom(),
          artifact_key: String.t() | nil,
          load_1m: float() | nil,
          started_at: String.t(),
          duration_ms: non_neg_integer(),
          phases: [phase()],
          bytes_written: non_neg_integer() | nil,
          exit_status: integer() | nil,
          assertion: assertion() | nil,
          notes: [String.t()]
        }

  @typedoc """
  Command function: `(executable, args) -> {output, exit_code}`. Defaults to
  `System.cmd/3` with an empty environment; tests inject canned output.
  """
  @type cmd_fun :: (String.t(), [String.t()] -> {String.t(), non_neg_integer()})

  @doc "Schema identifier written into every record."
  @spec schema() :: String.t()
  def schema, do: @schema

  @doc """
  Build a record. Required: `:scenario`, `:repo_sha`. Everything else has a
  default derived from the running node (`toolchain`, `machine`, `started_at`)
  or is `nil`/empty. Pass `:cmd` to override the command function used for
  machine facts and load.
  """
  @spec new(map() | keyword()) :: t()
  def new(attrs) do
    attrs = Map.new(attrs)
    cmd = Map.get(attrs, :cmd, &default_cmd/2)

    base = %{
      toolchain: Fingerprint.toolchain(),
      machine: machine(cmd),
      load_1m: load_1m(cmd),
      started_at: DateTime.utc_now() |> DateTime.truncate(:second) |> DateTime.to_iso8601(),
      fingerprint_key: nil
    }

    fields =
      base
      |> Map.merge(Map.delete(attrs, :cmd))
      |> Map.take(@fields)

    struct!(__MODULE__, fields)
  end

  @doc """
  Machine class: cpu count, memory bucket, filesystem type, os, arch.
  """
  @spec machine(cmd_fun()) :: machine()
  def machine(cmd \\ &default_cmd/2) do
    {family, name} = :os.type()

    %{
      cpu_count: System.schedulers_online(),
      mem_class: mem_class(cmd, name),
      fs_type: fs_type(cmd, name),
      os: "#{family}/#{name}",
      arch: to_string(:erlang.system_info(:system_architecture))
    }
  end

  @doc """
  Memory bucket for the host. Darwin: `sysctl -n hw.memsize`; Linux:
  `/proc/meminfo` (`MemTotal`). Unknown hosts or unparsable output yield
  `"unknown"`.
  """
  @spec mem_class(cmd_fun(), atom()) :: String.t()
  def mem_class(cmd, :darwin) do
    {out, _} = cmd.("sysctl", ["-n", "hw.memsize"])
    out |> mem_bytes_from_sysctl() |> mem_class_from_bytes()
  end

  def mem_class(_cmd, :linux) do
    case File.read("/proc/meminfo") do
      {:ok, body} -> body |> mem_bytes_from_meminfo() |> mem_class_from_bytes()
      {:error, _} -> "unknown"
    end
  end

  def mem_class(_cmd, _other), do: "unknown"

  @doc """
  Parse `sysctl -n hw.memsize` output into bytes.

  ## Examples

      iex> Prismatic.Dev.Bench.Record.mem_bytes_from_sysctl("25769803776\\n")
      25769803776
      iex> Prismatic.Dev.Bench.Record.mem_bytes_from_sysctl("garbage")
      nil
  """
  @spec mem_bytes_from_sysctl(String.t()) :: non_neg_integer() | nil
  def mem_bytes_from_sysctl(out) do
    case Integer.parse(String.trim(out)) do
      {bytes, ""} -> bytes
      _ -> nil
    end
  end

  @doc """
  Parse `/proc/meminfo` content (`MemTotal: N kB`) into bytes.

  ## Examples

      iex> Prismatic.Dev.Bench.Record.mem_bytes_from_meminfo("MemTotal:       16384000 kB\\nMemFree: 1 kB\\n")
      16777216000
      iex> Prismatic.Dev.Bench.Record.mem_bytes_from_meminfo("")
      nil
  """
  @spec mem_bytes_from_meminfo(String.t()) :: non_neg_integer() | nil
  def mem_bytes_from_meminfo(body) do
    case Regex.run(~r/^MemTotal:\s+(\d+)\s*kB/m, body, capture: :all_but_first) do
      [kb] -> String.to_integer(kb) * 1024
      nil -> nil
    end
  end

  @doc """
  Bucket a byte count to the nearest class in 8/16/24/32/64+ GB
  (rounded to the closest bucket; anything at or above 64 GB is `"64g+"`).

  ## Examples

      iex> Prismatic.Dev.Bench.Record.mem_class_from_bytes(25_769_803_776)
      "24g"
      iex> Prismatic.Dev.Bench.Record.mem_class_from_bytes(17_179_869_184)
      "16g"
      iex> Prismatic.Dev.Bench.Record.mem_class_from_bytes(137_438_953_472)
      "64g+"
      iex> Prismatic.Dev.Bench.Record.mem_class_from_bytes(nil)
      "unknown"
  """
  @spec mem_class_from_bytes(non_neg_integer() | nil) :: String.t()
  def mem_class_from_bytes(nil), do: "unknown"

  def mem_class_from_bytes(bytes) when is_integer(bytes) do
    gb = bytes / 1_073_741_824

    if gb >= 64 do
      "64g+"
    else
      nearest = Enum.min_by(@mem_buckets_gb, &abs(&1 - gb))
      "#{nearest}g"
    end
  end

  @doc """
  Filesystem type of `/`. Darwin: `diskutil info /` ("File System
  Personality"); Linux: `stat -f -c %T /`. Lower-cased; `"unknown"` when the
  tool is unavailable.
  """
  @spec fs_type(cmd_fun(), atom()) :: String.t()
  def fs_type(cmd, :darwin) do
    case cmd.("diskutil", ["info", "/"]) do
      {out, 0} -> fs_type_from_diskutil(out)
      _ -> mount_fs_type(cmd)
    end
  end

  def fs_type(cmd, :linux) do
    case cmd.("stat", ["-f", "-c", "%T", "/"]) do
      {out, 0} -> out |> String.trim() |> String.downcase() |> blank_to_unknown()
      _ -> "unknown"
    end
  end

  def fs_type(_cmd, _other), do: "unknown"

  @doc """
  Extract the filesystem personality from `diskutil info` output.

  ## Examples

      iex> Prismatic.Dev.Bench.Record.fs_type_from_diskutil("   File System Personality:  APFS\\n   Type (Bundle): apfs\\n")
      "apfs"
      iex> Prismatic.Dev.Bench.Record.fs_type_from_diskutil("nothing here")
      "unknown"
  """
  @spec fs_type_from_diskutil(String.t()) :: String.t()
  def fs_type_from_diskutil(out) do
    case Regex.run(~r/File System Personality:\s*(\S+)/, out, capture: :all_but_first) do
      [personality] -> String.downcase(personality)
      nil -> "unknown"
    end
  end

  @doc """
  Extract the root filesystem type from `mount` output (darwin fallback).

  ## Examples

      iex> Prismatic.Dev.Bench.Record.fs_type_from_mount("/dev/disk3s1s1 on / (apfs, sealed, local, read-only, journaled)\\n")
      "apfs"
  """
  @spec fs_type_from_mount(String.t()) :: String.t()
  def fs_type_from_mount(out) do
    case Regex.run(~r/ on \/ \((\w+)/, out, capture: :all_but_first) do
      [type] -> String.downcase(type)
      nil -> "unknown"
    end
  end

  @doc """
  1-minute load average from `uptime`; `nil` when unparsable.
  """
  @spec load_1m(cmd_fun()) :: float() | nil
  def load_1m(cmd \\ &default_cmd/2) do
    case cmd.("uptime", []) do
      {out, 0} -> load_1m_from_uptime(out)
      _ -> nil
    end
  end

  @doc """
  Parse the 1-minute load from `uptime` output (darwin and linux formats).

  ## Examples

      iex> Prismatic.Dev.Bench.Record.load_1m_from_uptime("20:12  up 12:42, 4 users, load averages: 5.42 8.90 10.08\\n")
      5.42
      iex> Prismatic.Dev.Bench.Record.load_1m_from_uptime(" 20:12:01 up 3 days,  1:02,  2 users,  load average: 0.52, 0.58, 0.59")
      0.52
      iex> Prismatic.Dev.Bench.Record.load_1m_from_uptime("no load here")
      nil
  """
  @spec load_1m_from_uptime(String.t()) :: float() | nil
  def load_1m_from_uptime(out) do
    case Regex.run(~r/load averages?:\s*([0-9]+[.,][0-9]+)/, out, capture: :all_but_first) do
      [value] ->
        case value |> String.replace(",", ".") |> Float.parse() do
          {load, _} -> load
          :error -> nil
        end

      nil ->
        nil
    end
  end

  @doc """
  Build a phase entry with defaults for the optional counters.
  """
  @spec phase(String.t(), keyword()) :: phase()
  def phase(name, opts \\ []) do
    %{
      name: name,
      duration_ms: Keyword.get(opts, :duration_ms, 0),
      exit_status: Keyword.get(opts, :exit_status),
      nodes_executed: Keyword.get(opts, :nodes_executed, []),
      nodes_reused: Keyword.get(opts, :nodes_reused, []),
      modules_compiled: Keyword.get(opts, :modules_compiled)
    }
  end

  @doc "Plain map view (JSON-ready; atoms become strings on encode)."
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = record) do
    record
    |> Map.from_struct()
    |> Map.update!(:cache_state, &Atom.to_string/1)
    |> Map.update!(:phases, fn phases -> Enum.map(phases, &plain/1) end)
    |> plain()
  end

  @doc "Encode the record as a JSON string."
  @spec encode(t()) :: String.t()
  def encode(%__MODULE__{} = record), do: record |> to_map() |> JSON.encode!()

  @doc """
  Decode a JSON document produced by `encode/1` into a string-keyed map.
  """
  @spec decode(String.t()) :: {:ok, map()} | {:error, String.t()}
  def decode(json) do
    case JSON.decode(json) do
      {:ok, %{"schema" => @schema} = map} -> {:ok, map}
      {:ok, _} -> {:error, "not a #{@schema} document"}
      {:error, reason} -> {:error, "invalid JSON: #{inspect(reason)}"}
    end
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp mount_fs_type(cmd) do
    case cmd.("mount", []) do
      {out, 0} -> fs_type_from_mount(out)
      _ -> "unknown"
    end
  end

  defp blank_to_unknown(""), do: "unknown"
  defp blank_to_unknown(value), do: value

  defp default_cmd(executable, args) do
    case System.find_executable(executable) do
      nil -> {"", 127}
      path -> System.cmd(path, args, stderr_to_stdout: true, env: [])
    end
  rescue
    e in ErlangError -> {Exception.message(e), 1}
  end

  defp plain(%{} = map) when not is_struct(map), do: Map.new(map, fn {k, v} -> {k, plain(v)} end)
  defp plain(list) when is_list(list), do: Enum.map(list, &plain/1)
  defp plain(tuple) when is_tuple(tuple), do: tuple |> Tuple.to_list() |> plain()
  defp plain(other), do: other
end
