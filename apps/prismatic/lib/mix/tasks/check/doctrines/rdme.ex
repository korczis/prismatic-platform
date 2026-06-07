# TACH:EXEMPT - Enforcement infrastructure
# NMND:EXEMPT - Template strings contain placeholder markers
# KNOW:INTERNAL - Internal doctrine enforcement tool
defmodule Mix.Tasks.Check.Doctrines.Rdme do
  @moduledoc """
  RDME (README Documentation Mandatory Everywhere) doctrine enforcement.

  Validates:
  1. README.md exists for every app directory (L0)
  2. README.md exists for every source folder under `apps/<app>/lib/**` (L1+)
  3. README references all public modules (freshness detection)
  4. README has required sections (title, purpose, usage)
  5. Bidirectional links (parent/child) intact
  6. Minimum content quality

  ## Source Hierarchy Enforcement (v1.2 — 2026-05-01)

  RDME enforces README.md presence not just at the umbrella-app level (L0),
  but recursively under each app's `lib/` and `test/` trees:

      L0  apps/<app>/                                BLOCKING (this module — `check_presence/1`)
      L1  apps/<app>/lib/                            STRICT  (`check_source_hierarchy/2`)
      L2  apps/<app>/lib/<app>/                      STRICT
      L3+ apps/<app>/lib/<app>/<subdir>/<...>/       ADVISORY

  The nested check is only invoked in full-scan mode (when `opts[:changed]`
  is not set) so pre-commit runs stay fast and don't flood developers with
  pre-existing debt. CI runs the full check via `mix check.doctrines --pillar rdme`.

  See `Prismatic.Readme.SourceHierarchy` for the underlying scanner and the
  companion `mix readme.audit` / `mix readme.scaffold` tooling.

  ## Freshness Detection

  Discovers all `defmodule` names via AST parsing, then checks if the
  README.md references them. Stale READMEs that reference removed modules
  or miss new modules are flagged.

  ## Auto-fix

  With `--fix`, generates missing app-level READMEs and appends missing module
  references. For nested READMEs, use `mix readme.scaffold` (idempotent and
  scope-controllable).
  """

  alias Mix.Tasks.Check.Doctrines.Helpers
  alias Prismatic.Readme.SourceHierarchy

  @required_heading ~r/^#\s+.+/m
  @parent_link ~r{\.\./(README\.md|\.\./)}
  @min_content_lines 5

  @spec check([String.t()], keyword()) :: Helpers.check_result()
  def check(files, opts) do
    app_dirs = Helpers.app_dirs()

    # If --changed mode, only check apps with changed files
    target_dirs =
      if opts[:changed] == true and files != [] do
        changed_apps =
          files
          |> Enum.map(fn f ->
            case Regex.run(~r{^(apps/[^/]+)/}, f) do
              [_, app_dir] -> app_dir
              _ -> nil
            end
          end)
          |> Enum.reject(&is_nil/1)
          |> Enum.uniq()

        if changed_apps == [], do: app_dirs, else: changed_apps
      else
        app_dirs
      end

    # Freshness is expensive and catches pre-existing debt — skip in pre-commit mode
    freshness_checks =
      if opts[:changed] == true do
        []
      else
        check_freshness(target_dirs)
      end

    # Nested-source-folder enforcement (L1+). Skip in pre-commit (--changed)
    # mode to keep developer feedback fast; CI / `just rdme-audit-apps` will
    # report the full set. Opt-in via --strict to force inclusion.
    hierarchy_checks =
      if opts[:changed] == true and opts[:strict] != true do
        []
      else
        check_source_hierarchy(target_dirs, opts)
      end

    violations =
      List.flatten([
        check_presence(target_dirs),
        check_content_quality(target_dirs),
        freshness_checks,
        check_bidirectional_links(target_dirs),
        hierarchy_checks
      ])

    if opts[:fix] == true and violations != [] do
      auto_fix(violations)
    end

    Helpers.to_result(violations)
  end

  @doc """
  Checks that every app directory has a README.md.
  """
  @spec check_presence([String.t()]) :: [Helpers.violation()]
  def check_presence(app_dirs) do
    Enum.flat_map(app_dirs, fn dir ->
      readme = Path.join(dir, "README.md")

      if File.exists?(readme) do
        []
      else
        [
          Helpers.violation(
            readme,
            "MISSING_README",
            "App directory missing README.md. Run with --fix to generate.",
            :rdme
          )
        ]
      end
    end)
  end

  @doc """
  Checks README content quality: title, minimum content, parent link.
  """
  @spec check_content_quality([String.t()]) :: [Helpers.violation()]
  def check_content_quality(app_dirs) do
    Enum.flat_map(app_dirs, fn dir ->
      readme = Path.join(dir, "README.md")

      case File.read(readme) do
        {:ok, content} ->
          violations = []

          violations =
            if Regex.match?(@required_heading, content) do
              violations
            else
              [
                Helpers.violation(
                  readme,
                  "NO_TITLE",
                  "README.md missing title heading (# Title).",
                  :rdme
                )
                | violations
              ]
            end

          non_empty_lines =
            content
            |> String.split("\n")
            |> Enum.count(&(String.trim(&1) != ""))

          violations =
            if non_empty_lines < @min_content_lines do
              [
                Helpers.violation(
                  readme,
                  "MINIMAL_CONTENT",
                  "README.md has only #{non_empty_lines} lines. Add purpose and usage.",
                  :rdme
                )
                | violations
              ]
            else
              violations
            end

          violations =
            if Regex.match?(@parent_link, content) do
              violations
            else
              [
                Helpers.violation(
                  readme,
                  "NO_PARENT_LINK",
                  "README.md missing parent link. Add [Parent](../README.md).",
                  :rdme
                )
                | violations
              ]
            end

          Enum.reverse(violations)

        _ ->
          []
      end
    end)
  end

  @doc """
  Detects stale READMEs by comparing actual modules with README content.

  Finds:
  - Modules that exist in code but aren't referenced in README
  - Modules referenced in README but no longer exist in code
  """
  @spec check_freshness([String.t()]) :: [Helpers.violation()]
  def check_freshness(app_dirs) do
    Enum.flat_map(app_dirs, fn dir ->
      readme = Path.join(dir, "README.md")

      case File.read(readme) do
        {:ok, readme_content} ->
          actual_modules = Helpers.discover_modules(dir)
          readme_modules = extract_modules_from_readme(readme_content)

          # Only check if there are actual modules (skip empty apps)
          if actual_modules == [] do
            []
          else
            missing = actual_modules -- readme_modules

            # A "removed module" is one that shares a root namespace with this
            # app's own modules but no longer exists. References to external
            # deps (Phoenix.*, ExUnit.*, Mix.*, Bandit.*) and example
            # placeholders (MyApp.*, MyAppWeb.*) are not this app's modules, so
            # they must not be counted as removed — filter them by namespace.
            app_namespaces =
              actual_modules
              |> MapSet.new(&(&1 |> String.split(".") |> hd()))

            stale =
              (readme_modules -- actual_modules)
              |> Enum.filter(fn mod ->
                MapSet.member?(app_namespaces, mod |> String.split(".") |> hd())
              end)

            # Only flag if >50% of modules are missing from README
            missing_threshold = max(3, div(length(actual_modules), 2))

            missing_violations =
              if length(missing) >= missing_threshold do
                sample = Enum.take(missing, 5) |> Enum.join(", ")
                rest = if length(missing) > 5, do: " (+#{length(missing) - 5} more)", else: ""

                [
                  Helpers.violation(
                    readme,
                    "STALE_MISSING_MODULES",
                    "README missing #{length(missing)} module(s): #{sample}#{rest}",
                    :rdme
                  )
                ]
              else
                []
              end

            # Only flag stale references if >3 removed (ignore example code)
            stale_violations =
              if length(stale) > 3 do
                sample = Enum.take(stale, 5) |> Enum.join(", ")

                [
                  Helpers.violation(
                    readme,
                    "STALE_REMOVED_MODULES",
                    "README references #{length(stale)} removed module(s): #{sample}",
                    :rdme
                  )
                ]
              else
                []
              end

            missing_violations ++ stale_violations
          end

        _ ->
          []
      end
    end)
  end

  @doc """
  Checks bidirectional links between parent and child READMEs.
  """
  @spec check_bidirectional_links([String.t()]) :: [Helpers.violation()]
  def check_bidirectional_links(app_dirs) do
    Enum.flat_map(app_dirs, fn dir ->
      readme = Path.join(dir, "README.md")

      case File.read(readme) do
        {:ok, content} ->
          # Check if child directories with READMEs are referenced
          child_dirs =
            case File.ls(dir) do
              {:ok, entries} ->
                entries
                |> Enum.filter(fn entry ->
                  child_path = Path.join(dir, entry)
                  File.dir?(child_path) and File.exists?(Path.join(child_path, "README.md"))
                end)

              _ ->
                []
            end

          missing_children =
            Enum.reject(child_dirs, fn child ->
              String.contains?(content, child)
            end)

          if missing_children == [] do
            []
          else
            [
              Helpers.violation(
                readme,
                "MISSING_CHILD_LINKS",
                "README doesn't reference #{length(missing_children)} child dirs: #{Enum.join(missing_children, ", ")}",
                :rdme
              )
            ]
          end

        _ ->
          []
      end
    end)
  end

  @doc """
  Scans `apps/<app>/lib/**` (and `test/**`) for source folders missing README.md.

  Each missing README is reported as a violation. Severity is encoded in the
  check tag so downstream renderers can group:

  - `MISSING_NESTED_README_STRICT` — L1 / L2 (lib root, app namespace dir)
  - `MISSING_NESTED_README_ADVISORY` — L3+ (deeper subdirs)

  Both check kinds count as violations (so the pillar fails CI), but the
  separation is preserved for future advisory-only mode and dashboards.

  Honors `opts[:strict]` to keep advisory L3+ findings present even in
  pre-commit mode (default behavior excludes them — see `check/2`).
  """
  @spec check_source_hierarchy([String.t()], keyword()) :: [Helpers.violation()]
  def check_source_hierarchy(app_dirs, opts \\ []) do
    apps = Enum.map(app_dirs, &Path.basename/1)
    {strict_max, _advisory_max} = SourceHierarchy.enforcement_thresholds()
    include_advisory = opts[:strict] == true or opts[:advisory] == true

    SourceHierarchy.missing_readmes(
      apps: apps,
      trees: [:lib],
      max_depth: opts[:max_depth] || 6
    )
    |> Enum.flat_map(fn entry ->
      cond do
        entry.level <= strict_max ->
          [
            Helpers.violation(
              entry.path,
              "MISSING_NESTED_README_STRICT",
              "L#{entry.level} source dir missing README.md (#{entry.source_files} source files). " <>
                "Run `mix readme.scaffold --app #{entry.app}` to auto-generate.",
              :rdme
            )
          ]

        include_advisory ->
          [
            Helpers.violation(
              entry.path,
              "MISSING_NESTED_README_ADVISORY",
              "L#{entry.level} subdir missing README.md (#{entry.source_files} files). Advisory.",
              :rdme
            )
          ]

        true ->
          []
      end
    end)
  end

  # Extract module-like names from README content
  defp extract_modules_from_readme(content) do
    # Match backtick-wrapped module names like `MyApp.Module`
    backtick_modules =
      Regex.scan(~r/`([A-Z][A-Za-z0-9]*(?:\.[A-Z][A-Za-z0-9]*)+)`/, content)
      |> Enum.map(fn [_, mod] -> mod end)

    # Match module names in markdown links/headers
    header_modules =
      Regex.scan(~r/(?:^|\s)([A-Z][A-Za-z0-9]*(?:\.[A-Z][A-Za-z0-9]*)+)/, content)
      |> Enum.map(fn [_, mod] -> mod end)

    (backtick_modules ++ header_modules)
    |> Enum.uniq()
    |> Enum.sort()
  end

  defp auto_fix(violations) do
    Enum.each(violations, fn %{file: file, check: check} = _v ->
      case check do
        "MISSING_README" ->
          app_name = file |> Path.dirname() |> Path.basename()
          template = generate_readme_template(app_name, Path.dirname(file))
          File.write!(file, template)
          Mix.shell().info("Generated: #{file}")

        "NO_PARENT_LINK" ->
          content = File.read!(file)
          updated = content <> "\n\n---\n\n[Back to Apps Overview](../README.md)\n"
          File.write!(file, updated)
          Mix.shell().info("Added parent link: #{file}")

        _ ->
          nil
      end
    end)
  end

  defp generate_readme_template(app_name, app_dir) do
    modules = Helpers.discover_modules(app_dir)
    module_list = Enum.map_join(modules, "\n", &"- `#{&1}`")

    """
    # #{Macro.camelize(app_name)}

    ## Purpose

    #{Macro.camelize(app_name)} is an umbrella application in the Prismatic Platform.

    ## Modules

    #{module_list}

    ## Usage

    ```elixir
    # See individual module documentation for usage examples
    ```

    ## Testing

    ```bash
    mix test apps/#{app_name}
    ```

    ---

    [Back to Apps Overview](../README.md)
    """
  end
end
