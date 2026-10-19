defmodule Prismatic.Dev.Fingerprint do
  @moduledoc """
  Versioned build fingerprint (EPIC 2 of the tooling consolidation program).

  A fingerprint answers one question deterministically: *"is this build input
  identical to that one?"* It is composed of named components, each hashed on
  its own so `--explain` can show **which** input moved:

    * `toolchain`      — OS, architecture, OTP/ERTS/Elixir versions, `cc` and
      `rustc` versions when present on `PATH`
    * `dependencies`   — sha256 of `mix.lock`
    * `compile_config` — sha256 over the compile-time config closure:
      `config/config.exs` plus every file reached through literal
      `import_config` calls (recursively; `"\#{config_env()}.exs"` expanded for
      the requested Mix env), **excluding** `config/runtime.exs`
    * `project`        — sha256 over root `mix.exs` and every `apps/*/mix.exs`
    * `source_tree`    — git tree id of `HEAD`, combined with a hash of
      `git diff HEAD` when the working tree is dirty
    * `mix_env`        — the Mix environment

  `key` is the sha256 of a canonical serialisation of the components (sorted
  keys, no timestamps, no absolute paths). `build_seed_key/1` is the same key
  computed over everything **except** `source_tree` — it identifies a reusable
  compiled baseline, while `source_tree` identifies the exact tree on top.

  `@algorithm_version` is part of every key; bump it whenever the component
  set, the serialisation, or the build layout the keyed artifacts come from
  changes.

  Version history:

    * `1` — initial key.
    * `2` — worktree builds moved from one flat tree per worktree
      (`MIX_BUILD_PATH=<tmp>/_build`, every Mix env in one `lib/`) to one
      tree per env (`MIX_BUILD_ROOT=<tmp>/_build` → `<tmp>/_build/<env>`,
      #2077). Seeds published under version 1 were copied out of the shared
      tree and can carry the other env's `.app` files and deps, so they must
      never be selected again: their keys no longer match, and
      `Prismatic.Dev.Seed.Select` rejects them in every tier, `:deps_only`
      included, by the manifest's `seed.fingerprint_version`.

  Git calls use `Prismatic.Dev.Validation.GitEnv.scrubbed/0`.
  """

  alias Prismatic.Dev.Validation.GitEnv

  @algorithm_version 2

  @components [:toolchain, :dependencies, :compile_config, :project, :source_tree, :mix_env]
  @seed_components @components -- [:source_tree]

  @enforce_keys [:version, :components, :key]
  defstruct [:version, :components, :key]

  @typedoc "Component name."
  @type component ::
          :toolchain | :dependencies | :compile_config | :project | :source_tree | :mix_env

  @typedoc "Computed fingerprint."
  @type t :: %__MODULE__{
          version: pos_integer(),
          components: %{component() => term()},
          key: String.t()
        }

  @doc "The algorithm version included in every key."
  @spec algorithm_version() :: pos_integer()
  def algorithm_version, do: @algorithm_version

  @doc "Ordered component names."
  @spec components() :: [component()]
  def components, do: @components

  @doc """
  Toolchain facts as pure data. `cc`/`rustc` are `nil` when not on `PATH`.
  """
  @spec toolchain() :: %{
          os: String.t(),
          arch: String.t(),
          otp_release: String.t(),
          erts_version: String.t(),
          elixir_version: String.t(),
          cc: String.t() | nil,
          rustc: String.t() | nil
        }
  def toolchain do
    {family, name} = :os.type()

    %{
      os: "#{family}/#{name}",
      arch: to_string(:erlang.system_info(:system_architecture)),
      otp_release: to_string(:erlang.system_info(:otp_release)),
      erts_version: to_string(:erlang.system_info(:version)),
      elixir_version: System.version(),
      cc: tool_version("cc"),
      rustc: tool_version("rustc")
    }
  end

  @doc """
  sha256 (hex) of `mix.lock` under `repo_root`; `nil` when the file is absent.
  """
  @spec dependencies(String.t()) :: String.t() | nil
  def dependencies(repo_root) do
    case File.read(Path.join(repo_root, "mix.lock")) do
      {:ok, body} -> sha256(body)
      {:error, _} -> nil
    end
  end

  @doc """
  Compile-time config closure for `mix_env`: `%{hash: hex | nil, files: [relative paths]}`.

  Files are listed in traversal order (depth-first, in source order) and the
  hash covers each file's relative path and content. Missing imported files
  are listed with no content contribution, so a dangling import is visible in
  `--explain` rather than silently dropped. `config/runtime.exs` is never part
  of the closure.
  """
  @spec compile_config(String.t(), atom()) :: %{hash: String.t() | nil, files: [String.t()]}
  def compile_config(repo_root, mix_env) do
    root_file = Path.join([repo_root, "config", "config.exs"])

    if File.regular?(root_file) do
      files = config_closure(repo_root, root_file, mix_env)

      digest =
        files
        |> Enum.map(fn rel ->
          content =
            case File.read(Path.join(repo_root, rel)) do
              {:ok, body} -> body
              {:error, _} -> ""
            end

          [rel, 0, content, 0]
        end)
        |> sha256()

      %{hash: digest, files: files}
    else
      %{hash: nil, files: []}
    end
  end

  @doc """
  sha256 over root `mix.exs` plus every `apps/*/mix.exs` (sorted relative
  paths, path and content hashed).
  """
  @spec project(String.t()) :: String.t()
  def project(repo_root) do
    app_files =
      [repo_root, "apps", "*", "mix.exs"]
      |> Path.join()
      |> Path.wildcard()
      |> Enum.map(&Path.relative_to(&1, repo_root))

    ["mix.exs" | app_files]
    |> Enum.sort()
    |> Enum.map(fn rel ->
      case File.read(Path.join(repo_root, rel)) do
        {:ok, body} -> [rel, 0, body, 0]
        {:error, _} -> []
      end
    end)
    |> sha256()
  end

  @doc """
  Source-tree identity: `%{tree: <HEAD tree id>, dirty?: boolean, diff: hex | nil}`.

  `diff` is the sha256 of `git diff HEAD` (tracked changes, staged or not)
  when the tree is dirty. Untracked files are intentionally not part of the
  identity: the git tree + diff is what a build can be reproduced from.
  """
  @spec source_tree(String.t()) :: %{
          tree: String.t() | nil,
          dirty?: boolean(),
          diff: String.t() | nil
        }
  def source_tree(repo_root) do
    tree =
      case git(repo_root, ["rev-parse", "--verify", "-q", "HEAD^{tree}"]) do
        {:ok, id} -> id
        {:error, _} -> nil
      end

    diff =
      case git(repo_root, ["diff", "HEAD", "--no-ext-diff", "--no-color"]) do
        {:ok, ""} -> nil
        {:ok, patch} -> sha256(patch)
        {:error, _} -> nil
      end

    %{tree: tree, dirty?: diff != nil, diff: diff}
  end

  @doc """
  Compute the full fingerprint for `repo_root` under `mix_env`.
  """
  @spec compute(String.t(), atom()) :: t()
  def compute(repo_root, mix_env) when is_binary(repo_root) and is_atom(mix_env) do
    from_components(%{
      toolchain: toolchain(),
      dependencies: dependencies(repo_root),
      compile_config: compile_config(repo_root, mix_env),
      project: project(repo_root),
      source_tree: source_tree(repo_root),
      mix_env: mix_env
    })
  end

  @doc """
  Build a fingerprint from already-computed components (pure; the key is
  derived here). Unknown component names are rejected.
  """
  @spec from_components(%{component() => term()}) :: t()
  def from_components(components) when is_map(components) do
    unknown = Map.keys(components) -- @components

    if unknown != [] do
      raise ArgumentError, "unknown fingerprint components: #{inspect(unknown)}"
    end

    %__MODULE__{
      version: @algorithm_version,
      components: components,
      key: key_over(components, @components)
    }
  end

  @doc """
  Key over every component except `source_tree` — identifies a reusable
  compiled baseline.
  """
  @spec build_seed_key(t()) :: String.t()
  def build_seed_key(%__MODULE__{components: components}) do
    key_over(components, @seed_components)
  end

  @doc """
  Per-component comparison of two fingerprints, in `components/0` order.

  ## Examples

      iex> a = Prismatic.Dev.Fingerprint.from_components(%{mix_env: :dev, project: "x"})
      iex> b = Prismatic.Dev.Fingerprint.from_components(%{mix_env: :test, project: "x"})
      iex> Prismatic.Dev.Fingerprint.diff(a, b) |> Keyword.take([:mix_env, :project])
      [project: :unchanged, mix_env: :changed]
  """
  @spec diff(t(), t()) :: [{component(), :unchanged | :changed}]
  def diff(%__MODULE__{} = a, %__MODULE__{} = b) do
    Enum.map(@components, fn name ->
      same? =
        a.version == b.version and
          canonical(Map.get(a.components, name)) == canonical(Map.get(b.components, name))

      {name, if(same?, do: :unchanged, else: :changed)}
    end)
  end

  @doc """
  Canonical, stably ordered serialisation of a term (iodata). Maps and
  keyword lists are sorted by key; atoms and strings serialise identically;
  absolute-path-free by construction because components never contain them.
  """
  @spec canonical(term()) :: iodata()
  def canonical(term), do: encode(term)

  @doc "sha256 hex digest of iodata."
  @spec sha256(iodata()) :: String.t()
  def sha256(data), do: :crypto.hash(:sha256, data) |> Base.encode16(case: :lower)

  @doc "Plain map view (for JSON output)."
  @spec to_map(t()) :: map()
  def to_map(%__MODULE__{} = fp) do
    %{
      version: fp.version,
      key: fp.key,
      build_seed_key: build_seed_key(fp),
      components: Map.new(fp.components, fn {k, v} -> {k, plain(v)} end)
    }
  end

  # ── internals ──────────────────────────────────────────────────────────────

  defp key_over(components, names) do
    selected = components |> Map.take(names) |> Map.put(:algorithm_version, @algorithm_version)
    sha256(encode(selected))
  end

  # Canonical encoding. Every value is type-tagged so distinct types never
  # collide (nil/booleans/integers/floats/atoms/strings/maps/lists/tuples).
  # Maps and keyword lists encode identically, with entries sorted by their
  # encoded key, so insertion order never leaks into the key.
  defp encode(nil), do: "N"
  defp encode(true), do: "T"
  defp encode(false), do: "F"
  defp encode(n) when is_integer(n), do: ["i", Integer.to_string(n), ";"]
  defp encode(f) when is_float(f), do: ["f", Float.to_string(f), ";"]
  defp encode(a) when is_atom(a), do: ["a", encode(Atom.to_string(a))]
  defp encode(s) when is_binary(s), do: ["s", Integer.to_string(byte_size(s)), ":", s]

  defp encode(%_{} = struct), do: struct |> Map.from_struct() |> encode()

  defp encode(map) when is_map(map) do
    entries =
      map
      |> Enum.map(fn {k, v} -> {IO.iodata_to_binary(encode(k)), v} end)
      |> Enum.sort_by(&elem(&1, 0))
      |> Enum.map(fn {k, v} -> [k, encode(v)] end)

    ["m{", entries, "}"]
  end

  defp encode(list) when is_list(list) do
    if keyword?(list) do
      list |> Map.new() |> encode()
    else
      ["l[", Enum.map(list, &encode/1), "]"]
    end
  end

  defp encode(tuple) when is_tuple(tuple),
    do: ["t(", tuple |> Tuple.to_list() |> Enum.map(&encode/1), ")"]

  defp encode(other), do: ["x", inspect(other, limit: :infinity)]

  defp keyword?([]), do: false
  defp keyword?(list), do: Enum.all?(list, &match?({k, _} when is_atom(k), &1))

  defp plain(%{} = map) when not is_struct(map), do: Map.new(map, fn {k, v} -> {k, plain(v)} end)
  defp plain(list) when is_list(list), do: Enum.map(list, &plain/1)
  defp plain(other), do: other

  @import_re ~r/^\s*import_config\s+\(?\s*"([^"]+)"/m

  # Depth-first closure of literal import_config calls. Comment lines are
  # stripped first so a commented-out import never joins the closure.
  defp config_closure(repo_root, root_file, mix_env) do
    runtime = Path.join([repo_root, "config", "runtime.exs"])

    {files, _seen} = walk_config(repo_root, root_file, mix_env, runtime, [], MapSet.new())
    Enum.reverse(files)
  end

  defp walk_config(repo_root, file, mix_env, runtime, acc, seen) do
    rel = Path.relative_to(file, repo_root)

    cond do
      file == runtime ->
        {acc, seen}

      MapSet.member?(seen, file) ->
        {acc, seen}

      true ->
        walk_config_file(
          repo_root,
          file,
          rel,
          mix_env,
          runtime,
          [rel | acc],
          MapSet.put(seen, file)
        )
    end
  end

  defp walk_config_file(repo_root, file, _rel, mix_env, runtime, acc, seen) do
    case File.read(file) do
      {:ok, body} ->
        body
        |> strip_comments()
        |> imports(mix_env)
        |> Enum.reduce({acc, seen}, fn import_rel, {acc, seen} ->
          target = file |> Path.dirname() |> Path.join(import_rel) |> Path.expand()
          walk_config(repo_root, target, mix_env, runtime, acc, seen)
        end)

      {:error, _} ->
        {acc, seen}
    end
  end

  # AI-review P1: this is a regex/string-substitution heuristic over the
  # LITERAL text of an `import_config "..."` argument, not an AST analysis —
  # it can only resolve interpolations it has been taught to recognize.
  # Currently taught: `#{config_env()}` and `#{Mix.env()}`, each tolerant of
  # extra whitespace inside the braces (`#{ config_env() }`) since that's a
  # cheap, safe widening with no false-positive risk. NOT covered, and not
  # safely coverable without a real AST walk: any other expression inside the
  # interpolation (an alias, a variable, string concatenation via `<>`, a
  # function call other than these two), computed/non-literal filenames, and
  # macros that build the import path indirectly. Every `import_config` call
  # in this repository today uses only a bare literal or exactly
  # `"\#{config_env()}.exs"` (verified via `grep -rn import_config`), so this
  # heuristic covers 100% of the actual closure; an import this function
  # can't resolve is silently absent from `compile_config/2`'s file list
  # rather than a hard error, which is the same fail-open posture the module
  # already takes for a missing config file (see the moduledoc's "Missing
  # imported files are listed with no content contribution" note) — a
  # fingerprint gap here is detectable via `--explain` showing an
  # unexpectedly short `files` list, not a silent full failure.
  defp imports(source, mix_env) do
    env = Atom.to_string(mix_env)

    @import_re
    |> Regex.scan(source, capture: :all_but_first)
    |> Enum.map(fn [literal] ->
      literal
      |> String.replace(~r/\#\{\s*config_env\(\)\s*\}/, env)
      |> String.replace(~r/\#\{\s*Mix\.env\(\)\s*\}/, env)
    end)
  end

  defp strip_comments(source) do
    source
    |> String.split("\n")
    |> Enum.reject(&String.starts_with?(String.trim_leading(&1), "#"))
    |> Enum.join("\n")
  end

  defp tool_version(tool) do
    case System.find_executable(tool) do
      nil ->
        nil

      path ->
        case System.cmd(path, ["--version"], stderr_to_stdout: true, env: []) do
          {out, 0} -> out |> String.split("\n", trim: true) |> List.first()
          _ -> nil
        end
    end
  rescue
    e in ErlangError -> "unavailable: #{Exception.message(e)}"
  end

  defp git(cwd, args) do
    case System.cmd("git", args, cd: cwd, env: GitEnv.scrubbed(), stderr_to_stdout: true) do
      {out, 0} -> {:ok, String.trim_trailing(out, "\n")}
      {out, code} -> {:error, "git #{Enum.join(args, " ")} failed (#{code}): #{String.trim(out)}"}
    end
  rescue
    e in ErlangError -> {:error, "git unavailable: #{Exception.message(e)}"}
  end
end
