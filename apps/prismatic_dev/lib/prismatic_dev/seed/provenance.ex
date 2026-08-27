defmodule Prismatic.Dev.Seed.Provenance do
  @moduledoc """
  Bridges the fingerprint layer and the artifact manifest for build seeds.

  A build seed is published under `Fingerprint.key/0` — the **full** key,
  source tree included — so that seeds produced from different commits on the
  same baseline coexist in the store. The baseline identity
  (`Fingerprint.build_seed_key/1`) is recorded in the manifest's `seed`
  section and drives `Prismatic.Dev.Seed.Select`.

  Also owns the build-directory layout rule, derived from
  `Prismatic.Dev.Env` and never from inherited environment variables:

    * a linked worktree (`worktree_id != nil`) builds through `MIX_BUILD_PATH`,
      which Mix treats as the env-specific directory — the seed dir is
      `env.build_path` itself (`<tmp>/_build/lib/...`);
    * the main root builds with the default layout — the seed dir is
      `<env.build_path>/<mix_env>`.
  """

  alias Prismatic.Dev.Cache.Manifest
  alias Prismatic.Dev.Env
  alias Prismatic.Dev.Fingerprint
  alias Prismatic.Dev.Validation.GitEnv

  @kind "beam-build-seed"
  @absent "none"

  @typedoc "Hashed component summary, one 64-hex digest (or `\"none\"`) per component."
  @type summary :: %{
          toolchain_fingerprint: String.t(),
          dependency_fingerprint: String.t(),
          compile_config_fingerprint: String.t(),
          project_fingerprint: String.t(),
          tree: String.t(),
          mix_env: String.t(),
          build_seed_key: String.t(),
          key: String.t()
        }

  @doc "Artifact kind used for build seeds."
  @spec kind() :: String.t()
  def kind, do: @kind

  @doc """
  Hash every fingerprint component into the manifest's string form.

  Scalars that are already digests are kept; structured components
  (`toolchain`, `compile_config`) are hashed over their canonical encoding;
  `nil` becomes `"none"` so the manifest validator's non-empty rule holds.
  """
  @spec summary(Fingerprint.t()) :: summary()
  def summary(%Fingerprint{components: c} = fp) do
    %{
      toolchain_fingerprint: digest(Map.get(c, :toolchain)),
      dependency_fingerprint: digest(Map.get(c, :dependencies)),
      compile_config_fingerprint: digest(get_in(c, [:compile_config, :hash])),
      project_fingerprint: digest(Map.get(c, :project)),
      tree: digest(get_in(c, [:source_tree, :tree])),
      mix_env: to_string(Map.get(c, :mix_env, "dev")),
      build_seed_key: Fingerprint.build_seed_key(fp),
      key: fp.key
    }
  end

  @doc """
  Manifest fields for publishing a seed produced in `env` from `fp`.

  Options: `:repository` (defaults to the `origin` URL or the main root
  path), `:level` (trust level, default `LOCAL_UNVERIFIED`), `:context`
  (`"local"` | `"ci"`, default `"local"`), `:build_dir` (required).
  """
  @spec manifest_fields(Fingerprint.t(), Env.t(), keyword()) :: map()
  def manifest_fields(%Fingerprint{} = fp, %Env{} = env, opts) do
    s = summary(fp)

    %{
      source: %{
        repository: Keyword.get_lazy(opts, :repository, fn -> repository(env) end),
        base_sha: non_empty(env.head_sha, @absent),
        tree: s.tree
      },
      environment: %{
        mix_env: s.mix_env,
        toolchain_fingerprint: s.toolchain_fingerprint,
        dependency_fingerprint: s.dependency_fingerprint,
        compile_config_fingerprint: s.compile_config_fingerprint
      },
      producer: %{
        context: Keyword.get(opts, :context, "local"),
        validation_level: Keyword.get(opts, :level, "LOCAL_UNVERIFIED")
      },
      build_root: env.repo_root,
      seed: %{
        build_dir: Keyword.fetch!(opts, :build_dir),
        build_seed_key: s.build_seed_key,
        project_fingerprint: s.project_fingerprint
      }
    }
  end

  @doc """
  The summary recorded in a manifest, in the same shape as `summary/1`, so
  the two can be diffed component by component. `nil` when the manifest has
  no seed section.
  """
  @spec manifest_summary(Manifest.t()) :: summary() | nil
  def manifest_summary(%Manifest{seed: nil}), do: nil

  def manifest_summary(%Manifest{} = m) do
    %{
      toolchain_fingerprint: m.environment.toolchain_fingerprint,
      dependency_fingerprint: m.environment.dependency_fingerprint,
      compile_config_fingerprint: m.environment.compile_config_fingerprint,
      project_fingerprint: m.seed.project_fingerprint,
      tree: m.source.tree,
      mix_env: m.environment.mix_env,
      build_seed_key: m.seed.build_seed_key,
      key: m.key
    }
  end

  @doc """
  A digest-level `Fingerprint` built from a summary, so `Fingerprint.diff/2`
  can compare a live fingerprint with a recorded one.
  """
  @spec as_fingerprint(summary()) :: Fingerprint.t()
  def as_fingerprint(s) do
    Fingerprint.from_components(%{
      toolchain: s.toolchain_fingerprint,
      dependencies: s.dependency_fingerprint,
      compile_config: s.compile_config_fingerprint,
      project: s.project_fingerprint,
      source_tree: s.tree,
      mix_env: s.mix_env
    })
  end

  @doc """
  The directory Mix writes `lib/` into for `env` (see the module doc).

  ## Examples

      iex> env = %Prismatic.Dev.Env{
      ...>   repo_root: "/r", main_root: "/r", branch: "main", head_sha: "abc",
      ...>   build_path: "/r/_build", deps_path: "/r/deps", mix_env: :dev
      ...> }
      iex> Prismatic.Dev.Seed.Provenance.build_dir(env)
      "/r/_build/dev"
      iex> Prismatic.Dev.Seed.Provenance.build_dir(%{env | worktree_id: "wt", build_path: "/m/tmp/worktrees/wt/_build"})
      "/m/tmp/worktrees/wt/_build"
  """
  @spec build_dir(Env.t()) :: Path.t()
  def build_dir(%Env{worktree_id: nil} = env),
    do: Path.join(env.build_path, to_string(env.mix_env))

  def build_dir(%Env{} = env), do: env.build_path

  @doc "Whether `dir` looks like a Mix build directory (has a `lib/` subdir)."
  @spec build_dir?(Path.t()) :: boolean()
  def build_dir?(dir), do: File.dir?(Path.join(dir, "lib"))

  @doc """
  Repository identity for the manifest: the `origin` URL when configured,
  otherwise the main root path.
  """
  @spec repository(Env.t()) :: String.t()
  def repository(%Env{} = env) do
    case git(env.repo_root, ["remote", "get-url", "origin"]) do
      {:ok, url} when url != "" -> url
      _ -> env.main_root
    end
  end

  @doc "Whether `ancestor` is an ancestor of (or equal to) `descendant` in `repo_root`."
  @spec ancestor?(Path.t(), String.t(), String.t()) :: boolean()
  def ancestor?(repo_root, ancestor, descendant) do
    sha?(ancestor) and sha?(descendant) and
      match?({:ok, _}, git(repo_root, ["merge-base", "--is-ancestor", ancestor, descendant]))
  end

  @doc "Number of commits in `ancestor..descendant`; `nil` when git cannot tell."
  @spec distance(Path.t(), String.t(), String.t()) :: non_neg_integer() | nil
  def distance(repo_root, ancestor, descendant) do
    with true <- sha?(ancestor) and sha?(descendant),
         {:ok, out} <-
           git(repo_root, [
             "rev-list",
             "--count",
             [ancestor, "..", descendant] |> IO.iodata_to_binary()
           ]),
         {n, ""} <- Integer.parse(out) do
      n
    else
      _ -> nil
    end
  end

  @doc """
  Digest form of a component: hex digests (sha1 tree ids, sha256 hashes) are
  kept verbatim, `nil` becomes `"none"`, anything else is sha256-hashed over
  its canonical encoding.

  ## Examples

      iex> Prismatic.Dev.Seed.Provenance.digest(nil)
      "none"
      iex> Prismatic.Dev.Seed.Provenance.digest(String.duplicate("ab", 20))
      String.duplicate("ab", 20)
  """
  @spec digest(term()) :: String.t()
  def digest(nil), do: @absent

  def digest(value) when is_binary(value) do
    if Regex.match?(~r/^[a-f0-9]{40}$|^[a-f0-9]{64}$/, value),
      do: value,
      else: value |> Fingerprint.canonical() |> Fingerprint.sha256()
  end

  def digest(value), do: value |> Fingerprint.canonical() |> Fingerprint.sha256()

  # ── internals ──────────────────────────────────────────────────────────────

  defp non_empty("", default), do: default
  defp non_empty(nil, default), do: default
  defp non_empty(value, _default), do: value

  defp sha?(value), do: is_binary(value) and Regex.match?(~r/^[a-f0-9]{7,64}$/, value)

  defp git(cwd, args) do
    case System.cmd("git", args, cd: cwd, env: GitEnv.scrubbed(), stderr_to_stdout: true) do
      {out, 0} -> {:ok, String.trim(out)}
      {out, code} -> {:error, {code, String.trim(out)}}
    end
  rescue
    e in ErlangError -> {:error, {:git_unavailable, Exception.message(e)}}
  end
end
