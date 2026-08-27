defmodule Prismatic.Dev.Seed.Symlinks do
  @moduledoc """
  Carry a build's outward-pointing symlinks through the artifact store.

  `Prismatic.Dev.Cache.Store.restore/4` refuses any payload symlink whose
  target resolves outside the payload — the right guard for an immutable
  store. A Mix `_build`, however, legitimately links `lib/<app>/priv`,
  `lib/<dep>/src` and `lib/<dep>/include` back into the source tree
  (76 such links in the umbrella build, all relative to the build dir's
  position — see the EPIC 7 path audit, Part 2c).

  So at publish time every symlink that leaves the build directory is
  **detached**: removed from the staged payload and recorded in
  `.prismatic-seed/symlinks.json` (inside the payload, therefore
  checksummed). At restore time the record is **reattached**: each link is
  recreated at its path, with its resolved target re-rooted from the old
  worktree to the new one (`Prismatic.Dev.Seed.Relocate.reroot/3`); relative
  links stay relative, absolute links stay absolute, and targets outside the
  old worktree are recreated unchanged. Internal links (target inside the
  build dir) are left in the payload untouched.
  """

  alias Prismatic.Dev.Seed.Relocate

  @sidecar_dir ".prismatic-seed"
  @sidecar "symlinks.json"

  @typedoc "One detached link: path relative to the build dir, original target string."
  @type entry :: %{path: String.t(), target: String.t()}

  @doc "Relative path of the sidecar inside a build directory."
  @spec sidecar_path() :: Path.t()
  def sidecar_path, do: Path.join(@sidecar_dir, @sidecar)

  @doc """
  Remove every symlink under `stage_dir` whose target resolves outside
  `original_build_dir` (the directory the stage is a copy of) and record it
  in the sidecar. Returns the number detached.
  """
  @spec detach(Path.t(), Path.t()) :: {:ok, non_neg_integer()} | {:error, term()}
  def detach(stage_dir, original_build_dir) do
    stage_dir = Path.expand(stage_dir)
    original = Path.expand(original_build_dir)

    entries =
      stage_dir
      |> symlinks([])
      |> Enum.sort()
      |> Enum.flat_map(fn link ->
        rel = Path.relative_to(link, stage_dir)

        case :file.read_link_all(String.to_charlist(link)) do
          {:ok, chars} ->
            target = List.to_string(chars)
            resolved = Path.expand(target, Path.join(original, Path.dirname(rel)))
            if Relocate.under?(resolved, original), do: [], else: [%{path: rel, target: target}]

          {:error, _} ->
            []
        end
      end)

    with :ok <- remove_all(stage_dir, entries),
         :ok <- write_sidecar(stage_dir, entries) do
      {:ok, length(entries)}
    end
  end

  @doc """
  Recreate the links recorded in `dest`'s sidecar, re-rooting targets from
  `old_root` to `new_root`. `old_build_dir` is where the build lived when it
  was published (needed to resolve relative targets). A destination without a
  sidecar reattaches nothing. Returns the number reattached.
  """
  @spec reattach(Path.t(), Path.t(), Path.t(), Path.t()) ::
          {:ok, non_neg_integer()} | {:error, term()}
  def reattach(dest, old_root, new_root, old_build_dir) do
    dest = Path.expand(dest)

    with {:ok, entries} <- read_sidecar(dest) do
      Enum.reduce_while(entries, {:ok, 0}, fn %{path: rel, target: target}, {:ok, n} ->
        link = Path.join(dest, rel)

        resolved_old =
          Path.expand(target, Path.join(Path.expand(old_build_dir), Path.dirname(rel)))

        new_abs = Relocate.reroot(resolved_old, old_root, new_root) || resolved_old

        new_target =
          if String.starts_with?(target, "/"),
            do: new_abs,
            else: Relocate.relative_path(Path.dirname(link), new_abs)

        case create(link, new_target, dest) do
          :ok -> {:cont, {:ok, n + 1}}
          {:error, reason} -> {:halt, {:error, {:reattach, rel, reason}}}
        end
      end)
    end
  end

  @doc "Read the sidecar entries of a build directory (`[]` when absent)."
  @spec read_sidecar(Path.t()) :: {:ok, [entry()]} | {:error, term()}
  def read_sidecar(build_dir) do
    path = Path.join(build_dir, sidecar_path())

    case File.read(path) do
      {:ok, json} ->
        case JSON.decode(json) do
          {:ok, list} when is_list(list) -> parse_entries(list)
          {:ok, other} -> {:error, {:sidecar_invalid, other}}
          {:error, reason} -> {:error, {:sidecar_invalid, reason}}
        end

      {:error, :enoent} ->
        {:ok, []}

      {:error, posix} ->
        {:error, {:sidecar_unreadable, posix}}
    end
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp parse_entries(list) do
    entries =
      Enum.map(list, fn
        %{"path" => p, "target" => t} when is_binary(p) and is_binary(t) -> %{path: p, target: t}
        other -> {:bad, other}
      end)

    case Enum.find(entries, &match?({:bad, _}, &1)) do
      nil -> {:ok, entries}
      {:bad, other} -> {:error, {:sidecar_invalid, other}}
    end
  end

  defp remove_all(stage_dir, entries) do
    Enum.reduce_while(entries, :ok, fn %{path: rel}, :ok ->
      link = Path.join(stage_dir, rel)

      case File.rm(link) do
        :ok -> {:cont, :ok}
        {:error, posix} -> {:halt, {:error, {:detach, rel, posix}}}
      end
    end)
  end

  defp write_sidecar(stage_dir, entries) do
    dir = Path.join(stage_dir, @sidecar_dir)

    with :ok <- File.mkdir_p(dir),
         :ok <- File.write(Path.join(dir, @sidecar), JSON.encode!(entries)) do
      :ok
    else
      {:error, posix} -> {:error, {:sidecar_write, posix}}
    end
  end

  # Refuse to write anywhere but inside `dest` (a sidecar from a tampered
  # payload could otherwise name `../../x`), then replace whatever is there.
  defp create(link, target, dest) do
    cond do
      not Relocate.under?(Path.expand(link), dest) ->
        {:error, :outside_build_dir}

      ".." in Path.split(Path.relative_to(link, dest)) ->
        {:error, :dotdot_component}

      true ->
        _ = File.rm_rf(link)

        with :ok <- File.mkdir_p(Path.dirname(link)) do
          File.ln_s(target, link)
        end
    end
  end

  defp symlinks(path, acc) do
    case File.lstat(path) do
      {:ok, %File.Stat{type: :symlink}} ->
        [path | acc]

      {:ok, %File.Stat{type: :directory}} ->
        case File.ls(path) do
          {:ok, names} -> Enum.reduce(names, acc, &symlinks(Path.join(path, &1), &2))
          {:error, _} -> acc
        end

      _ ->
        acc
    end
  end
end
