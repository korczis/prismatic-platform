defmodule Prismatic.Dev.Cache.Checksum do
  @moduledoc """
  Deterministic content checksum over a directory tree.

  The checksum is SHA-256 over one canonical line per entry, entries sorted
  by relative path (byte order):

      <relative path>\\t<type>\\t<sha256 | link:<target> | ->\\t<size>\\t<mode>\\n

  Symlinks are recorded as `link:<target>` and never followed. Directories are
  recorded so that empty directories participate. Mode is the permission bits
  (`mode &&& 0o7777`). The same tree always yields the same checksum,
  regardless of copy strategy or timestamps.
  """

  import Bitwise

  @typedoc "One walked entry."
  @type entry :: %{
          path: String.t(),
          type: :file | :dir | :symlink,
          sha256: String.t() | nil,
          target: String.t() | nil,
          size: non_neg_integer(),
          mode: non_neg_integer()
        }

  @typedoc "Checksum summary."
  @type summary :: %{
          checksum: String.t(),
          logical_bytes: non_neg_integer(),
          file_count: non_neg_integer(),
          entries: [entry()]
        }

  @doc """
  Walk `dir` and compute the checksum summary.

  Returns `{:error, {:walk, path, posix}}` when any entry cannot be read.
  """
  @spec compute(Path.t()) :: {:ok, summary()} | {:error, term()}
  def compute(dir) do
    with {:ok, entries} <- entries(dir) do
      {:ok, summarize(entries)}
    end
  end

  @doc """
  Walk `dir`; pass `hash: false` to skip content hashing (enough for
  path-safety checks). Symlinks are never followed.
  """
  @spec entries(Path.t(), keyword()) :: {:ok, [entry()]} | {:error, term()}
  def entries(dir, opts \\ []) do
    hash? = Keyword.get(opts, :hash, true)

    case File.lstat(dir) do
      {:ok, %File.Stat{type: :directory}} -> walk(dir, "", hash?, [])
      {:ok, %File.Stat{type: other}} -> {:error, {:not_a_directory, dir, other}}
      {:error, posix} -> {:error, {:walk, dir, posix}}
    end
  end

  @doc "Fold already-walked entries into a checksum summary."
  @spec summarize([entry()]) :: summary()
  def summarize(entries) do
    sorted = Enum.sort_by(entries, & &1.path)

    digest =
      sorted
      |> Enum.reduce(:crypto.hash_init(:sha256), fn entry, ctx ->
        :crypto.hash_update(ctx, line(entry))
      end)
      |> :crypto.hash_final()
      |> Base.encode16(case: :lower)

    %{
      checksum: digest,
      logical_bytes: sorted |> Enum.map(& &1.size) |> Enum.sum(),
      file_count: Enum.count(sorted, &(&1.type == :file)),
      entries: sorted
    }
  end

  @doc "SHA-256 of one file, streamed, as lowercase hex."
  @spec file_sha256(Path.t()) :: {:ok, String.t()} | {:error, term()}
  def file_sha256(path) do
    case File.open(path, [:read, :binary, :raw]) do
      {:ok, io} ->
        try do
          {:ok, hash_device(io, :crypto.hash_init(:sha256))}
        after
          File.close(io)
        end

      {:error, posix} ->
        {:error, {:read, path, posix}}
    end
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp hash_device(io, ctx) do
    case IO.binread(io, 65_536) do
      :eof -> ctx |> :crypto.hash_final() |> Base.encode16(case: :lower)
      {:error, reason} -> raise File.Error, reason: reason, action: "read", path: "<stream>"
      chunk -> hash_device(io, :crypto.hash_update(ctx, chunk))
    end
  end

  defp line(%{type: :file} = e), do: [e.path, ?\t, "file\t", e.sha256, ?\t, meta(e)]
  defp line(%{type: :symlink} = e), do: [e.path, ?\t, "symlink\tlink:", e.target, ?\t, meta(e)]
  defp line(%{type: :dir} = e), do: [e.path, ?\t, "dir\t-\t", meta(e)]

  defp meta(e), do: [Integer.to_string(e.size), ?\t, Integer.to_string(e.mode), ?\n]

  defp walk(root, rel, hash?, acc) do
    abs = if rel == "", do: root, else: Path.join(root, rel)

    case File.ls(abs) do
      {:ok, names} ->
        Enum.reduce_while(names, {:ok, acc}, fn name, {:ok, acc} ->
          child_rel = if rel == "", do: name, else: Path.join(rel, name)

          case visit(root, child_rel, hash?, acc) do
            {:ok, acc} -> {:cont, {:ok, acc}}
            {:error, _} = error -> {:halt, error}
          end
        end)

      {:error, posix} ->
        {:error, {:walk, abs, posix}}
    end
  end

  defp visit(root, rel, hash?, acc) do
    abs = Path.join(root, rel)

    case File.lstat(abs) do
      {:ok, %File.Stat{type: :symlink, mode: mode}} ->
        case :file.read_link_all(String.to_charlist(abs)) do
          {:ok, target} ->
            target = List.to_string(target)
            entry = base(rel, :symlink, mode, byte_size(target))
            {:ok, [%{entry | target: target} | acc]}

          {:error, posix} ->
            {:error, {:walk, abs, posix}}
        end

      {:ok, %File.Stat{type: :directory, mode: mode}} ->
        walk(root, rel, hash?, [base(rel, :dir, mode, 0) | acc])

      {:ok, %File.Stat{type: :regular, mode: mode, size: size}} ->
        with {:ok, sha} <- maybe_hash(abs, hash?) do
          {:ok, [%{base(rel, :file, mode, size) | sha256: sha} | acc]}
        end

      {:ok, %File.Stat{type: other}} ->
        {:error, {:unsupported_entry, rel, other}}

      {:error, posix} ->
        {:error, {:walk, abs, posix}}
    end
  end

  defp maybe_hash(_abs, false), do: {:ok, nil}
  defp maybe_hash(abs, true), do: file_sha256(abs)

  defp base(rel, type, mode, size) do
    %{path: rel, type: type, sha256: nil, target: nil, size: size, mode: mode &&& 0o7777}
  end
end
