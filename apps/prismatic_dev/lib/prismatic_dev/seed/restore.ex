defmodule Prismatic.Dev.Seed.Restore do
  @moduledoc """
  Select → materialize → relocate → report, for the worktree at `repo_root`.

  The destination is the worktree's private build directory
  (`Prismatic.Dev.Seed.Provenance.build_dir/1`); an existing destination is
  refused unless `force: true`. After `Prismatic.Dev.Cache.restore/3` the
  manifests and symlinks are rewritten from `manifest.build_root` to the
  worktree root by `Prismatic.Dev.Seed.Relocate`, the outward symlinks
  detached at publish time are reattached by `Prismatic.Dev.Seed.Symlinks`,
  and a readiness record (E29 shape) is written to `<tmp_dir>/readiness.json`.

  Failure discipline: anything that goes wrong **after** materialization
  removes the partially restored directory and returns the error, so the
  worst outcome of a cache problem is a cold build — never a half-restored
  one that Mix would trust. A miss is not a failure: it returns
  `{:miss, report}` with the readiness record written as `"miss"`.
  """

  alias Prismatic.Dev.Cache
  alias Prismatic.Dev.Env
  alias Prismatic.Dev.Fingerprint
  alias Prismatic.Dev.Seed.{Event, Provenance, Relocate, Select, Symlinks}

  @schema "prismatic.dev.worktree-readiness/1"

  @typedoc "Restore report (also the content of `readiness.json`, minus the schema)."
  @type report :: %{
          schema: String.t(),
          worktree: %{id: String.t() | nil, path: Path.t(), branch: String.t()},
          base_sha: String.t(),
          tree_sha: String.t(),
          fingerprint: Provenance.summary(),
          cache: map(),
          build: %{
            private_path: Path.t(),
            ready: boolean(),
            expected_modules_to_compile: non_neg_integer() | nil
          },
          validation: %{reusable_nodes: non_neg_integer()},
          readiness_path: Path.t() | nil
        }

  @doc """
  Restore the best seed into the worktree's build directory.

  Options:

    * `:mix_env` — `:dev` (default) or `:test`
    * `:dest_dir` — override the destination build directory
    * `:tmp_dir` — override where `readiness.json` is written (default `env.tmp_dir`)
    * `:force` — replace an existing destination
    * `:strategy` — forwarded to `Prismatic.Dev.Cache.Materialize`
  """
  @spec restore(Path.t(), keyword()) :: {:ok, report()} | {:miss, report()} | {:error, term()}
  def restore(repo_root, opts \\ []) do
    mix_env = Keyword.get(opts, :mix_env, :dev)

    with {:ok, env} <- Env.resolve(cwd: repo_root, mix_env: mix_env),
         fp = Fingerprint.compute(env.repo_root, mix_env),
         dest =
           opts
           |> Keyword.get_lazy(:dest_dir, fn -> Provenance.build_dir(env) end)
           |> Path.expand(),
         :ok <- check_destination(dest, opts) do
      base = base_report(env, fp, dest, opts)

      case Select.select(env.repo_root, mix_env: mix_env, env: env, fingerprint: fp) do
        :miss ->
          report = put_cache(base, %{status: "miss", artifact: nil, reason: "no compatible seed"})
          {:miss, write_readiness(report)}

        {:ok, selection} ->
          materialize(selection, dest, base, env, opts)

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  @doc "The readiness schema identifier."
  @spec schema() :: String.t()
  def schema, do: @schema

  @doc "Path of the readiness record for a resolved environment (or an override)."
  @spec readiness_path(Env.t(), keyword()) :: Path.t()
  def readiness_path(%Env{} = env, opts \\ []) do
    opts |> Keyword.get(:tmp_dir, env.tmp_dir) |> Path.join("readiness.json")
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp check_destination(dest, opts) do
    cond do
      not File.exists?(dest) ->
        :ok

      Keyword.get(opts, :force, false) ->
        case File.rm_rf(dest) do
          {:ok, _} -> :ok
          {:error, posix, path} -> {:error, {:rm, path, posix}}
        end

      true ->
        {:error, {:destination_exists, dest}}
    end
  end

  defp materialize(selection, dest, base, env, opts) do
    started = System.monotonic_time(:millisecond)
    kind = Provenance.kind()
    restore_opts = Keyword.take(opts, [:strategy])

    with {:ok, %{manifest: manifest, materialize: mat}} <-
           Cache.restore(kind, selection.key, dest, restore_opts),
         {:ok, reloc} <- relocate(dest, manifest, env),
         ms = System.monotonic_time(:millisecond) - started,
         report =
           base
           |> put_cache(%{
             status: status(selection.reason),
             artifact: selection.key,
             reason: selection.explanation,
             partial: selection.partial,
             materialization: Atom.to_string(mat.strategy),
             materialization_ms: ms,
             relocation:
               Map.take(reloc, [
                 :manifests_rewritten,
                 :symlinks_repointed,
                 :symlinks_reattached,
                 :bytes_touched
               ])
           })
           |> put_in([:build, :ready], true)
           |> put_in(
             [:build, :expected_modules_to_compile],
             if(selection.reason == :exact, do: 0, else: nil)
           ),
         {:ok, report} <- write_readiness_checked(report) do
      Event.emit("cache.restore", %{
        kind: kind,
        key: selection.key,
        status: status(selection.reason),
        dest: dest,
        materialization: mat.strategy,
        materialization_ms: ms,
        manifests_rewritten: reloc.manifests_rewritten,
        symlinks_repointed: reloc.symlinks_repointed,
        symlinks_reattached: reloc.symlinks_reattached
      })

      {:ok, report}
    else
      {:error, reason} ->
        _ = File.rm_rf(dest)
        {:error, reason}
    end
  end

  defp relocate(dest, manifest, env) do
    case manifest.build_root do
      nil ->
        {:error, {:manifest_without_build_root, manifest.key}}

      old_root ->
        old_build_dir = (manifest.seed && manifest.seed.build_dir) || dest

        with {:ok, reloc} <-
               Relocate.relocate(dest, old_root, env.repo_root, old_build_dir: old_build_dir),
             {:ok, reattached} <- Symlinks.reattach(dest, old_root, env.repo_root, old_build_dir) do
          reloc = Map.put(reloc, :symlinks_reattached, reattached)

          Event.emit("build.relocate", %{
            build_dir: dest,
            old_root: old_root,
            new_root: env.repo_root,
            manifests_rewritten: reloc.manifests_rewritten,
            symlinks_repointed: reloc.symlinks_repointed,
            symlinks_reattached: reattached,
            bytes_touched: reloc.bytes_touched
          })

          {:ok, reloc}
        end
    end
  end

  defp base_report(env, fp, dest, opts) do
    s = Provenance.summary(fp)

    %{
      schema: @schema,
      worktree: %{id: env.worktree_id, path: env.repo_root, branch: env.branch},
      base_sha: env.head_sha,
      tree_sha: s.tree,
      fingerprint: %{
        version: fp.version,
        key: s.key,
        build_seed_key: s.build_seed_key,
        toolchain: s.toolchain_fingerprint,
        deps: s.dependency_fingerprint,
        compile_config: s.compile_config_fingerprint,
        project: s.project_fingerprint,
        source_tree: s.tree
      },
      cache: %{
        status: "miss",
        artifact: nil,
        reason: nil,
        materialization: "none",
        materialization_ms: 0
      },
      build: %{private_path: dest, ready: false, expected_modules_to_compile: nil},
      validation: %{reusable_nodes: 0},
      readiness_path: readiness_path(env, opts)
    }
  end

  defp put_cache(report, fields), do: Map.update!(report, :cache, &Map.merge(&1, fields))

  defp status(:exact), do: "hit"
  defp status(:ancestor), do: "ancestor"
  defp status(:deps_only), do: "deps-only"

  defp write_readiness_checked(report) do
    case write_readiness(report) do
      %{readiness_error: reason} -> {:error, {:readiness_write, reason}}
      written -> {:ok, written}
    end
  end

  # Best effort on a miss (there is nothing to roll back); checked on a hit.
  defp write_readiness(%{readiness_path: path} = report) do
    json = report |> Map.delete(:readiness_path) |> JSON.encode!()

    with :ok <- File.mkdir_p(Path.dirname(path)),
         :ok <- File.write(path, json) do
      report
    else
      {:error, posix} -> Map.put(report, :readiness_error, posix)
    end
  end
end
