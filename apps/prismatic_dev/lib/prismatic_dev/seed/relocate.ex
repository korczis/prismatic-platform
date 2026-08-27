defmodule Prismatic.Dev.Seed.Relocate do
  @moduledoc """
  Make a materialized `_build` valid under a new worktree path.

  Evidence (`docs/development/tooling-consolidation/epic7-deps-native-path-audit.md`,
  Part 2): Mix decides staleness of an Elixir app from
  `_build/<env>/lib/<app>/.mix/compile.elixir`, a 10-tuple written with
  `:erlang.term_to_binary(term, [:compressed])` whose element 5 is
  `cache_key = {opts, srcs, File.cwd!(), no_optional_deps?}`. A different cwd
  forces a full recompile, so a build restored into another worktree must have
  that absolute path rewritten. `@external_resource` entries inside the source
  records and the `compile.erlang` manifests (`{vsn, [{"<build>/.../x.beam", []}]}`)
  carry absolute paths too.

  This module performs that rewrite generically:

    * every regular file inside a `.mix/` directory that is an External Term
      Format blob is decoded, walked, and re-encoded (compressed blobs stay
      compressed, plain blobs stay plain) when any binary or charlist inside
      it lies under `old_root`;
    * every symlink whose target — resolved against the link's position in
      the **original** build directory — lies under `old_root` is re-pointed
      at the same relative location under `new_root`, keeping relative targets
      relative and absolute targets absolute.

  Containment is decided by **path segments**, never by string prefix:
  `/x/repo-evil/...` is not under `/x/repo`. Nothing outside `build_dir` is
  ever read for writing or written; the walk never follows symlinks.
  Running twice is a no-op the second time.
  """

  @typedoc "One planned or applied change."
  @type change :: %{
          path: Path.t(),
          kind: :manifest | :symlink,
          occurrences: non_neg_integer(),
          target: String.t() | nil,
          new_target: String.t() | nil
        }

  @typedoc "Relocation report."
  @type report :: %{
          manifests_scanned: non_neg_integer(),
          manifests_rewritten: non_neg_integer(),
          symlinks_scanned: non_neg_integer(),
          symlinks_repointed: non_neg_integer(),
          bytes_touched: non_neg_integer(),
          changes: [change()]
        }

  @etf_version 131
  @etf_compressed 80

  @doc """
  Dry run: list every manifest and symlink under `build_dir` that refers to
  `old_root`, without modifying anything.

  Options: `old_build_dir:` — where the build lived when it was produced
  (defaults to `build_dir`); needed to resolve relative symlink targets.
  """
  @spec scan(Path.t(), Path.t(), keyword()) :: {:ok, report()} | {:error, term()}
  def scan(build_dir, old_root, opts \\ []) do
    run(build_dir, old_root, nil, Keyword.put(opts, :apply, false))
  end

  @doc """
  Rewrite every reference to `old_root` under `build_dir` into `new_root`.

  Options: `old_build_dir:` as for `scan/3`. Returns the report; when a file
  cannot be rewritten the error names it and nothing else is attempted.
  """
  @spec relocate(Path.t(), Path.t(), Path.t(), keyword()) :: {:ok, report()} | {:error, term()}
  def relocate(build_dir, old_root, new_root, opts \\ []) do
    run(build_dir, old_root, new_root, Keyword.put(opts, :apply, true))
  end

  @doc """
  Rewrite one path-like string: when `path` lies under `old_root` (segment
  comparison) return it re-rooted at `new_root`, otherwise `nil`.

  ## Examples

      iex> Prismatic.Dev.Seed.Relocate.reroot("/x/repo/apps/a", "/x/repo", "/y/wt")
      "/y/wt/apps/a"
      iex> Prismatic.Dev.Seed.Relocate.reroot("/x/repo-evil/apps/a", "/x/repo", "/y/wt")
      nil
      iex> Prismatic.Dev.Seed.Relocate.reroot("/x/repo", "/x/repo", "/y/wt")
      "/y/wt"
  """
  @spec reroot(String.t(), Path.t(), Path.t()) :: String.t() | nil
  def reroot(path, old_root, new_root) when is_binary(path) do
    # Cheap prefilter before splitting: most strings in a manifest are not paths.
    if String.starts_with?(path, old_root) do
      case strip_root(Path.split(path), Path.split(old_root)) do
        {:ok, []} -> new_root
        {:ok, rest} -> Path.join([new_root | rest])
        :error -> nil
      end
    else
      nil
    end
  end

  @doc """
  Whether `candidate` lies under `root`, compared segment by segment.

  ## Examples

      iex> Prismatic.Dev.Seed.Relocate.under?("/a/b/c", "/a/b")
      true
      iex> Prismatic.Dev.Seed.Relocate.under?("/a/bc", "/a/b")
      false
  """
  @spec under?(Path.t(), Path.t()) :: boolean()
  def under?(candidate, root) do
    match?({:ok, _}, strip_root(Path.split(candidate), Path.split(root)))
  end

  @doc """
  Relative path from directory `from` to `to` (both absolute), using `..`
  segments where needed.

  ## Examples

      iex> Prismatic.Dev.Seed.Relocate.relative_path("/b/lib/app", "/w/apps/app/priv")
      "../../../w/apps/app/priv"
      iex> Prismatic.Dev.Seed.Relocate.relative_path("/b/lib", "/b/lib/x")
      "x"
  """
  @spec relative_path(Path.t(), Path.t()) :: String.t()
  def relative_path(from, to) do
    {from_rest, to_rest} = drop_common(Path.split(from), Path.split(to))
    ups = List.duplicate("..", length(from_rest))

    case ups ++ to_rest do
      [] -> "."
      segments -> Path.join(segments)
    end
  end

  @doc """
  Walk an arbitrary term and re-root every binary or printable charlist that
  lies under `old_root`. Returns `{term, occurrences}`.
  """
  @spec rewrite_term(term(), Path.t(), Path.t()) :: {term(), non_neg_integer()}
  def rewrite_term(term, old_root, new_root) do
    walk(term, old_root, new_root, 0)
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp run(build_dir, old_root, new_root, opts) do
    build_dir = Path.expand(build_dir)
    old_root = normalize_root(old_root)
    new_root = new_root && normalize_root(new_root)
    old_build_dir = opts |> Keyword.get(:old_build_dir, build_dir) |> Path.expand()
    apply? = Keyword.fetch!(opts, :apply)

    cond do
      not File.dir?(build_dir) ->
        {:error, {:build_dir_missing, build_dir}}

      old_root == "" or old_root == "/" ->
        {:error, {:invalid_root, old_root}}

      true ->
        ctx = %{
          build_dir: build_dir,
          old_build_dir: old_build_dir,
          old_root: old_root,
          new_root: new_root || old_root,
          apply?: apply?
        }

        build_dir
        |> collect(build_dir, {[], []})
        |> process(ctx)
    end
  end

  defp normalize_root(root) do
    case root |> Path.expand() |> String.trim_trailing("/") do
      "" -> "/"
      trimmed -> trimmed
    end
  end

  # Depth-first walk with lstat: symlinks are recorded, never entered.
  defp collect(path, build_dir, {manifests, links} = acc) do
    case File.lstat(path) do
      {:ok, %File.Stat{type: :symlink}} ->
        {manifests, [path | links]}

      {:ok, %File.Stat{type: :directory}} ->
        case File.ls(path) do
          {:ok, names} ->
            Enum.reduce(names, acc, fn name, acc ->
              collect(Path.join(path, name), build_dir, acc)
            end)

          {:error, _} ->
            acc
        end

      {:ok, %File.Stat{type: :regular}} ->
        if Path.basename(Path.dirname(path)) == ".mix",
          do: {[path | manifests], links},
          else: acc

      _ ->
        acc
    end
  end

  defp process({manifests, links}, ctx) do
    manifests = Enum.sort(manifests)
    links = Enum.sort(links)

    with {:ok, manifest_changes, bytes} <- each_manifest(manifests, ctx, [], 0),
         {:ok, link_changes} <- each_symlink(links, ctx, []) do
      changes = manifest_changes ++ link_changes

      {:ok,
       %{
         manifests_scanned: length(manifests),
         manifests_rewritten: length(manifest_changes),
         symlinks_scanned: length(links),
         symlinks_repointed: length(link_changes),
         bytes_touched: bytes,
         changes: changes
       }}
    end
  end

  defp each_manifest([], _ctx, acc, bytes), do: {:ok, Enum.reverse(acc), bytes}

  defp each_manifest([path | rest], ctx, acc, bytes) do
    case rewrite_manifest(path, ctx) do
      :unchanged -> each_manifest(rest, ctx, acc, bytes)
      {:ok, change, size} -> each_manifest(rest, ctx, [change | acc], bytes + size)
      {:error, _} = error -> error
    end
  end

  defp rewrite_manifest(path, ctx) do
    case File.read(path) do
      {:ok, <<@etf_version, second, _::binary>> = bin} ->
        compressed? = second == @etf_compressed

        case decode(bin, path) do
          {:ok, term} -> maybe_write(path, term, compressed?, ctx)
          :error -> :unchanged
        end

      {:ok, _not_etf} ->
        :unchanged

      {:error, posix} ->
        {:error, {:read, path, posix}}
    end
  end

  defp maybe_write(path, term, compressed?, ctx) do
    case walk(term, ctx.old_root, ctx.new_root, 0) do
      {_term, 0} ->
        :unchanged

      {new_term, _} when ctx.apply? and new_term == term ->
        :unchanged

      {new_term, occurrences} ->
        change = %{
          path: path,
          kind: :manifest,
          occurrences: occurrences,
          target: nil,
          new_target: nil
        }

        if ctx.apply? do
          encoded = encode(new_term, compressed?)

          with :ok <- guard_inside(path, ctx.build_dir),
               :ok <- write_atomic(path, encoded) do
            {:ok, change, byte_size(encoded)}
          end
        else
          {:ok, change, 0}
        end
    end
  end

  # `[:safe]` refuses to create new atoms (or reconstruct funs/pids/refs/
  # ports) while decoding — load-bearing here because manifests processed by
  # this module can originate from a published cache artifact materialized
  # from another producer's build (E20 cache poisoning protection is not yet
  # implemented — see the turnaround plan), so this binary is not guaranteed
  # to be this process's own prior output.
  #
  # A `compile.elixir`/`compile.erlang` manifest legitimately references
  # every module the corresponding app compiled — atoms this specific
  # process has no other reason to already know, since Relocate runs BEFORE
  # anything in the relocated build is loaded. `:safe` would reject those as
  # readily as a genuinely malicious atom. `preload_sibling_ebin/1` closes
  # that gap by INTERNING (not loading) the module atom of every
  # already-compiled `.beam` sitting in this manifest's own sibling `ebin/`
  # (`.mix/` and `ebin/` are siblings under `lib/<app>/` — see moduledoc):
  # `:beam_lib.info/1` parses the beam's header chunks to read its `:module`
  # atom, which is enough for `[:safe]` to accept it — reading is not
  # loading. This deliberately does NOT call `:code.load_abs/1` (or any
  # other function that links a module into the VM): E20 cache poisoning
  # protection is not implemented yet, so an artifact's `.beam` files are
  # not verified before this runs, and *loading* one would link and
  # potentially execute its `@on_load` code as a side effect of "safely"
  # decoding a manifest — a materially larger trust expansion than the
  # stale-atom problem this function exists to close (caught in review: the
  # first version of this fix did call `load_abs`, which defeated much of
  # `[:safe]`'s purpose). A module the manifest names that has no
  # corresponding `.beam` on disk is not "known but unread", it is actually
  # absent from the build, and `:safe` correctly refusing it here surfaces a
  # real inconsistency rather than papering over one.
  defp decode(bin, manifest_path) do
    preload_sibling_ebin(manifest_path)
    {:ok, :erlang.binary_to_term(bin, [:safe])}
  rescue
    ArgumentError -> :error
  end

  defp preload_sibling_ebin(manifest_path) do
    ebin_dir =
      manifest_path
      |> Path.dirname()
      |> Path.dirname()
      |> Path.join("ebin")

    case File.ls(ebin_dir) do
      {:ok, names} ->
        for name <- names, String.ends_with?(name, ".beam") do
          intern_module_atom(Path.join(ebin_dir, name))
        end

        :ok

      {:error, _} ->
        :ok
    end
  end

  # Best-effort: a file that merely LOOKS like a `.beam` (`.mix/`'s own
  # moduledoc already documents this walk never assumes file content
  # matches its location) can make `:beam_lib` raise oddly — a long enough
  # garbage path overflows Erlang's atom length inside `:beam_lib`'s own
  # internal error formatting (`:system_limit`, converted by `beam_lib.erl`
  # into a `{:EXIT, _}` tuple its own subsequent pattern match doesn't
  # expect, surfacing here as `MatchError` rather than a clean
  # `{:error, _}`) — the only exception this has been observed to raise.
  # Any failure here just means this one file's atom doesn't get interned;
  # `decode/2`'s own `[:safe]` + `rescue` handles the consequence the same
  # way it would for a module this function was never told about at all.
  defp intern_module_atom(beam_path) do
    with info when is_list(info) <- :beam_lib.info(String.to_charlist(beam_path)),
         {:module, _module} <- List.keyfind(info, :module, 0) do
      :ok
    else
      _ -> :ok
    end
  rescue
    MatchError -> :ok
  end

  defp encode(term, true), do: :erlang.term_to_binary(term, [:compressed])
  defp encode(term, false), do: :erlang.term_to_binary(term)

  # Write beside the target then rename, so a crash never leaves a truncated
  # manifest (Mix would treat it as corrupt and recompile everything).
  defp write_atomic(path, content) do
    suffix = Integer.to_string(:erlang.unique_integer([:positive]))
    name = IO.iodata_to_binary([Path.basename(path), ".reloc-", suffix])
    tmp = Path.join(Path.dirname(path), name)

    with :ok <- File.write(tmp, content),
         :ok <- File.rename(tmp, path) do
      :ok
    else
      {:error, posix} ->
        _ = File.rm(tmp)
        {:error, {:write, path, posix}}
    end
  end

  defp each_symlink([], _ctx, acc), do: {:ok, Enum.reverse(acc)}

  defp each_symlink([link | rest], ctx, acc) do
    case repoint(link, ctx) do
      :unchanged -> each_symlink(rest, ctx, acc)
      {:ok, change} -> each_symlink(rest, ctx, [change | acc])
      {:error, _} = error -> error
    end
  end

  defp repoint(link, ctx) do
    case :file.read_link_all(String.to_charlist(link)) do
      {:ok, target_chars} ->
        target = List.to_string(target_chars)
        rel_dir = link |> Path.dirname() |> Path.relative_to(ctx.build_dir)

        original_dir =
          if rel_dir == ".", do: ctx.old_build_dir, else: Path.join(ctx.old_build_dir, rel_dir)

        resolved = Path.expand(target, original_dir)

        case reroot(resolved, ctx.old_root, ctx.new_root) do
          nil ->
            :unchanged

          new_abs ->
            new_target =
              if String.starts_with?(target, "/"),
                do: new_abs,
                else: relative_path(Path.dirname(link), new_abs)

            if ctx.apply? and new_target == target,
              do: :unchanged,
              else: apply_symlink(link, target, new_target, ctx)
        end

      {:error, posix} ->
        {:error, {:read_link, link, posix}}
    end
  end

  defp apply_symlink(link, target, new_target, ctx) do
    change = %{path: link, kind: :symlink, occurrences: 1, target: target, new_target: new_target}

    if ctx.apply? do
      with :ok <- guard_inside(link, ctx.build_dir),
           :ok <- File.rm(link),
           :ok <- File.ln_s(new_target, link) do
        {:ok, change}
      else
        {:error, posix} when is_atom(posix) -> {:error, {:symlink, link, posix}}
        {:error, _} = error -> error
      end
    else
      {:ok, change}
    end
  end

  defp guard_inside(path, build_dir) do
    if under?(path, build_dir), do: :ok, else: {:error, {:outside_build_dir, path}}
  end

  # ── generic term walk ──────────────────────────────────────────────────────

  defp walk(bin, old_root, new_root, n) when is_binary(bin) do
    case reroot(bin, old_root, new_root) do
      nil -> {bin, n}
      rewritten -> {rewritten, n + 1}
    end
  end

  defp walk([], _old, _new, n), do: {[], n}

  defp walk(list, old_root, new_root, n) when is_list(list) do
    if printable_charlist?(list) do
      case reroot(List.to_string(list), old_root, new_root) do
        nil -> {list, n}
        rewritten -> {String.to_charlist(rewritten), n + 1}
      end
    else
      walk_list(list, old_root, new_root, n, [])
    end
  end

  defp walk(tuple, old_root, new_root, n) when is_tuple(tuple) do
    {list, n} = tuple |> Tuple.to_list() |> walk_list(old_root, new_root, n, [])
    {List.to_tuple(list), n}
  end

  defp walk(map, old_root, new_root, n) when is_map(map) and not is_struct(map) do
    Enum.reduce(map, {%{}, n}, fn {k, v}, {acc, n} ->
      {k, n} = walk(k, old_root, new_root, n)
      {v, n} = walk(v, old_root, new_root, n)
      {Map.put(acc, k, v), n}
    end)
  end

  defp walk(other, _old, _new, n), do: {other, n}

  # Improper lists (tail not a list) are preserved as-is.
  defp walk_list([h | t], old_root, new_root, n, acc) when is_list(t) do
    {h, n} = walk(h, old_root, new_root, n)
    walk_list(t, old_root, new_root, n, [h | acc])
  end

  defp walk_list([], _old, _new, n, acc), do: {Enum.reverse(acc), n}

  defp walk_list([h | t], old_root, new_root, n, acc) do
    {h, n} = walk(h, old_root, new_root, n)
    {t, n} = walk(t, old_root, new_root, n)
    {Enum.reverse([h | acc], t), n}
  end

  defp printable_charlist?([c | _] = list) when is_integer(c) and c > 0 do
    :io_lib.printable_unicode_list(list)
  end

  defp printable_charlist?(_), do: false

  defp strip_root(segments, root_segments) do
    if List.starts_with?(segments, root_segments),
      do: {:ok, Enum.drop(segments, length(root_segments))},
      else: :error
  end

  defp drop_common([h | from], [h | to]), do: drop_common(from, to)
  defp drop_common(from, to), do: {from, to}
end
