defmodule Prismatic.Dev.Seed.Publish do
  @moduledoc """
  Publish a compiled build directory as a `beam-build-seed` artifact.

  The key is the full `Prismatic.Dev.Fingerprint` key of the worktree at
  publish time; the manifest records the baseline (`seed.build_seed_key`),
  the worktree root the build was produced under (`build_root`, needed by
  `Prismatic.Dev.Seed.Relocate`) and the build directory itself
  (`seed.build_dir`).

  A dirty tree is refused unless `allow_dirty: true`: the fingerprint of a
  dirty tree includes the diff hash, so the seed would only ever be an exact
  hit for that very diff, and its `base_sha` would overstate what it contains.

  The build is first staged (clonefile/reflink/copy) so that symlinks leaving
  the build directory can be detached into the `.prismatic-seed/symlinks.json`
  sidecar (`Prismatic.Dev.Seed.Symlinks`) — the store refuses escaping
  symlinks, and a restore re-creates them re-rooted.

  Publishing is single-flight per key through the store's install lock
  (`Prismatic.Dev.Cache.Store.install/3` serialises publishers per key); a
  second publisher that finds the artifact already present gets
  `{:ok, :already_published}`. Taking the key lock here as well would
  deadlock against that install lock, so this module never locks itself.
  """

  alias Prismatic.Dev.Cache
  alias Prismatic.Dev.Cache.{Layout, Manifest, Materialize}
  alias Prismatic.Dev.Env
  alias Prismatic.Dev.Fingerprint
  alias Prismatic.Dev.Seed.{Event, Provenance, Symlinks}

  @typedoc "Publish outcome."
  @type result :: %{
          key: String.t(),
          build_seed_key: String.t(),
          build_dir: Path.t(),
          manifest: Manifest.t() | :already_published,
          detached_symlinks: non_neg_integer(),
          duration_ms: non_neg_integer()
        }

  @doc """
  Publish the build of the worktree at `repo_root`.

  Options:

    * `:mix_env` — `:dev` (default) or `:test`
    * `:build_dir` — override the build directory (default from
      `Prismatic.Dev.Seed.Provenance.build_dir/1`)
    * `:allow_dirty` — publish even when `git diff HEAD` is non-empty
    * `:level`, `:context`, `:repository` — manifest producer/source fields
    * `:lock_timeout_ms` — how long to wait for the store's per-key install
      lock before giving up with `{:error, {:lock, :timeout}}` (default is
      `Prismatic.Dev.Cache.Store`'s own default, currently 60 s)
  """
  @spec publish(Path.t(), keyword()) :: {:ok, result()} | {:error, term()}
  def publish(repo_root, opts \\ []) do
    started = System.monotonic_time(:millisecond)
    mix_env = Keyword.get(opts, :mix_env, :dev)

    with {:ok, env} <- Env.resolve(cwd: repo_root, mix_env: mix_env),
         fp = Fingerprint.compute(env.repo_root, mix_env),
         :ok <- check_clean(fp, opts),
         {:ok, build_dir} <- build_dir(env, opts) do
      key = fp.key
      kind = Provenance.kind()
      fields = Provenance.manifest_fields(fp, env, Keyword.put(opts, :build_dir, build_dir))

      case stage_and_publish(kind, key, build_dir, fields, opts) do
        {:ok, outcome, detached} ->
          duration = System.monotonic_time(:millisecond) - started

          Event.emit("cache.publish", %{
            kind: kind,
            key: key,
            build_seed_key: Fingerprint.build_seed_key(fp),
            build_root: env.repo_root,
            build_dir: build_dir,
            mix_env: mix_env,
            outcome:
              if(outcome == :already_published, do: "already_published", else: "published"),
            detached_symlinks: detached,
            duration_ms: duration
          })

          {:ok,
           %{
             key: key,
             build_seed_key: Fingerprint.build_seed_key(fp),
             build_dir: build_dir,
             manifest: outcome,
             detached_symlinks: detached,
             duration_ms: duration
           }}

        {:error, reason} ->
          {:error, reason}
      end
    end
  end

  # ── internals ──────────────────────────────────────────────────────────────

  # The artifact may have appeared since the caller decided to publish: skip
  # the (expensive) staging copy in that case. Store.install/4 makes the
  # final call under its key lock, honouring `:lock_timeout_ms` from `opts`.
  defp stage_and_publish(kind, key, build_dir, fields, opts) do
    if File.dir?(Layout.artifact_dir(kind, key)) do
      {:ok, :already_published, 0}
    else
      stage = Layout.new_tmp_path("seed-stage")
      lock_opts = Keyword.take(opts, [:lock_timeout_ms])

      result =
        with :ok <- Layout.ensure(),
             {:ok, _report} <- Materialize.materialize(build_dir, stage),
             {:ok, detached} <- Symlinks.detach(stage, build_dir),
             {:ok, outcome} <- Cache.publish(kind, key, stage, fields, lock_opts) do
          {:ok, outcome, detached}
        end

      _ = File.rm_rf(stage)
      result
    end
  end

  defp check_clean(%Fingerprint{components: c}, opts) do
    dirty? = get_in(c, [:source_tree, :dirty?]) == true

    if dirty? and not Keyword.get(opts, :allow_dirty, false),
      do: {:error, :dirty_tree},
      else: :ok
  end

  defp build_dir(env, opts) do
    dir =
      opts |> Keyword.get_lazy(:build_dir, fn -> Provenance.build_dir(env) end) |> Path.expand()

    if Provenance.build_dir?(dir),
      do: {:ok, dir},
      else: {:error, {:build_missing, dir}}
  end
end
