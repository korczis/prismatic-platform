# TACH:EXEMPT - Enforcement infrastructure
# NMND:EXEMPT - Template strings contain placeholder markers
# KNOW:INTERNAL - Internal RDME enforcement tooling
defmodule Prismatic.Readme.SourceHierarchy do
  @moduledoc """
  Shared logic for nested README enforcement under `apps/*/`.

  Provides the source-of-truth scanner used by:
  - `Mix.Tasks.Check.Doctrines.Rdme.check_source_hierarchy/2` — CI doctrine pillar
  - `Mix.Tasks.Readme.Audit` — coverage report (mix readme.audit)
  - `Mix.Tasks.Readme.Scaffold` — auto-fix template generator (mix readme.scaffold)

  ## Level Model

  Levels are measured relative to the umbrella app root:

      Level | Pattern                                    | Enforcement
      ------|--------------------------------------------|-------------
      L0    | apps/<app>/                                | BLOCKING (existing RDME)
      L1    | apps/<app>/lib/                            | STRICT (advisory→blocking on staged change)
      L2    | apps/<app>/lib/<app>/                      | STRICT
      L3    | apps/<app>/lib/<app>/<subdir>/             | ADVISORY
      L4+   | apps/<app>/lib/<app>/<subdir>/<deeper>/    | ADVISORY

  Test directories (`apps/<app>/test/`) follow the same scheme but at one
  enforcement level lower (test trees are documentation-light by convention).

  ## Scope Filters

  Directories are skipped if any of:
  - Path matches an excluded segment (`_build/`, `deps/`, `node_modules/`, ...)
  - Directory or any ancestor contains `.rdme-exempt`
  - Directory has no tracked source files (empty or generated-only)
  - README in directory or ancestor contains `# RDME:EXEMPT` marker

  ## Public API

      iex> {:ok, _summary} = SourceHierarchy.audit_apps([])
      iex> _ = SourceHierarchy.missing_readmes_for_app("apps/prismatic")
      iex> _ = SourceHierarchy.coverage_table()

  See individual function docs for arguments and shape of return values.
  """

  @type level :: 0 | 1 | 2 | 3 | non_neg_integer()
  @type dir_entry :: %{
          path: String.t(),
          app: String.t(),
          level: level(),
          tree: :lib | :test | :priv | :config,
          has_readme: boolean(),
          readme_path: String.t(),
          source_files: non_neg_integer()
        }

  @type coverage_entry :: %{
          level: level(),
          tree: :lib | :test | :priv | :config,
          total: non_neg_integer(),
          with_readme: non_neg_integer(),
          coverage_pct: float()
        }

  @type audit_summary :: %{
          generated_at: String.t(),
          apps_scanned: non_neg_integer(),
          dirs_total: non_neg_integer(),
          dirs_with_readme: non_neg_integer(),
          coverage_pct: float(),
          by_level: [coverage_entry()],
          by_app: [%{app: String.t(), missing: non_neg_integer(), total: non_neg_integer()}],
          worst_apps: [%{app: String.t(), missing: non_neg_integer(), total: non_neg_integer()}]
        }

  @excluded_segments ~w(
    _build deps node_modules .elixir_ls .git .cache .venv
    .idea .vscode .zed .kilocode tmp cover .pack
    .wave2_pending .deploy-checkpoints .DS_Store assets/node_modules
    priv/static priv/repo/migrations priv/data priv/keys
  )

  @max_default_depth 6
  @rdme_exempt_marker "# RDME:EXEMPT"
  @rdme_no_children_marker "# RDME:NO_CHILDREN"

  @doc """
  Returns level cutoffs governing strict-vs-advisory enforcement.

  See `@moduledoc` for the level model semantics. Returned tuple is
  `{strict_max, advisory_max}` where:
  - `level <= strict_max` → STRICT (treated as violation in CI)
  - `level <= advisory_max` → ADVISORY (reported but not failing)
  - `level > advisory_max` → reported as INFO only
  """
  @spec enforcement_thresholds() :: {non_neg_integer(), non_neg_integer()}
  def enforcement_thresholds, do: {3, 4}

  @doc """
  Returns the list of umbrella app directories (apps/*/mix.exs).

  Paths are absolute and resolved relative to the umbrella repo root
  (detected by walking up from `File.cwd!/0` looking for `apps/` + `mix.exs`).
  This makes the function safe to call from any subdirectory, including
  `apps/<app>/` during tests run with `cd apps/<app> && mix test ...`.
  """
  @spec app_dirs() :: [String.t()]
  def app_dirs do
    Path.wildcard(Path.join(repo_root(), "apps/*/mix.exs"))
    |> Enum.map(&Path.dirname/1)
    |> Enum.sort()
  end

  @doc """
  Returns the umbrella repository root, detected by walking up from cwd.
  """
  @spec repo_root() :: String.t()
  def repo_root do
    find_repo_root(File.cwd!())
  end

  defp find_repo_root(dir) do
    cond do
      umbrella_root?(dir) ->
        dir

      dir in ["/", ""] ->
        File.cwd!()

      true ->
        find_repo_root(Path.dirname(dir))
    end
  end

  defp umbrella_root?(dir) do
    mix_exs = Path.join(dir, "mix.exs")

    File.regular?(mix_exs) and File.dir?(Path.join(dir, "apps")) and
      mix_exs_is_umbrella?(mix_exs)
  end

  defp mix_exs_is_umbrella?(mix_exs) do
    case File.read(mix_exs) do
      {:ok, content} -> String.contains?(content, "apps_path:")
      _ -> false
    end
  end

  @doc """
  Walks the lib/test trees of each app and returns a flat list of dir entries.

  Options:
  - `:apps` — restrict to specific app names (basenames). Default: all.
  - `:trees` — list of `:lib | :test | :priv | :config`. Default: `[:lib, :test]`.
  - `:max_depth` — relative depth limit from app root. Default: `#{@max_default_depth}`.
  - `:include_empty` — include directories with no `.ex/.exs` files. Default: `false`.
  """
  @spec scan(keyword()) :: [dir_entry()]
  def scan(opts \\ []) do
    apps = opts[:apps] || :all
    trees = opts[:trees] || [:lib, :test]
    max_depth = opts[:max_depth] || @max_default_depth
    include_empty = opts[:include_empty] || false

    app_dirs()
    |> Enum.filter(fn app_dir ->
      apps == :all or Path.basename(app_dir) in apps
    end)
    |> Enum.flat_map(fn app_dir ->
      Enum.flat_map(trees, fn tree ->
        scan_tree(app_dir, tree, max_depth, include_empty)
      end)
    end)
  end

  @doc """
  Returns coverage broken down by level and tree.
  """
  @spec coverage_table(keyword()) :: [coverage_entry()]
  def coverage_table(opts \\ []) do
    opts
    |> scan()
    |> Enum.group_by(fn e -> {e.level, e.tree} end)
    |> Enum.map(fn {{level, tree}, entries} ->
      total = length(entries)
      with_readme = Enum.count(entries, & &1.has_readme)

      %{
        level: level,
        tree: tree,
        total: total,
        with_readme: with_readme,
        coverage_pct: pct(with_readme, total)
      }
    end)
    |> Enum.sort_by(fn r -> {r.tree, r.level} end)
  end

  @doc """
  Returns directory entries that are missing a README.md.

  Only includes entries where `has_readme == false` and the directory contains
  at least one tracked source file (lib/test trees are filtered upstream).
  """
  @spec missing_readmes(keyword()) :: [dir_entry()]
  def missing_readmes(opts \\ []) do
    opts |> scan() |> Enum.reject(& &1.has_readme)
  end

  @doc """
  Returns missing READMEs for a single app directory.

  ## Example

      iex> _ = SourceHierarchy.missing_readmes_for_app("apps/prismatic", trees: [:lib], max_depth: 3)
  """
  @spec missing_readmes_for_app(String.t(), keyword()) :: [dir_entry()]
  def missing_readmes_for_app(app_dir, opts \\ []) when is_binary(app_dir) do
    app = Path.basename(app_dir)
    missing_readmes(Keyword.put(opts, :apps, [app]))
  end

  @doc """
  Aggregates per-app missing-counts and returns audit summary structure.
  """
  @spec audit_apps(keyword()) :: {:ok, audit_summary()}
  def audit_apps(opts \\ []) do
    entries = scan(opts)

    by_level = coverage_table(opts)

    by_app =
      entries
      |> Enum.group_by(& &1.app)
      |> Enum.map(fn {app, app_entries} ->
        total = length(app_entries)
        missing = Enum.count(app_entries, &(not &1.has_readme))
        %{app: app, total: total, missing: missing}
      end)
      |> Enum.sort_by(& &1.app)

    worst_apps =
      by_app
      |> Enum.sort_by(& &1.missing, :desc)
      |> Enum.take(10)

    total = length(entries)
    with_readme = Enum.count(entries, & &1.has_readme)

    summary = %{
      generated_at: DateTime.utc_now() |> DateTime.to_iso8601(),
      apps_scanned: entries |> Enum.map(& &1.app) |> Enum.uniq() |> length(),
      dirs_total: total,
      dirs_with_readme: with_readme,
      coverage_pct: pct(with_readme, total),
      by_level: by_level,
      by_app: by_app,
      worst_apps: worst_apps
    }

    {:ok, summary}
  end

  @doc """
  Generates a README.md template for the given source directory.

  Template includes title (derived from path), purpose placeholder, parent link,
  child links (if subdirs already have READMEs), and a stub modules table.

  Returns the rendered markdown string. Caller is responsible for writing.
  """
  @spec generate_template(dir_entry(), keyword()) :: String.t()
  def generate_template(%{path: path, app: app, level: level, tree: tree} = entry, opts \\ []) do
    title = derive_title(path)
    purpose = opts[:purpose] || derive_default_purpose(entry)
    parent_link = derive_parent_link(path, app)
    child_section = derive_child_section(path)
    modules_section = derive_modules_section(path, tree)
    breadcrumb = derive_breadcrumb(path, app, level, tree)

    """
    # #{title}

    #{purpose}

    #{breadcrumb}

    ## Navigation

    - **Parent**: #{parent_link}
    #{child_section}

    #{modules_section}

    ---

    > Auto-scaffolded by `mix readme.scaffold`. Replace this paragraph with a
    > short description of what lives in this directory: which problem it solves,
    > how it fits into the parent module, and any invariants worth knowing.

    [Up to #{app}](#{relative_to_app_readme(path, app)})
    """
  end

  # --------------------------------------------------------------------------
  # Internal scanners
  # --------------------------------------------------------------------------

  defp scan_tree(app_dir, tree, max_depth, include_empty) do
    app = Path.basename(app_dir)
    root = Path.join(app_dir, to_string(tree))

    if File.dir?(root) do
      walk(root, app_dir, app, tree, 1, max_depth, include_empty, false)
    else
      []
    end
  end

  defp walk(_dir, _app_dir, _app, _tree, depth, max_depth, _include_empty, _exempt)
       when depth > max_depth do
    []
  end

  defp walk(dir, app_dir, app, tree, depth, max_depth, include_empty, parent_exempt) do
    if excluded?(dir) do
      []
    else
      exempt = parent_exempt or directory_exempt?(dir)

      if exempt do
        []
      else
        entry = build_entry(dir, app_dir, app, tree, depth, include_empty)

        children =
          case File.ls(dir) do
            {:ok, names} ->
              names
              |> Enum.map(&Path.join(dir, &1))
              |> Enum.filter(&File.dir?/1)
              |> Enum.flat_map(
                &walk(&1, app_dir, app, tree, depth + 1, max_depth, include_empty, exempt)
              )

            _ ->
              []
          end

        case entry do
          nil -> children
          e -> [e | children]
        end
      end
    end
  end

  defp build_entry(dir, _app_dir, app, tree, depth, include_empty) do
    source_count = count_source_files(dir)

    if source_count == 0 and not include_empty do
      nil
    else
      readme_path = Path.join(dir, "README.md")
      has_readme = File.exists?(readme_path)

      %{
        path: dir,
        app: app,
        # Convert from depth-relative-to-tree-root (1-indexed) to repo level.
        # tree_root sits at L1 (apps/<app>/lib/), so depth 1 -> L1.
        level: depth,
        tree: tree,
        has_readme: has_readme,
        readme_path: readme_path,
        source_files: source_count
      }
    end
  end

  defp count_source_files(dir) do
    case File.ls(dir) do
      {:ok, entries} ->
        Enum.count(entries, fn name ->
          path = Path.join(dir, name)
          File.regular?(path) and source_file?(name)
        end)

      _ ->
        0
    end
  end

  defp source_file?(name) do
    String.ends_with?(name, ".ex") or String.ends_with?(name, ".exs") or
      String.ends_with?(name, ".erl") or String.ends_with?(name, ".eex") or
      String.ends_with?(name, ".heex") or String.ends_with?(name, ".leex")
  end

  defp excluded?(path) do
    basename = Path.basename(path)

    Enum.any?(@excluded_segments, fn seg ->
      String.contains?(path, "/#{seg}/") or String.ends_with?(path, "/#{seg}") or
        basename == seg
    end)
  end

  defp directory_exempt?(dir) do
    File.exists?(Path.join(dir, ".rdme-exempt")) or
      readme_has_marker?(dir, @rdme_exempt_marker)
  end

  defp readme_has_marker?(dir, marker) do
    readme = Path.join(dir, "README.md")

    case File.read(readme) do
      {:ok, content} -> String.contains?(content, marker)
      _ -> false
    end
  end

  @doc false
  def no_children_marker, do: @rdme_no_children_marker

  # --------------------------------------------------------------------------
  # Template helpers
  # --------------------------------------------------------------------------

  defp derive_title(path) do
    path
    |> Path.basename()
    |> String.replace(["_", "-"], " ")
    |> String.split(" ", trim: true)
    |> Enum.map_join(" ", &capitalize_word/1)
  end

  defp capitalize_word(""), do: ""

  defp capitalize_word(word) do
    head = String.upcase(String.first(word))
    tail = String.slice(word, 1..-1//1)
    "#{head}#{tail}"
  end

  defp derive_default_purpose(%{tree: :lib, level: 1}) do
    "Library source root for the umbrella app. Contains all public modules and submodules."
  end

  defp derive_default_purpose(%{tree: :lib}) do
    "Source folder under the umbrella app's lib tree. Documents the modules grouped here."
  end

  defp derive_default_purpose(%{tree: :test}) do
    "Test folder mirroring the lib hierarchy. Documents the test categories grouped here."
  end

  defp derive_default_purpose(%{tree: :priv}) do
    "Private runtime assets shipped with the application (templates, static data, migrations)."
  end

  defp derive_default_purpose(%{tree: :config}) do
    "Compile-time and runtime configuration for the application."
  end

  defp derive_default_purpose(_),
    do: "Source folder. TODO: replace with one paragraph of purpose."

  defp derive_parent_link(path, app) do
    parent = Path.dirname(path)
    parent_readme = Path.join(parent, "README.md")

    cond do
      File.exists?(parent_readme) ->
        "[#{Path.basename(parent)}/](../README.md)"

      Path.basename(parent) == app ->
        "[#{app}](../../README.md)"

      true ->
        "[#{Path.basename(parent)}/](../README.md)"
    end
  end

  defp derive_child_section(path) do
    case File.ls(path) do
      {:ok, entries} ->
        children =
          entries
          |> Enum.map(&Path.join(path, &1))
          |> Enum.filter(&File.dir?/1)
          |> Enum.reject(&excluded?/1)
          |> Enum.sort()

        if children == [] do
          "- **Children**: (leaf directory) #{@rdme_no_children_marker}"
        else
          rendered =
            Enum.map_join(children, "\n", fn child ->
              child_name = Path.basename(child)
              child_readme = Path.join(child, "README.md")

              if File.exists?(child_readme) do
                "  - [#{child_name}/](./#{child_name}/README.md)"
              else
                "  - `#{child_name}/` _(README pending)_"
              end
            end)

          "- **Children**:\n#{rendered}"
        end

      _ ->
        "- **Children**: (unreadable) #{@rdme_no_children_marker}"
    end
  end

  defp derive_modules_section(path, :lib) do
    modules = list_local_modules(path)

    if modules == [] do
      "## Modules\n\n_None at this level (subdirectories may contain modules)._"
    else
      rendered = Enum.map_join(modules, "\n", &"- `#{&1}`")
      "## Modules\n\n#{rendered}"
    end
  end

  defp derive_modules_section(_, :test) do
    "## Test Categories\n\n_TODO: list test categories grouped here (unit, integration, property, contract)._"
  end

  defp derive_modules_section(_, _), do: ""

  defp list_local_modules(dir) do
    case File.ls(dir) do
      {:ok, entries} ->
        entries
        |> Enum.filter(fn n -> String.ends_with?(n, ".ex") end)
        |> Enum.flat_map(fn name ->
          path = Path.join(dir, name)

          case File.read(path) do
            {:ok, content} -> extract_module_names(content)
            _ -> []
          end
        end)
        |> Enum.uniq()
        |> Enum.sort()

      _ ->
        []
    end
  end

  defp extract_module_names(content) do
    Regex.scan(~r/^\s*defmodule\s+([A-Z][\w\.]+)\s+do/m, content, capture: :all_but_first)
    |> List.flatten()
  end

  defp derive_breadcrumb(path, app, _level, _tree) do
    rel = relative_path_under_app(path, app)
    "_Path: `apps/#{app}/#{rel}`_"
  end

  defp relative_to_app_readme(path, app) do
    rel = relative_path_under_app(path, app)
    depth = rel |> Path.split() |> Enum.reject(&(&1 == ".")) |> length()
    levels_up = max(depth, 1)
    "#{String.duplicate("../", levels_up)}README.md"
  end

  # Returns path relative to apps/<app>/ root. Robust to absolute paths,
  # relative paths, and any cwd.
  defp relative_path_under_app(path, app) do
    parts = Path.split(path)
    apps_idx = Enum.find_index(parts, &(&1 == "apps"))
    next = if is_integer(apps_idx), do: Enum.at(parts, apps_idx + 1), else: nil

    if is_integer(apps_idx) and next == app do
      parts |> Enum.drop(apps_idx + 2) |> Enum.join("/")
    else
      # Fallback: last 2 segments
      parts |> Enum.take(-2) |> Enum.join("/")
    end
  end

  defp pct(_num, 0), do: 0.0

  defp pct(num, total) do
    Float.round(num / total * 100.0, 1)
  end
end
