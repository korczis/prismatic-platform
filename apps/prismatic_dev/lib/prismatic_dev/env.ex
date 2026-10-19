defmodule Prismatic.Dev.Env do
  @moduledoc """
  Canonical worktree environment resolution (EPIC 2 of the tooling
  consolidation program).

  Everything here is derived from **git and the worktree registry**
  (`<main_root>/.claude/worktrees/active/*.json`) — never from inherited
  environment variables such as `MIX_BUILD_PATH`. That is the defect this
  module closes: a commit made from a shell that had not sourced
  `scripts/worktree-env.sh` used to get a second cold `_build` because the
  only owner of the layout was the shell environment. Elixir is now the owner;
  `scripts/wt/operations.sh` (`wt env`) becomes a facade over `to_exports/1`.

  The layout reproduces `wt_env` bit-for-bit:

    * `tmp_dir`      = `<main_root>/tmp/worktrees/<worktree_id>`
    * `log_dir`      = `<tmp_dir>/logs`
    * `cache_dir`    = `<tmp_dir>/cache`
    * `build_path`   = `<tmp_dir>/_build` — a build **root**, exported as
      `MIX_BUILD_ROOT`; Mix appends the environment, so dev and test compile
      into `<build_path>/dev` and `<build_path>/test`
    * `phx_port`     = `4100 + fnv1a32(id) rem 800`
    * `live_reload_port` = `5100 + fnv1a32(id) rem 800`
    * `test_db_suffix`   = `"_" <> id` with non-alphanumerics replaced by `_`,
      truncated to 32 characters

  When resolved from the main repository root (`worktree_id == nil`) the
  build path is the plain `<repo_root>/_build` and no ports/suffix are
  assigned — exactly as a shell without `worktree-env.sh` behaves there.

  `MIX_BUILD_PATH` is never exported (#2077). Mix treats it as the final
  build directory and does not append the environment, so every env shared
  one `lib/` tree: a dev compile left `prismatic_web.app` listing the
  dev-only `phoenix_live_reload`, and the next `MIX_ENV=test mix test` in the
  same tree failed with "could not find application file:
  phoenix_live_reload.app". Mix also ignores `MIX_BUILD_ROOT` whenever
  `MIX_BUILD_PATH` is set, which is why `scripts/worktree-env.sh` and
  `scripts/dev/prismatic-dev` unset an inherited one.

  All git calls go through `System.cmd/3` with
  `Prismatic.Dev.Validation.GitEnv.scrubbed/0` (#1929 leak class).
  """

  require Logger

  alias Prismatic.Dev.Validation.GitEnv

  @port_phx_base 4100
  @port_phx_range 800
  @port_lr_base 5100
  @port_lr_range 800
  @fnv_offset 2_166_136_261
  @fnv_prime 16_777_619
  @db_suffix_max 32

  @enforce_keys [:repo_root, :main_root, :branch, :head_sha, :build_path, :deps_path, :mix_env]
  defstruct repo_root: nil,
            main_root: nil,
            worktree_id: nil,
            branch: nil,
            head_sha: nil,
            base_sha: nil,
            build_path: nil,
            deps_path: nil,
            tmp_dir: nil,
            log_dir: nil,
            cache_dir: nil,
            phx_port: nil,
            live_reload_port: nil,
            test_db_suffix: nil,
            mix_env: nil

  @typedoc "Resolved worktree environment."
  @type t :: %__MODULE__{
          repo_root: String.t(),
          main_root: String.t(),
          worktree_id: String.t() | nil,
          branch: String.t(),
          head_sha: String.t(),
          base_sha: String.t() | nil,
          build_path: String.t(),
          deps_path: String.t(),
          tmp_dir: String.t(),
          log_dir: String.t(),
          cache_dir: String.t(),
          phx_port: pos_integer() | nil,
          live_reload_port: pos_integer() | nil,
          test_db_suffix: String.t() | nil,
          mix_env: atom()
        }

  @doc """
  Resolve the environment for the worktree containing `opts[:cwd]`
  (default: the current working directory).

  Options:

    * `:cwd` — directory inside the git worktree to resolve
    * `:mix_env` — the Mix environment to report (default: `Mix.env()` when
      Mix is loaded, `:dev` otherwise)

  Returns `{:error, reason}` when `cwd` is not inside a git repository.
  """
  @spec resolve(keyword()) :: {:ok, t()} | {:error, String.t()}
  def resolve(opts \\ []) do
    cwd = opts |> Keyword.get(:cwd, File.cwd!()) |> Path.expand()
    mix_env = Keyword.get_lazy(opts, :mix_env, &default_mix_env/0)

    with {:ok, repo_root} <- git(cwd, ["rev-parse", "--show-toplevel"]),
         {:ok, common_dir} <- git(cwd, ["rev-parse", "--git-common-dir"]),
         {:ok, branch} <- branch(cwd),
         {:ok, head_sha} <- head_sha(cwd) do
      repo_root = canonical(repo_root)
      # `--git-common-dir` is relative to the directory git ran in (`cwd`),
      # not to the toplevel: from `apps/prismatic_dev` in a main checkout it
      # prints `../../.git`. Expanding against `repo_root` walked two levels
      # above the repository and invented a foreign main root.
      main_root = common_dir |> Path.expand(cwd) |> Path.dirname() |> canonical()
      registry = registry_entry(main_root, repo_root)
      worktree_id = worktree_id(main_root, repo_root, registry)

      {:ok,
       build(%{
         repo_root: repo_root,
         main_root: main_root,
         worktree_id: worktree_id,
         branch: branch,
         head_sha: head_sha,
         base_sha: registry && registry["base_commit"],
         mix_env: mix_env
       })}
    end
  end

  @doc """
  The `KEY=value` lines `wt env --export` prints (without the `export ` prefix),
  in the same order, so the bash facade can delegate verbatim.

  For the main root (no worktree id) only `MIX_BUILD_ROOT` is emitted: the
  other variables have no worktree to describe. `MIX_BUILD_ROOT` (never
  `MIX_BUILD_PATH`) keeps one build tree per Mix environment.

  ## Examples

      iex> env = %Prismatic.Dev.Env{
      ...>   repo_root: "/r", main_root: "/r", branch: "main", head_sha: "abc",
      ...>   build_path: "/r/_build", deps_path: "/r/deps", mix_env: :dev
      ...> }
      iex> Prismatic.Dev.Env.to_exports(env)
      ["MIX_BUILD_ROOT=/r/_build"]
  """
  @spec to_exports(t()) :: [String.t()]
  def to_exports(%__MODULE__{worktree_id: nil} = env) do
    ["MIX_BUILD_ROOT=#{env.build_path}"]
  end

  def to_exports(%__MODULE__{} = env) do
    [
      "PRISMATIC_WORKTREE_ID=#{env.worktree_id}",
      "PRISMATIC_WORKTREE_PATH=#{env.repo_root}",
      "PRISMATIC_WORKTREE_BRANCH=#{env.branch}",
      "PRISMATIC_LOG_DIR=#{env.log_dir}",
      "PRISMATIC_TMP_DIR=#{env.tmp_dir}",
      "PRISMATIC_CACHE_DIR=#{env.cache_dir}",
      "PRISMATIC_TEST_DB_SUFFIX=#{env.test_db_suffix}",
      "MIX_TEST_PARTITION=#{env.test_db_suffix}",
      "MIX_BUILD_ROOT=#{env.build_path}",
      "PORT=#{env.phx_port}",
      "PHX_PORT=#{env.phx_port}",
      "LIVE_RELOAD_PORT=#{env.live_reload_port}"
    ]
  end

  @doc """
  Plain map view of the struct (for JSON output).
  """
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = env) do
    env |> Map.from_struct() |> Map.update!(:mix_env, &Atom.to_string/1)
  end

  @doc """
  FNV-1a 32-bit hash — bit-for-bit port of `_wt_hash_uint` in
  `scripts/wt/lib.sh`. Hashes the raw bytes of the id.

  ## Examples

      iex> Prismatic.Dev.Env.hash_uint("")
      2166136261
      iex> Prismatic.Dev.Env.hash_uint("some-id")
      3904320601
  """
  @spec hash_uint(String.t()) :: non_neg_integer()
  def hash_uint(id) when is_binary(id) do
    for <<byte <- id>>, reduce: @fnv_offset do
      hash -> Bitwise.band(Bitwise.bxor(hash, byte) * @fnv_prime, 0xFFFFFFFF)
    end
  end

  @doc """
  Phoenix port for a worktree id — port of `wt_port_phx`.

  ## Examples

      iex> Prismatic.Dev.Env.phx_port("some-id")
      4701
  """
  @spec phx_port(String.t()) :: pos_integer()
  def phx_port(id), do: @port_phx_base + rem(hash_uint(id), @port_phx_range)

  @doc """
  Live-reload port for a worktree id — port of `wt_port_live_reload`.

  ## Examples

      iex> Prismatic.Dev.Env.live_reload_port("some-id")
      5701
  """
  @spec live_reload_port(String.t()) :: pos_integer()
  def live_reload_port(id), do: @port_lr_base + rem(hash_uint(id), @port_lr_range)

  @doc """
  Test database suffix — port of `wt_env`'s
  `"_$(printf '%s' "$id" | tr -c 'a-zA-Z0-9' '_' | cut -c1-32)"`.

  ## Examples

      iex> Prismatic.Dev.Env.test_db_suffix("claude-x.y")
      "_claude_x_y"
      iex> Prismatic.Dev.Env.test_db_suffix(String.duplicate("a", 40))
      "_" <> String.duplicate("a", 32)
  """
  @spec test_db_suffix(String.t()) :: String.t()
  def test_db_suffix(id) when is_binary(id) do
    sanitized =
      id
      |> String.replace(~r/[^a-zA-Z0-9]/, "_")
      |> String.slice(0, @db_suffix_max)

    "_" <> sanitized
  end

  @doc """
  Build the struct from already-resolved identity facts (pure; used by
  `resolve/1` and by tests that want to bypass git).
  """
  @spec build(%{
          required(:repo_root) => String.t(),
          required(:main_root) => String.t(),
          required(:branch) => String.t(),
          required(:head_sha) => String.t(),
          required(:mix_env) => atom(),
          optional(:worktree_id) => String.t() | nil,
          optional(:base_sha) => String.t() | nil
        }) :: t()
  def build(%{repo_root: repo_root, main_root: main_root} = facts) do
    worktree_id = Map.get(facts, :worktree_id)

    layout =
      case worktree_id do
        nil ->
          tmp_dir = Path.join(repo_root, "tmp")

          %{
            build_path: Path.join(repo_root, "_build"),
            tmp_dir: tmp_dir,
            log_dir: Path.join(tmp_dir, "logs"),
            cache_dir: Path.join(tmp_dir, "cache"),
            phx_port: nil,
            live_reload_port: nil,
            test_db_suffix: nil
          }

        id ->
          tmp_dir = Path.join([main_root, "tmp", "worktrees", id])

          %{
            build_path: Path.join(tmp_dir, "_build"),
            tmp_dir: tmp_dir,
            log_dir: Path.join(tmp_dir, "logs"),
            cache_dir: Path.join(tmp_dir, "cache"),
            phx_port: phx_port(id),
            live_reload_port: live_reload_port(id),
            test_db_suffix: test_db_suffix(id)
          }
      end

    struct!(
      __MODULE__,
      facts
      |> Map.take([:repo_root, :main_root, :worktree_id, :branch, :head_sha, :base_sha, :mix_env])
      |> Map.put(:deps_path, Path.join(repo_root, "deps"))
      |> Map.merge(layout)
    )
  end

  @doc """
  Locate the registry entry whose `path` canonicalizes to `repo_root`.
  Returns the decoded JSON map or `nil`.

  AI-review P1: a malformed registry file (bad JSON, or valid JSON missing
  the `path` key) used to fall through the same `else -> nil` branch as an
  entry that legitimately doesn't match this `repo_root` — silently treating
  "this file is corrupt" the same as "keep looking, nothing to see here".
  A corrupt entry is worth a warning: it means `wt-new`/`wt-claim` wrote (or
  something else touched) a registry file this reader can no longer parse,
  and the caller silently falls back to `Path.basename(repo_root)` for the
  worktree id (see `worktree_id/3`) instead of the registry's real one.
  """
  @spec registry_entry(String.t(), String.t()) :: map() | nil
  def registry_entry(main_root, repo_root) do
    active_dir = Path.join([main_root, ".claude", "worktrees", "active"])

    active_dir
    |> Path.join("*.json")
    |> Path.wildcard()
    |> Enum.sort()
    |> Enum.find_value(&registry_entry_match(&1, repo_root))
  end

  defp registry_entry_match(file, repo_root) do
    with {:ok, body} <- File.read(file),
         {:ok, decoded} <- decode_registry_entry(file, body),
         %{"path" => path} = entry when is_binary(path) <- decoded do
      if canonical(path) == repo_root, do: entry, else: nil
    else
      _ -> nil
    end
  end

  defp decode_registry_entry(file, body) do
    case JSON.decode(body) do
      {:ok, decoded} ->
        {:ok, decoded}

      {:error, reason} ->
        Logger.warning(
          "worktree registry entry #{file} is not valid JSON, skipping: #{inspect(reason)}"
        )

        :error
    end
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp worktree_id(main_root, repo_root, registry) do
    cond do
      main_root == repo_root -> nil
      is_map(registry) and is_binary(registry["id"]) -> registry["id"]
      true -> Path.basename(repo_root)
    end
  end

  defp branch(cwd) do
    case git(cwd, ["symbolic-ref", "--short", "-q", "HEAD"]) do
      {:ok, branch} -> {:ok, branch}
      # Detached HEAD: report it the way `git branch --show-current` would,
      # but never fail resolution over it.
      {:error, _} -> {:ok, "HEAD"}
    end
  end

  defp head_sha(cwd) do
    case git(cwd, ["rev-parse", "--verify", "-q", "HEAD"]) do
      {:ok, sha} -> {:ok, sha}
      # Unborn branch (fresh `git init`): there is no commit yet.
      {:error, _} -> {:ok, ""}
    end
  end

  defp git(cwd, args) do
    case System.cmd("git", args, cd: cwd, env: GitEnv.scrubbed(), stderr_to_stdout: true) do
      {out, 0} -> {:ok, String.trim(out)}
      {out, code} -> {:error, "git #{Enum.join(args, " ")} failed (#{code}): #{String.trim(out)}"}
    end
  rescue
    e in ErlangError -> {:error, "git unavailable: #{Exception.message(e)}"}
  end

  # Mirrors `_wt_canon`: resolve symlinks (macOS /var ↔ /private/var) for
  # directories that exist; leave non-existent paths as-is (expanded).
  defp canonical(path) do
    expanded = Path.expand(path)

    if File.dir?(expanded) do
      case System.cmd("pwd", ["-P"], cd: expanded, env: []) do
        {out, 0} -> String.trim(out)
        _ -> expanded
      end
    else
      expanded
    end
  end

  defp default_mix_env do
    if Code.ensure_loaded?(Mix) and function_exported?(Mix, :env, 0), do: Mix.env(), else: :dev
  end
end
